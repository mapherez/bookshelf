import 'dart:typed_data';

import '../models/cover_asset.dart';
import 'cover_storage_service.dart';
import 'web_database_factory.dart';

class WebCoverStorageService implements CoverStorageService {
  static const _storeName = 'cover_assets';

  @override
  Future<List<CoverAsset>> listCovers() async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction(_storeName, 'readonly');
    final records = await transaction.objectStore(_storeName).getAll();
    await transaction.completed;
    database.close();

    return records
        .map((record) => Map<String, dynamic>.from(record as Map))
        .map((record) => CoverAsset.fromJson(
              Map<String, dynamic>.from(record['metadata'] as Map),
            ))
        .toList();
  }

  @override
  Future<void> deleteCover(String assetId) async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction(_storeName, 'readwrite');
    await transaction.objectStore(_storeName).delete(assetId);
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

    final database = await openLibraryDatabase();
    final transaction = database.transaction(_storeName, 'readwrite');
    await transaction.objectStore(_storeName).put({
      'id': id,
      'metadata': asset.toJson(),
      'bytes': bytes,
    }, id);
    await transaction.completed;
    database.close();

    return asset;
  }

  Future<Map<String, dynamic>?> _readRecord(String assetId) async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction(_storeName, 'readonly');
    final rawRecord = await transaction.objectStore(_storeName).getObject(assetId);
    await transaction.completed;
    database.close();

    if (rawRecord == null) {
      return null;
    }

    return Map<String, dynamic>.from(rawRecord as Map);
  }

  String _generateAssetId() {
    return 'cover_${DateTime.now().microsecondsSinceEpoch}';
  }

  String _normalizeExtension(String extension) {
    return extension.replaceFirst('.', '').toLowerCase();
  }
}
