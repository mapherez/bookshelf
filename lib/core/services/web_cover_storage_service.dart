import 'dart:typed_data';

import '../models/cover_asset.dart';
import 'cover_storage_service.dart';
import 'web_database_factory.dart';
import 'web_database_opener.dart';
import 'web_storage_namespace.dart';

class WebCoverStorageService implements CoverStorageService {
  WebCoverStorageService({
    WebStorageNamespace namespace = WebStorageNamespace.guest,
    WebDatabaseOpener databaseOpener = openLibraryDatabase,
  }) : _namespace = namespace,
       _databaseOpener = databaseOpener;

  static const _storeName = 'cover_assets';
  static const _remoteCoverPrefix = 'remote_cover_';

  final WebStorageNamespace _namespace;
  final WebDatabaseOpener _databaseOpener;

  @override
  Future<List<CoverAsset>> listCovers() async {
    final database = await _databaseOpener();
    final transaction = database.transaction(_storeName, 'readonly');
    final records = await transaction.objectStore(_storeName).getAll();
    await transaction.completed;
    database.close();

    return records
        .map((record) => Map<String, dynamic>.from(record as Map))
        .where(_isLocalRecordForNamespace)
        .map(
          (record) => CoverAsset.fromJson(
            Map<String, dynamic>.from(record['metadata'] as Map),
          ),
        )
        .toList();
  }

  @override
  Future<void> deleteCover(String assetId) async {
    final database = await _databaseOpener();
    final transaction = database.transaction(_storeName, 'readwrite');
    final store = transaction.objectStore(_storeName);
    await store.delete(_namespace.scopedCoverKey(assetId));
    if (_namespace.isGuest) {
      await store.delete(assetId);
    }
    await transaction.completed;
    database.close();
  }

  @override
  Future<CoverAsset?> getCover(String assetId) async {
    final record = await _readRecord(assetId);
    if (record == null) {
      return null;
    }

    return CoverAsset.fromJson(
      Map<String, dynamic>.from(record['metadata'] as Map),
    );
  }

  @override
  Future<Uint8List?> readCoverBytes(String assetId) async {
    final record = await _readRecord(assetId);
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
  Future<CoverAsset> saveCover({
    required Uint8List bytes,
    required String mimeType,
    required String fileExtension,
    String? assetId,
  }) async {
    final id = assetId ?? _generateAssetId();
    final now = DateTime.now().toUtc();
    final existing = await getCover(id);
    final asset = CoverAsset(
      id: id,
      mimeType: mimeType,
      fileExtension: _normalizeExtension(fileExtension),
      byteLength: bytes.length,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    final database = await _databaseOpener();
    final transaction = database.transaction(_storeName, 'readwrite');
    await transaction.objectStore(_storeName).put({
      'id': _namespace.scopedCoverKey(id),
      'metadata': asset.toJson(),
      'bytes': bytes,
    }, _namespace.scopedCoverKey(id));
    await transaction.completed;
    database.close();

    return asset;
  }

  Future<Map<String, dynamic>?> _readRecord(String assetId) async {
    final database = await _databaseOpener();
    final transaction = database.transaction(_storeName, 'readonly');
    final store = transaction.objectStore(_storeName);
    final scopedRecord = await store.getObject(
      _namespace.scopedCoverKey(assetId),
    );
    final legacyRecord = _namespace.isGuest
        ? await store.getObject(assetId)
        : null;
    await transaction.completed;
    database.close();

    final rawRecord = scopedRecord ?? legacyRecord;
    if (rawRecord == null) {
      return null;
    }

    return Map<String, dynamic>.from(rawRecord as Map);
  }

  bool _isLocalRecordForNamespace(Map<String, dynamic> record) {
    final recordKey = record['id'] as String?;
    if (recordKey == null || recordKey.startsWith(_remoteCoverPrefix)) {
      return false;
    }

    if (_namespace.isScopedCoverRecordKey(recordKey)) {
      return true;
    }

    return _namespace.isGuest && !recordKey.contains('::');
  }

  String _generateAssetId() {
    return 'cover_${DateTime.now().microsecondsSinceEpoch}';
  }

  String _normalizeExtension(String extension) {
    return extension.replaceFirst('.', '').toLowerCase();
  }
}
