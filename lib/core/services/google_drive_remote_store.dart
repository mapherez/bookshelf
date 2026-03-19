import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/models.dart';
import 'fake_remote_store.dart';
import 'google_drive_auth_client.dart';

class GoogleDriveRemoteStore implements FakeRemoteStore {
  GoogleDriveRemoteStore({
    required this.authClient,
    required this.connectionLabel,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  static const _libraryFileName = 'bookshelf-backup.json';
  static const _previousLibraryFileName = 'bookshelf-backup-prev.json';
  static const _settingsFileName = 'settings.json';
  static const _coverMetadataPrefix = 'cover-meta-';
  static const _coverBytesPrefix = 'cover-bytes-';

  final GoogleDriveAuthClient authClient;
  final String connectionLabel;
  final http.Client _httpClient;

  @override
  bool get isAvailable => true;

  @override
  Future<LibraryDocument?> loadRemoteDocument() async {
    return _loadValidatedDocument(
      _libraryFileName,
      fallbackFileName: _previousLibraryFileName,
    );
  }

  @override
  Future<void> saveRemoteDocument(LibraryDocument document) async {
    final encoded = const JsonEncoder.withIndent(
      '  ',
    ).convert(document.toJson());
    await _preservePreviousLibraryBackup(nextContent: encoded);
    await _upsertRawFile(
      fileName: _libraryFileName,
      mimeType: 'application/json',
      bytes: Uint8List.fromList(utf8.encode(encoded)),
    );
  }

  @override
  Future<AppSettings?> loadRemoteSettings() async {
    final rawJson = await _downloadJsonFile(_settingsFileName);
    if (rawJson == null || rawJson.trim().isEmpty) {
      return null;
    }

    try {
      return AppSettings.fromJson(jsonDecode(rawJson) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveRemoteSettings(AppSettings settings) async {
    final encoded = const JsonEncoder.withIndent(
      '  ',
    ).convert(settings.toJson());
    await _upsertRawFile(
      fileName: _settingsFileName,
      mimeType: 'application/json',
      bytes: Uint8List.fromList(utf8.encode(encoded)),
    );
  }

  @override
  Future<List<CoverAsset>> listRemoteCovers() async {
    final files = await _findFilesByNamePrefix(_coverMetadataPrefix);
    final covers = <CoverAsset>[];
    for (final file in files) {
      final rawJson = await _downloadFileTextById(file.id);
      if (rawJson == null || rawJson.trim().isEmpty) {
        continue;
      }

      try {
        covers.add(
          CoverAsset.fromJson(jsonDecode(rawJson) as Map<String, dynamic>),
        );
      } catch (_) {
        continue;
      }
    }

    covers.sort((left, right) => left.id.compareTo(right.id));
    return covers;
  }

  @override
  Future<CoverAsset?> loadRemoteCover(String assetId) async {
    final rawJson = await _downloadJsonFile(_coverMetadataFileName(assetId));
    if (rawJson == null || rawJson.trim().isEmpty) {
      return null;
    }

    try {
      return CoverAsset.fromJson(jsonDecode(rawJson) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Uint8List?> loadRemoteCoverBytes(String assetId) async {
    final asset = await loadRemoteCover(assetId);
    if (asset == null) {
      return null;
    }

    return _downloadFileBytes(_coverBytesFileName(asset));
  }

  @override
  Future<void> saveRemoteCover(CoverAsset asset, Uint8List bytes) async {
    final encodedMetadata = const JsonEncoder.withIndent(
      '  ',
    ).convert(asset.toJson());
    await _upsertRawFile(
      fileName: _coverMetadataFileName(asset.id),
      mimeType: 'application/json',
      bytes: Uint8List.fromList(utf8.encode(encodedMetadata)),
    );
    await _upsertRawFile(
      fileName: _coverBytesFileName(asset),
      mimeType: asset.mimeType,
      bytes: bytes,
    );
  }

  @override
  Future<void> deleteRemoteCover(String assetId) async {
    await _deleteFileByName(_coverMetadataFileName(assetId));

    final byteFiles = await _findFilesByNamePrefix(
      '$_coverBytesPrefix$assetId.',
    );
    for (final file in byteFiles) {
      await _deleteFileById(file.id);
    }
  }

  @override
  Future<String> getRemoteLabel() async {
    return 'Google Drive ($connectionLabel)';
  }

  Future<LibraryDocument?> _loadValidatedDocument(
    String fileName, {
    String? fallbackFileName,
  }) async {
    final rawJson = await _downloadJsonFile(fileName);
    if (rawJson == null || rawJson.trim().isEmpty) {
      return null;
    }

    try {
      return LibraryDocument.fromJson(
        jsonDecode(rawJson) as Map<String, dynamic>,
      );
    } catch (_) {
      if (fallbackFileName == null) {
        return null;
      }

      final fallbackRawJson = await _downloadJsonFile(fallbackFileName);
      if (fallbackRawJson == null || fallbackRawJson.trim().isEmpty) {
        return null;
      }

      try {
        return LibraryDocument.fromJson(
          jsonDecode(fallbackRawJson) as Map<String, dynamic>,
        );
      } catch (_) {
        return null;
      }
    }
  }

  Future<void> _preservePreviousLibraryBackup({
    required String nextContent,
  }) async {
    final currentContent = await _downloadJsonFile(_libraryFileName);
    if (currentContent == null || currentContent.trim().isEmpty) {
      return;
    }

    if (currentContent.trim() == nextContent.trim()) {
      return;
    }

    await _upsertRawFile(
      fileName: _previousLibraryFileName,
      mimeType: 'application/json',
      bytes: Uint8List.fromList(utf8.encode(currentContent)),
    );
  }

  String _coverMetadataFileName(String assetId) {
    return '$_coverMetadataPrefix$assetId.json';
  }

  String _coverBytesFileName(CoverAsset asset) {
    return '$_coverBytesPrefix${asset.id}.${asset.fileExtension}';
  }

  Future<String?> _downloadJsonFile(String fileName) async {
    final bytes = await _downloadFileBytes(fileName);
    if (bytes == null) {
      return null;
    }

    return utf8.decode(bytes);
  }

  Future<String?> _downloadFileTextById(String fileId) async {
    final bytes = await _downloadFileBytesById(fileId);
    if (bytes == null) {
      return null;
    }

    return utf8.decode(bytes);
  }

  Future<Uint8List?> _downloadFileBytes(String fileName) async {
    final fileId = await _findFileIdByName(fileName);
    if (fileId == null) {
      return null;
    }

    return _downloadFileBytesById(fileId);
  }

  Future<Uint8List?> _downloadFileBytesById(String fileId) async {
    final accessToken = await authClient.requestAccessToken(interactive: true);
    final response = await _httpClient.get(
      Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId?alt=media'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );

    if (response.statusCode == 404) {
      return null;
    }
    if (response.statusCode >= 400) {
      throw StateError(
        'Failed to download file $fileId from Google Drive (${response.statusCode}).',
      );
    }

    return response.bodyBytes;
  }

  Future<void> _upsertRawFile({
    required String fileName,
    required String mimeType,
    required Uint8List bytes,
  }) async {
    final accessToken = await authClient.requestAccessToken(interactive: true);
    final fileId = await _findFileIdByName(fileName);
    final uri = fileId == null
        ? Uri.parse(
            'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&fields=id',
          )
        : Uri.parse(
            'https://www.googleapis.com/upload/drive/v3/files/$fileId?uploadType=multipart&fields=id',
          );
    final method = fileId == null ? 'POST' : 'PATCH';
    final boundary =
        'bookshelf_boundary_${DateTime.now().microsecondsSinceEpoch}';
    final metadata = jsonEncode({'name': fileName, 'mimeType': mimeType});

    final builder = BytesBuilder(copy: false)
      ..add(ascii.encode('--$boundary\r\n'))
      ..add(
        ascii.encode('Content-Type: application/json; charset=UTF-8\r\n\r\n'),
      )
      ..add(utf8.encode(metadata))
      ..add(ascii.encode('\r\n--$boundary\r\n'))
      ..add(ascii.encode('Content-Type: $mimeType\r\n\r\n'))
      ..add(bytes)
      ..add(ascii.encode('\r\n--$boundary--'));

    final request = http.Request(method, uri)
      ..headers.addAll({
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'multipart/related; boundary=$boundary',
      })
      ..bodyBytes = builder.takeBytes();

    final response = await http.Response.fromStream(
      await _httpClient.send(request),
    );
    if (response.statusCode >= 400) {
      throw StateError(
        'Failed to upload $fileName to Google Drive (${response.statusCode}).',
      );
    }
  }

  Future<void> _deleteFileByName(String fileName) async {
    final fileId = await _findFileIdByName(fileName);
    if (fileId == null) {
      return;
    }

    await _deleteFileById(fileId);
  }

  Future<void> _deleteFileById(String fileId) async {
    final accessToken = await authClient.requestAccessToken(interactive: true);
    final response = await _httpClient.delete(
      Uri.parse('https://www.googleapis.com/drive/v3/files/$fileId'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );

    if (response.statusCode == 404) {
      return;
    }
    if (response.statusCode >= 400) {
      throw StateError(
        'Failed to delete file $fileId from Google Drive (${response.statusCode}).',
      );
    }
  }

  Future<String?> _findFileIdByName(String fileName) async {
    final files = await _findFiles(
      "name='${fileName.replaceAll("'", r"\'")}' and trashed=false",
    );
    if (files.isEmpty) {
      return null;
    }

    return files.first.id;
  }

  Future<List<_DriveFileSummary>> _findFilesByNamePrefix(String prefix) {
    final escapedPrefix = prefix.replaceAll("'", r"\'");
    return _findFiles("name contains '$escapedPrefix' and trashed=false");
  }

  Future<List<_DriveFileSummary>> _findFiles(String query) async {
    final accessToken = await authClient.requestAccessToken(interactive: true);
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'q': query,
      'fields': 'files(id,name)',
      'pageSize': '100',
      'spaces': 'drive',
    });

    final response = await _httpClient.get(
      uri,
      headers: {'Authorization': 'Bearer $accessToken'},
    );

    if (response.statusCode >= 400) {
      throw StateError(
        'Failed to query Google Drive files (${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final files = (decoded['files'] as List<dynamic>? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    return files
        .map(
          (file) => _DriveFileSummary(
            id: file['id'] as String,
            name: file['name'] as String,
          ),
        )
        .toList();
  }
}

class _DriveFileSummary {
  const _DriveFileSummary({required this.id, required this.name});

  final String id;
  final String name;
}
