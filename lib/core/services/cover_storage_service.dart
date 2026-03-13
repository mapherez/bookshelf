import 'dart:typed_data';

import '../models/cover_asset.dart';

abstract class CoverStorageService {
  Future<List<CoverAsset>> listCovers();

  Future<CoverAsset> saveCover({
    required Uint8List bytes,
    required String mimeType,
    required String fileExtension,
    String? assetId,
  });

  Future<CoverAsset?> getCover(String assetId);

  Future<Uint8List?> readCoverBytes(String assetId);

  Future<void> deleteCover(String assetId);
}
