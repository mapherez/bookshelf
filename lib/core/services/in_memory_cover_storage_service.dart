import 'dart:typed_data';

import '../models/cover_asset.dart';
import 'cover_storage_service.dart';

class InMemoryCoverStorageService implements CoverStorageService {
  final Map<String, CoverAsset> _assets = {};
  final Map<String, Uint8List> _bytesByAssetId = {};

  @override
  Future<List<CoverAsset>> listCovers() async {
    return _assets.values.toList();
  }

  @override
  Future<void> deleteCover(String assetId) async {
    _assets.remove(assetId);
    _bytesByAssetId.remove(assetId);
  }

  @override
  Future<CoverAsset?> getCover(String assetId) async {
    return _assets[assetId];
  }

  @override
  Future<Uint8List?> readCoverBytes(String assetId) async {
    return _bytesByAssetId[assetId];
  }

  @override
  Future<CoverAsset> saveCover({
    required Uint8List bytes,
    required String mimeType,
    required String fileExtension,
    String? assetId,
  }) async {
    final id = assetId ?? 'cover_${DateTime.now().microsecondsSinceEpoch}';
    final existing = _assets[id];
    final now = DateTime.now().toUtc();
    final asset = CoverAsset(
      id: id,
      mimeType: mimeType,
      fileExtension: fileExtension.replaceFirst('.', '').toLowerCase(),
      byteLength: bytes.length,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );
    _assets[id] = asset;
    _bytesByAssetId[id] = bytes;
    return asset;
  }
}
