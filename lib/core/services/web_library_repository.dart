import 'dart:convert';

import '../models/models.dart';
import 'library_repository.dart';
import 'library_seed_data.dart';
import 'web_database_factory.dart';
import 'web_database_opener.dart';
import 'web_storage_namespace.dart';

class WebLibraryRepository extends LibraryRepository {
  WebLibraryRepository({
    WebStorageNamespace namespace = WebStorageNamespace.guest,
    WebDatabaseOpener databaseOpener = openLibraryDatabase,
  }) : _namespace = namespace,
       _databaseOpener = databaseOpener;

  static const _documentKey = 'library_document';

  final WebStorageNamespace _namespace;
  final WebDatabaseOpener _databaseOpener;

  @override
  Future<LibraryDocument> loadDocument() async {
    final rawJson = await _loadRawDocumentJson();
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
    final database = await _databaseOpener();
    final transaction = database.transaction('documents', 'readwrite');
    final store = transaction.objectStore('documents');
    final encoded = const JsonEncoder.withIndent(
      '  ',
    ).convert(document.toJson());
    await store.put(encoded, _namespace.scopedDocumentKey(_documentKey));
    await transaction.completed;
    database.close();
  }

  Future<String> getLibraryRootPath() async {
    return 'Browser IndexedDB (${_namespace.id})';
  }

  Future<String?> _loadRawDocumentJson() async {
    final database = await _databaseOpener();
    final transaction = database.transaction('documents', 'readonly');
    final store = transaction.objectStore('documents');
    final scopedJson =
        await store.getObject(_namespace.scopedDocumentKey(_documentKey))
            as String?;
    final legacyJson = _namespace.isGuest
        ? await store.getObject(_documentKey) as String?
        : null;
    await transaction.completed;
    database.close();
    return scopedJson ?? legacyJson;
  }

  LibraryDocument _createInitialDocument() {
    return LibraryDocument.initial(
      libraryData: sampleLibraryData,
      deviceId: 'web-device-${DateTime.now().microsecondsSinceEpoch}',
    );
  }
}
