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
    await _upsertRawJsonFile(_libraryFileName, encoded);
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
    await _upsertRawJsonFile(_settingsFileName, encoded);
  }

  @override
  Future<List<CoverAsset>> listRemoteCovers() async {
    return const [];
  }

  @override
  Future<CoverAsset?> loadRemoteCover(String assetId) async {
    return null;
  }

  @override
  Future<Uint8List?> loadRemoteCoverBytes(String assetId) async {
    return null;
  }

  @override
  Future<void> saveRemoteCover(CoverAsset asset, Uint8List bytes) async {}

  @override
  Future<void> deleteRemoteCover(String assetId) async {}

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

    await _upsertRawJsonFile(_previousLibraryFileName, currentContent);
  }

  Future<String?> _downloadJsonFile(String fileName) async {
    final fileId = await _findFileIdByName(fileName);
    if (fileId == null) {
      return null;
    }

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
        'Failed to download $fileName from Google Drive (${response.statusCode}).',
      );
    }

    return response.body;
  }

  Future<void> _upsertRawJsonFile(String fileName, String encodedJson) async {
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
    final metadata = jsonEncode({
      'name': fileName,
      'mimeType': 'application/json',
    });
    final body =
        '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$metadata\r\n'
        '--$boundary\r\n'
        'Content-Type: application/json; charset=UTF-8\r\n\r\n'
        '$encodedJson\r\n'
        '--$boundary--';

    final request = http.Request(method, uri)
      ..headers.addAll({
        'Authorization': 'Bearer $accessToken',
        'Content-Type': 'multipart/related; boundary=$boundary',
      })
      ..body = body;

    final response = await http.Response.fromStream(
      await _httpClient.send(request),
    );
    if (response.statusCode >= 400) {
      throw StateError(
        'Failed to upload $fileName to Google Drive (${response.statusCode}).',
      );
    }
  }

  Future<String?> _findFileIdByName(String fileName) async {
    final accessToken = await authClient.requestAccessToken(interactive: true);
    final escapedFileName = fileName.replaceAll("'", r"\'");
    final uri = Uri.https('www.googleapis.com', '/drive/v3/files', {
      'q': "name='$escapedFileName' and trashed=false",
      'fields': 'files(id,name)',
      'pageSize': '1',
      'spaces': 'drive',
    });

    final response = await _httpClient.get(
      uri,
      headers: {'Authorization': 'Bearer $accessToken'},
    );

    if (response.statusCode >= 400) {
      throw StateError(
        'Failed to look up $fileName in Google Drive (${response.statusCode}).',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final files = (decoded['files'] as List<dynamic>? ?? const <dynamic>[])
        .cast<Map<String, dynamic>>();
    if (files.isEmpty) {
      return null;
    }

    return files.first['id'] as String?;
  }
}
