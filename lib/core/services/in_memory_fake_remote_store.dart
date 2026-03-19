import 'dart:typed_data';

import '../models/models.dart';
import 'fake_remote_store.dart';

class InMemoryFakeRemoteStore implements FakeRemoteStore {
  InMemoryFakeRemoteStore({
    LibraryDocument? initialDocument,
    AppSettings? initialSettings,
  }) : _document = initialDocument,
       _settings = initialSettings;

  LibraryDocument? _document;
  AppSettings? _settings;
  final Map<String, CoverAsset> _coverAssets = {};
  final Map<String, Uint8List> _coverBytes = {};

  @override
  bool get isAvailable => true;

  @override
  Future<List<CoverAsset>> listRemoteCovers() async {
    return _coverAssets.values.toList();
  }

  @override
  Future<LibraryDocument?> loadRemoteDocument() async {
    return _document;
  }

  @override
  Future<void> saveRemoteDocument(LibraryDocument document) async {
    _document = document;
  }

  @override
  Future<AppSettings?> loadRemoteSettings() async {
    return _settings;
  }

  @override
  Future<void> saveRemoteSettings(AppSettings settings) async {
    _settings = settings;
  }

  @override
  Future<CoverAsset?> loadRemoteCover(String assetId) async {
    return _coverAssets[assetId];
  }

  @override
  Future<Uint8List?> loadRemoteCoverBytes(String assetId) async {
    return _coverBytes[assetId];
  }

  @override
  Future<void> saveRemoteCover(CoverAsset asset, Uint8List bytes) async {
    _coverAssets[asset.id] = asset;
    _coverBytes[asset.id] = bytes;
  }

  @override
  Future<void> deleteRemoteCover(String assetId) async {
    _coverAssets.remove(assetId);
    _coverBytes.remove(assetId);
  }

  @override
  Future<String> getRemoteLabel() async {
    return 'Remote simulator (memory)';
  }
}
