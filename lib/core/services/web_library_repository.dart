import 'dart:convert';

import '../models/models.dart';
import 'library_repository.dart';
import 'library_seed_data.dart';
import 'web_database_factory.dart';

class WebLibraryRepository extends LibraryRepository {
  WebLibraryRepository();

  static const _documentKey = 'library_document';

  @override
  Future<LibraryDocument> loadDocument() async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction('documents', 'readonly');
    final store = transaction.objectStore('documents');
    final rawJson = await store.getObject(_documentKey) as String?;
    await transaction.completed;
    database.close();

    if (rawJson == null || rawJson.trim().isEmpty) {
      final initialDocument = _createInitialDocument();
      await saveDocument(initialDocument);
      return initialDocument;
    }

    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    return LibraryDocument.fromJson(decoded);
  }

  @override
  Future<void> saveDocument(LibraryDocument document) async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction('documents', 'readwrite');
    final store = transaction.objectStore('documents');
    final encoded = const JsonEncoder.withIndent('  ').convert(document.toJson());
    await store.put(encoded, _documentKey);
    await transaction.completed;
    database.close();
  }

  Future<String> getLibraryRootPath() async {
    return 'Browser IndexedDB';
  }

  LibraryDocument _createInitialDocument() {
    return LibraryDocument.initial(
      libraryData: sampleLibraryData,
      deviceId: 'web-device-${DateTime.now().microsecondsSinceEpoch}',
    );
  }
}
