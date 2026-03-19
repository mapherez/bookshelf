import 'dart:convert';
import 'dart:typed_data';

import '../models/models.dart';
import 'fake_remote_store.dart';
import 'web_database_factory.dart';

class WebFakeRemoteStore implements FakeRemoteStore {
  static const _documentKey = 'remote_library_document';
  static const _settingsKey = 'remote_app_settings';
  static const _remoteCoverPrefix = 'remote_cover_';

  @override
  bool get isAvailable => true;

  @override
  Future<List<CoverAsset>> listRemoteCovers() async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction('cover_assets', 'readonly');
    final records = await transaction.objectStore('cover_assets').getAll();
    await transaction.completed;
    database.close();

    return records
        .map((record) => Map<String, dynamic>.from(record as Map))
        .where(
          (record) =>
              (record['id'] as String?)?.startsWith(_remoteCoverPrefix) ??
              false,
        )
        .map(
          (record) => CoverAsset.fromJson(
            Map<String, dynamic>.from(record['metadata'] as Map),
          ),
        )
        .toList();
  }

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

    return LibraryDocument.fromJson(
      jsonDecode(rawJson) as Map<String, dynamic>,
    );
  }

  @override
  Future<void> saveRemoteDocument(LibraryDocument document) async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction('documents', 'readwrite');
    final store = transaction.objectStore('documents');
    final encoded = const JsonEncoder.withIndent(
      '  ',
    ).convert(document.toJson());
    await store.put(encoded, _documentKey);
    await transaction.completed;
    database.close();
  }

  @override
  Future<AppSettings?> loadRemoteSettings() async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction('settings', 'readonly');
    final store = transaction.objectStore('settings');
    final rawJson = await store.getObject(_settingsKey) as String?;
    await transaction.completed;
    database.close();

    if (rawJson == null || rawJson.trim().isEmpty) {
      return null;
    }

    return AppSettings.fromJson(jsonDecode(rawJson) as Map<String, dynamic>);
  }

  @override
  Future<void> saveRemoteSettings(AppSettings settings) async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction('settings', 'readwrite');
    final store = transaction.objectStore('settings');
    final encoded = const JsonEncoder.withIndent(
      '  ',
    ).convert(settings.toJson());
    await store.put(encoded, _settingsKey);
    await transaction.completed;
    database.close();
  }

  @override
  Future<CoverAsset?> loadRemoteCover(String assetId) async {
    final record = await _readRemoteCoverRecord(assetId);
    if (record == null) {
      return null;
    }

    return CoverAsset.fromJson(
      Map<String, dynamic>.from(record['metadata'] as Map),
    );
  }

  @override
  Future<Uint8List?> loadRemoteCoverBytes(String assetId) async {
    final record = await _readRemoteCoverRecord(assetId);
    if (record == null) {
      return null;
    }

    final bytes = record['bytes'];
    if (bytes is Uint8List) {
      return bytes;
    }
    if (bytes is List<int>) {
      return Uint8List.fromList(bytes);
    }
    return null;
  }

  @override
  Future<void> saveRemoteCover(CoverAsset asset, Uint8List bytes) async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction('cover_assets', 'readwrite');
    await transaction.objectStore('cover_assets').put({
      'id': _remoteCoverKey(asset.id),
      'metadata': asset.toJson(),
      'bytes': bytes,
    }, _remoteCoverKey(asset.id));
    await transaction.completed;
    database.close();
  }

  @override
  Future<void> deleteRemoteCover(String assetId) async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction('cover_assets', 'readwrite');
    await transaction
        .objectStore('cover_assets')
        .delete(_remoteCoverKey(assetId));
    await transaction.completed;
    database.close();
  }

  @override
  Future<String> getRemoteLabel() async {
    return 'Remote simulator (IndexedDB)';
  }

  Future<Map<String, dynamic>?> _readRemoteCoverRecord(String assetId) async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction('cover_assets', 'readonly');
    final rawRecord = await transaction
        .objectStore('cover_assets')
        .getObject(_remoteCoverKey(assetId));
    await transaction.completed;
    database.close();

    if (rawRecord == null) {
      return null;
    }

    return Map<String, dynamic>.from(rawRecord as Map);
  }

  String _remoteCoverKey(String assetId) => '$_remoteCoverPrefix$assetId';
}
