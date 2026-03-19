import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:bookshelf/core/models/models.dart';
import 'package:bookshelf/core/services/google_drive_auth_client.dart';
import 'package:bookshelf/core/services/google_drive_remote_store.dart';
import 'package:bookshelf/core/services/library_seed_data.dart';

void main() {
  group('GoogleDriveRemoteStore', () {
    test(
      'saveRemoteDocument preserves previous backup before overwrite',
      () async {
        final client = _FakeDriveHttpClient(
          files: {
            'bookshelf-backup.json': _encodedDocument(
              _documentWithRevision('rev-1'),
            ),
          },
        );
        final store = GoogleDriveRemoteStore(
          authClient: const _FakeGoogleDriveAuthClient(),
          connectionLabel: 'reader@example.com',
          httpClient: client,
        );

        await store.saveRemoteDocument(_documentWithRevision('rev-2'));

        expect(client.textFiles['bookshelf-backup-prev.json'], isNotNull);
        expect(
          LibraryDocument.fromJson(
            jsonDecode(client.textFiles['bookshelf-backup-prev.json']!)
                as Map<String, dynamic>,
          ).syncMetadata.lastKnownRemoteRevision,
          'rev-1',
        );
        expect(
          LibraryDocument.fromJson(
            jsonDecode(client.textFiles['bookshelf-backup.json']!)
                as Map<String, dynamic>,
          ).syncMetadata.lastKnownRemoteRevision,
          'rev-2',
        );
      },
    );

    test(
      'loadRemoteDocument falls back to previous backup when primary is corrupt',
      () async {
        final fallbackDocument = _documentWithRevision('fallback-rev');
        final client = _FakeDriveHttpClient(
          files: {
            'bookshelf-backup.json': '{not-valid-json',
            'bookshelf-backup-prev.json': _encodedDocument(fallbackDocument),
          },
        );
        final store = GoogleDriveRemoteStore(
          authClient: const _FakeGoogleDriveAuthClient(),
          connectionLabel: 'reader@example.com',
          httpClient: client,
        );

        final loaded = await store.loadRemoteDocument();

        expect(loaded, isNotNull);
        expect(loaded!.syncMetadata.lastKnownRemoteRevision, 'fallback-rev');
      },
    );

    test(
      'loadRemoteDocument returns null when primary and previous backups are corrupt',
      () async {
        final client = _FakeDriveHttpClient(
          files: {
            'bookshelf-backup.json': '{not-valid-json',
            'bookshelf-backup-prev.json': '{also-not-valid-json',
          },
        );
        final store = GoogleDriveRemoteStore(
          authClient: const _FakeGoogleDriveAuthClient(),
          connectionLabel: 'reader@example.com',
          httpClient: client,
        );

        expect(await store.loadRemoteDocument(), isNull);
      },
    );

    test(
      'loadRemoteSettings returns null when settings backup is corrupt',
      () async {
        final client = _FakeDriveHttpClient(
          files: {'settings.json': '{not-valid-json'},
        );
        final store = GoogleDriveRemoteStore(
          authClient: const _FakeGoogleDriveAuthClient(),
          connectionLabel: 'reader@example.com',
          httpClient: client,
        );

        expect(await store.loadRemoteSettings(), isNull);
      },
    );

    test('save and load remote cover stores metadata and bytes', () async {
      final client = _FakeDriveHttpClient();
      final store = GoogleDriveRemoteStore(
        authClient: const _FakeGoogleDriveAuthClient(),
        connectionLabel: 'reader@example.com',
        httpClient: client,
      );
      final asset = CoverAsset(
        id: 'cover_dune',
        mimeType: 'image/jpeg',
        fileExtension: 'jpg',
        byteLength: 4,
        createdAt: DateTime.utc(2026, 3, 19, 10),
        updatedAt: DateTime.utc(2026, 3, 19, 10),
      );
      final bytes = Uint8List.fromList([1, 2, 3, 4]);

      await store.saveRemoteCover(asset, bytes);

      final loadedAsset = await store.loadRemoteCover(asset.id);
      final loadedBytes = await store.loadRemoteCoverBytes(asset.id);

      expect(loadedAsset, isNotNull);
      expect(loadedAsset!.mimeType, 'image/jpeg');
      expect(loadedBytes, bytes);
      expect(client.binaryFiles['cover-bytes-cover_dune.jpg'], bytes);
    });

    test('listRemoteCovers returns metadata files only', () async {
      final client = _FakeDriveHttpClient();
      final store = GoogleDriveRemoteStore(
        authClient: const _FakeGoogleDriveAuthClient(),
        connectionLabel: 'reader@example.com',
        httpClient: client,
      );

      await store.saveRemoteCover(
        CoverAsset(
          id: 'cover_a',
          mimeType: 'image/png',
          fileExtension: 'png',
          byteLength: 2,
          createdAt: DateTime.utc(2026, 3, 19, 10),
          updatedAt: DateTime.utc(2026, 3, 19, 10),
        ),
        Uint8List.fromList([9, 8]),
      );
      await store.saveRemoteCover(
        CoverAsset(
          id: 'cover_b',
          mimeType: 'image/jpeg',
          fileExtension: 'jpg',
          byteLength: 3,
          createdAt: DateTime.utc(2026, 3, 19, 11),
          updatedAt: DateTime.utc(2026, 3, 19, 11),
        ),
        Uint8List.fromList([7, 6, 5]),
      );

      final covers = await store.listRemoteCovers();

      expect(covers.map((cover) => cover.id), ['cover_a', 'cover_b']);
    });

    test('deleteRemoteCover removes metadata and bytes files', () async {
      final client = _FakeDriveHttpClient();
      final store = GoogleDriveRemoteStore(
        authClient: const _FakeGoogleDriveAuthClient(),
        connectionLabel: 'reader@example.com',
        httpClient: client,
      );
      final asset = CoverAsset(
        id: 'cover_cleanup',
        mimeType: 'image/png',
        fileExtension: 'png',
        byteLength: 2,
        createdAt: DateTime.utc(2026, 3, 19, 10),
        updatedAt: DateTime.utc(2026, 3, 19, 10),
      );

      await store.saveRemoteCover(asset, Uint8List.fromList([4, 2]));
      await store.deleteRemoteCover(asset.id);

      expect(await store.loadRemoteCover(asset.id), isNull);
      expect(await store.loadRemoteCoverBytes(asset.id), isNull);
      expect(
        client.binaryFiles.containsKey('cover-bytes-cover_cleanup.png'),
        isFalse,
      );
      expect(
        client.textFiles.containsKey('cover-meta-cover_cleanup.json'),
        isFalse,
      );
    });
  });
}

class _FakeGoogleDriveAuthClient implements GoogleDriveAuthClient {
  const _FakeGoogleDriveAuthClient();

  @override
  bool get isConfigured => true;

  @override
  Future<void> disconnect() async {}

  @override
  Future<GoogleDriveUserProfile> fetchCurrentUserProfile() async {
    return const GoogleDriveUserProfile(
      email: 'reader@example.com',
      displayName: 'Reader',
    );
  }

  @override
  Future<String> requestAccessToken({bool interactive = false}) async =>
      'token';
}

class _FakeDriveHttpClient extends http.BaseClient {
  _FakeDriveHttpClient({Map<String, String>? files}) {
    if (files != null) {
      for (final entry in files.entries) {
        final id = _allocateId(entry.key);
        _filesByName[entry.key] = _StoredDriveFile(
          id: id,
          name: entry.key,
          bytes: Uint8List.fromList(utf8.encode(entry.value)),
          mimeType: 'application/json',
        );
      }
    }
  }

  final Map<String, _StoredDriveFile> _filesByName = {};
  int _idCounter = 0;

  Map<String, String> get textFiles => {
    for (final entry in _filesByName.entries)
      if (entry.value.mimeType == 'application/json')
        entry.key: utf8.decode(entry.value.bytes),
  };

  Map<String, Uint8List> get binaryFiles => {
    for (final entry in _filesByName.entries)
      if (entry.value.mimeType != 'application/json')
        entry.key: entry.value.bytes,
  };

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request is! http.Request) {
      throw UnsupportedError('Only http.Request is supported in tests.');
    }

    if (request.method == 'GET' && request.url.path == '/drive/v3/files') {
      final matches = _matchFiles(request.url.queryParameters['q']);
      final body = jsonEncode({
        'files': matches
            .map((file) => {'id': file.id, 'name': file.name})
            .toList(),
      });
      return _okBytes(Uint8List.fromList(utf8.encode(body)));
    }

    if (request.method == 'GET' &&
        request.url.queryParameters['alt'] == 'media') {
      final file = _fileById(_fileIdFromPath(request.url.path));
      if (file == null) {
        return _responseBytes(404, Uint8List(0));
      }
      return _okBytes(file.bytes);
    }

    if (request.method == 'DELETE' &&
        request.url.path.startsWith('/drive/v3/files/')) {
      final fileId = _fileIdFromPath(request.url.path);
      _filesByName.removeWhere((_, file) => file.id == fileId);
      return _responseBytes(204, Uint8List(0));
    }

    if ((request.method == 'POST' || request.method == 'PATCH') &&
        request.url.path.startsWith('/upload/drive/v3/files')) {
      final uploaded = _parseMultipartUpload(request);
      final existingId = request.method == 'PATCH'
          ? _fileIdFromPath(request.url.path)
          : null;
      final fileId = existingId ?? _allocateId(uploaded.name);
      _filesByName[uploaded.name] = _StoredDriveFile(
        id: fileId,
        name: uploaded.name,
        bytes: uploaded.bytes,
        mimeType: uploaded.mimeType,
      );
      return _okBytes(Uint8List.fromList(utf8.encode('{"id":"$fileId"}')));
    }

    throw UnsupportedError(
      'Unhandled request: ${request.method} ${request.url}',
    );
  }

  String _allocateId(String name) =>
      'file-${_idCounter++}-${name.hashCode.abs()}';

  _StoredDriveFile? _fileById(String fileId) {
    for (final file in _filesByName.values) {
      if (file.id == fileId) {
        return file;
      }
    }
    return null;
  }

  String _fileIdFromPath(String path) => path.split('/').last;

  List<_StoredDriveFile> _matchFiles(String? query) {
    if (query == null) {
      throw ArgumentError('Missing q parameter.');
    }

    final exact = RegExp("name='([^']+)' and trashed=false").firstMatch(query);
    if (exact != null) {
      final file = _filesByName[exact.group(1)!];
      return file == null ? const [] : [file];
    }

    final contains = RegExp(
      "name contains '([^']+)' and trashed=false",
    ).firstMatch(query);
    if (contains != null) {
      final prefix = contains.group(1)!;
      return _filesByName.values
          .where((file) => file.name.contains(prefix))
          .toList()
        ..sort((left, right) => left.name.compareTo(right.name));
    }

    throw ArgumentError('Unsupported query: $query');
  }

  _MultipartUpload _parseMultipartUpload(http.Request request) {
    final contentType = request.headers['Content-Type']!;
    final boundary = contentType.split('boundary=').last;
    final body = latin1.decode(request.bodyBytes);
    final segments = body.split('--$boundary');
    final metadataPart = segments[1];
    final bytesPart = segments[2];

    _ParsedPart parsePart(String part) {
      final headerSeparator = '\r\n\r\n';
      final separatorIndex = part.indexOf(headerSeparator);
      if (separatorIndex == -1) {
        throw StateError('Multipart body is missing content.');
      }
      final headersText = part.substring(0, separatorIndex);
      var contentText = part.substring(separatorIndex + headerSeparator.length);
      if (contentText.endsWith('\r\n')) {
        contentText = contentText.substring(0, contentText.length - 2);
      }
      final mimeMatch = RegExp(
        'Content-Type: ([^\r\n]+)',
      ).firstMatch(headersText);
      return _ParsedPart(
        mimeType: mimeMatch?.group(1)?.trim() ?? 'application/octet-stream',
        bytes: Uint8List.fromList(latin1.encode(contentText)),
      );
    }

    final metadata = parsePart(metadataPart);
    final payload = parsePart(bytesPart);
    final metadataJson = utf8.decode(metadata.bytes);
    final decoded = jsonDecode(metadataJson) as Map<String, dynamic>;

    return _MultipartUpload(
      name: decoded['name'] as String,
      mimeType: payload.mimeType,
      bytes: payload.bytes,
    );
  }

  http.StreamedResponse _okBytes(Uint8List body) => _responseBytes(200, body);

  http.StreamedResponse _responseBytes(int statusCode, Uint8List body) {
    return http.StreamedResponse(
      Stream<List<int>>.value(body),
      statusCode,
      headers: const {'content-type': 'application/json'},
    );
  }
}

class _StoredDriveFile {
  const _StoredDriveFile({
    required this.id,
    required this.name,
    required this.bytes,
    required this.mimeType,
  });

  final String id;
  final String name;
  final Uint8List bytes;
  final String mimeType;
}

class _MultipartUpload {
  const _MultipartUpload({
    required this.name,
    required this.mimeType,
    required this.bytes,
  });

  final String name;
  final String mimeType;
  final Uint8List bytes;
}

class _ParsedPart {
  const _ParsedPart({required this.mimeType, required this.bytes});

  final String mimeType;
  final Uint8List bytes;
}

LibraryDocument _documentWithRevision(String revision) {
  return sampleLibraryDocument.copyWith(
    syncMetadata: sampleLibraryDocument.syncMetadata.copyWith(
      lastKnownRemoteRevision: revision,
    ),
  );
}

String _encodedDocument(LibraryDocument document) {
  return const JsonEncoder.withIndent('  ').convert(document.toJson());
}
