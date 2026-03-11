import 'dart:convert';

import '../models/models.dart';
import 'fake_remote_store.dart';
import 'web_database_factory.dart';

class WebFakeRemoteStore implements FakeRemoteStore {
  static const _documentKey = 'remote_library_document';

  @override
  Future<LibraryDocument?> loadRemoteDocument() async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction('documents', 'readonly');
    final store = transaction.objectStore('documents');
    final rawJson = await store.getObject(_documentKey) as String?;
    await transaction.completed;
    database.close();

    if (rawJson == null || rawJson.trim().isEmpty) {
      return null;
    }

    return LibraryDocument.fromJson(jsonDecode(rawJson) as Map<String, dynamic>);
  }

  @override
  Future<void> saveRemoteDocument(LibraryDocument document) async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction('documents', 'readwrite');
    final store = transaction.objectStore('documents');
    final encoded = const JsonEncoder.withIndent('  ').convert(document.toJson());
    await store.put(encoded, _documentKey);
    await transaction.completed;
    database.close();
  }

  @override
  Future<String> getRemoteLabel() async {
    return 'Remote simulator (IndexedDB)';
  }
}
