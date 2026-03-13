import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class IsbnLookupResult {
  const IsbnLookupResult({
    required this.isbn,
    required this.title,
    required this.author,
    required this.coverBytes,
    required this.coverMimeType,
    required this.coverFileExtension,
  });

  final String isbn;
  final String title;
  final String author;
  final Uint8List? coverBytes;
  final String? coverMimeType;
  final String? coverFileExtension;
}

class OpenLibraryIsbnLookupService {
  OpenLibraryIsbnLookupService({
    http.Client? client,
  }) : _client = client ?? http.Client();

  final http.Client _client;

  Future<IsbnLookupResult?> lookupByIsbn(String rawIsbn) async {
    final isbn = _normalizeIsbn(rawIsbn);
    if (isbn.isEmpty) {
      return null;
    }

    final searchUri = Uri.https('openlibrary.org', '/search.json', {
      'q': 'isbn:$isbn',
      'limit': '1',
    });

    final searchResponse = await _client.get(
      searchUri,
      headers: const {
        'Accept': 'application/json',
        'User-Agent': 'BookshelfApp/1.0',
      },
    );

    if (searchResponse.statusCode != 200) {
      return null;
    }

    final decoded = jsonDecode(searchResponse.body) as Map<String, dynamic>;
    final docs = (decoded['docs'] as List?) ?? const [];
    if (docs.isEmpty) {
      return null;
    }

    final first = docs.first as Map<String, dynamic>;
    final title = (first['title'] as String?)?.trim();
    final authors = ((first['author_name'] as List?) ?? const [])
        .whereType<String>()
        .map((author) => author.trim())
        .where((author) => author.isNotEmpty)
        .toList();

    if (title == null || title.isEmpty || authors.isEmpty) {
      return null;
    }

    final cover = await _fetchCover(isbn);

    return IsbnLookupResult(
      isbn: isbn,
      title: title,
      author: authors.first,
      coverBytes: cover?.bytes,
      coverMimeType: cover?.mimeType,
      coverFileExtension: cover?.fileExtension,
    );
  }

  Future<_FetchedCover?> _fetchCover(String isbn) async {
    final coverUri = Uri.parse(
      'https://covers.openlibrary.org/b/isbn/$isbn-L.jpg?default=false',
    );

    final response = await _client.get(
      coverUri,
      headers: const {
        'User-Agent': 'BookshelfApp/1.0',
      },
    );

    if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
      return null;
    }

    final mimeType = response.headers['content-type']?.split(';').first.trim() ??
        'image/jpeg';
    return _FetchedCover(
      bytes: response.bodyBytes,
      mimeType: mimeType,
      fileExtension: _extensionFromMimeType(mimeType),
    );
  }

  String _normalizeIsbn(String rawIsbn) {
    return rawIsbn.replaceAll(RegExp(r'[^0-9Xx]'), '').toUpperCase();
  }

  String _extensionFromMimeType(String mimeType) {
    return switch (mimeType.toLowerCase()) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      'image/gif' => 'gif',
      _ => 'jpg',
    };
  }
}

class _FetchedCover {
  const _FetchedCover({
    required this.bytes,
    required this.mimeType,
    required this.fileExtension,
  });

  final Uint8List bytes;
  final String mimeType;
  final String fileExtension;
}
