import 'dart:convert';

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

        expect(client.files['bookshelf-backup-prev.json'], isNotNull);
        expect(
          LibraryDocument.fromJson(
            jsonDecode(client.files['bookshelf-backup-prev.json']!)
                as Map<String, dynamic>,
          ).syncMetadata.lastKnownRemoteRevision,
          'rev-1',
        );
        expect(
          LibraryDocument.fromJson(
            jsonDecode(client.files['bookshelf-backup.json']!)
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
          content: entry.value,
        );
      }
    }
  }

  final Map<String, _StoredDriveFile> _filesByName = {};
  int _idCounter = 0;

  Map<String, String> get files => {
    for (final entry in _filesByName.entries) entry.key: entry.value.content,
  };

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request is! http.Request) {
      throw UnsupportedError('Only http.Request is supported in tests.');
    }

    if (request.method == 'GET' && request.url.path == '/drive/v3/files') {
      final fileName = _extractFileNameFromQuery(
        request.url.queryParameters['q'],
      );
      final file = _filesByName[fileName];
      final body = jsonEncode({
        'files': file == null
            ? <Map<String, String>>[]
            : [
                {'id': file.id, 'name': fileName},
              ],
      });
      return _ok(body);
    }

    if (request.method == 'GET' &&
        request.url.queryParameters['alt'] == 'media') {
      final file = _fileById(_fileIdFromPath(request.url.path));
      if (file == null) {
        return _response(404, '');
      }
      return _ok(file.content);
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
        content: uploaded.content,
      );
      return _ok('{"id":"$fileId"}');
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

  String _extractFileNameFromQuery(String? query) {
    if (query == null) {
      throw ArgumentError('Missing q parameter.');
    }
    final match = RegExp("name='([^']+)'").firstMatch(query);
    if (match == null) {
      throw ArgumentError('Could not parse file name from query: $query');
    }
    return match.group(1)!;
  }

  _MultipartUpload _parseMultipartUpload(http.Request request) {
    final contentType = request.headers['Content-Type']!;
    final boundary = contentType.split('boundary=').last;
    final segments = request.body.split('--$boundary');
    final metadataPart = segments[1];
    final contentPart = segments[2];

    String extractJsonBody(String part) {
      final splitMarker = '\r\n\r\n';
      final start = part.indexOf(splitMarker);
      if (start == -1) {
        throw StateError('Multipart body is missing JSON content.');
      }
      return part.substring(start + splitMarker.length).trim();
    }

    final metadataJson = extractJsonBody(metadataPart);
    final contentJson = extractJsonBody(contentPart);
    final metadata = jsonDecode(metadataJson) as Map<String, dynamic>;

    return _MultipartUpload(
      name: metadata['name'] as String,
      content: contentJson,
    );
  }

  http.StreamedResponse _ok(String body) => _response(200, body);

  http.StreamedResponse _response(int statusCode, String body) {
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(body)),
      statusCode,
      headers: {'content-type': 'application/json'},
    );
  }
}

class _StoredDriveFile {
  const _StoredDriveFile({required this.id, required this.content});

  final String id;
  final String content;
}

class _MultipartUpload {
  const _MultipartUpload({required this.name, required this.content});

  final String name;
  final String content;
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
