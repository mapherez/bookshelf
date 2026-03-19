import 'dart:typed_data';

import '../models/models.dart';
import 'fake_remote_store.dart';

class UnavailableRemoteStore implements FakeRemoteStore {
  const UnavailableRemoteStore({required this.label});

  final String label;

  @override
  bool get isAvailable => false;

  @override
  Future<void> deleteRemoteCover(String assetId) async {}

  @override
  Future<String> getRemoteLabel() async => label;

  @override
  Future<CoverAsset?> loadRemoteCover(String assetId) async => null;

  @override
  Future<Uint8List?> loadRemoteCoverBytes(String assetId) async => null;

  @override
  Future<LibraryDocument?> loadRemoteDocument() async => null;

  @override
  Future<AppSettings?> loadRemoteSettings() async => null;

  @override
  Future<List<CoverAsset>> listRemoteCovers() async => const [];

  @override
  Future<void> saveRemoteCover(CoverAsset asset, Uint8List bytes) async {}

  @override
  Future<void> saveRemoteDocument(LibraryDocument document) async {}

  @override
  Future<void> saveRemoteSettings(AppSettings settings) async {}
}
