import 'dart:typed_data';

import '../models/models.dart';

abstract class FakeRemoteStore {
  bool get isAvailable;

  Future<LibraryDocument?> loadRemoteDocument();

  Future<void> saveRemoteDocument(LibraryDocument document);

  Future<AppSettings?> loadRemoteSettings();

  Future<void> saveRemoteSettings(AppSettings settings);

  Future<List<CoverAsset>> listRemoteCovers();

  Future<CoverAsset?> loadRemoteCover(String assetId);

  Future<Uint8List?> loadRemoteCoverBytes(String assetId);

  Future<void> saveRemoteCover(CoverAsset asset, Uint8List bytes);

  Future<void> deleteRemoteCover(String assetId);

  Future<String> getRemoteLabel();
}
