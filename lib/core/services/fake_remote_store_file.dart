import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../models/models.dart';
import 'fake_remote_store.dart';

class FileFakeRemoteStore implements FakeRemoteStore {
  static const _libraryFolderName = 'MyLibrary';
  static const _remoteFileName = 'remote_books.json';
  static const _remoteSettingsFileName = 'remote_settings.json';
  static const _remoteCoversFolderName = 'remote_covers';

  @override
  bool get isAvailable => true;

  @override
  Future<List<CoverAsset>> listRemoteCovers() async {
    final directory = await _remoteCoversDirectory();
    final entities = await directory.list().toList();
    final metadataFiles = entities.whereType<File>().where(
      (file) => file.path.endsWith('.json'),
    );

    final assets = <CoverAsset>[];
    for (final file in metadataFiles) {
      final decoded =
          jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      assets.add(CoverAsset.fromJson(decoded));
    }

    return assets;
  }

  @override
  Future<LibraryDocument?> loadRemoteDocument() async {
    final file = await _remoteFile();
    if (!await file.exists()) {
      return null;
    }

    final raw = await file.readAsString();
    if (raw.trim().isEmpty) {
      return null;
    }

    return LibraryDocument.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> saveRemoteDocument(LibraryDocument document) async {
    final file = await _remoteFile();
    final encoder = const JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(document.toJson()));
  }

  @override
  Future<AppSettings?> loadRemoteSettings() async {
    final file = await _remoteSettingsFile();
    if (!await file.exists()) {
      return null;
    }

    final raw = await file.readAsString();
    if (raw.trim().isEmpty) {
      return null;
    }

    return AppSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> saveRemoteSettings(AppSettings settings) async {
    final file = await _remoteSettingsFile();
    final encoder = const JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(settings.toJson()));
  }

  @override
  Future<CoverAsset?> loadRemoteCover(String assetId) async {
    final metadataFile = await _remoteCoverMetadataFile(assetId);
    if (!await metadataFile.exists()) {
      return null;
    }

    return CoverAsset.fromJson(
      jsonDecode(await metadataFile.readAsString()) as Map<String, dynamic>,
    );
  }

  @override
  Future<Uint8List?> loadRemoteCoverBytes(String assetId) async {
    final asset = await loadRemoteCover(assetId);
    if (asset == null) {
      return null;
    }

    final binaryFile = await _remoteCoverBinaryFile(
      asset.id,
      asset.fileExtension,
    );
    if (!await binaryFile.exists()) {
      return null;
    }

    return binaryFile.readAsBytes();
  }

  @override
  Future<void> saveRemoteCover(CoverAsset asset, Uint8List bytes) async {
    final metadataFile = await _remoteCoverMetadataFile(asset.id);
    final binaryFile = await _remoteCoverBinaryFile(
      asset.id,
      asset.fileExtension,
    );

    await metadataFile.writeAsString(jsonEncode(asset.toJson()), flush: true);
    await binaryFile.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<void> deleteRemoteCover(String assetId) async {
    final asset = await loadRemoteCover(assetId);
    final metadataFile = await _remoteCoverMetadataFile(assetId);
    if (await metadataFile.exists()) {
      await metadataFile.delete();
    }

    if (asset == null) {
      return;
    }

    final binaryFile = await _remoteCoverBinaryFile(
      asset.id,
      asset.fileExtension,
    );
    if (await binaryFile.exists()) {
      await binaryFile.delete();
    }
  }

  @override
  Future<String> getRemoteLabel() async {
    final file = await _remoteFile();
    return file.path;
  }

  Future<File> _remoteFile() async {
    final libraryRoot = await _libraryRoot();
    return File('${libraryRoot.path}${Platform.pathSeparator}$_remoteFileName');
  }

  Future<File> _remoteSettingsFile() async {
    final libraryRoot = await _libraryRoot();
    return File(
      '${libraryRoot.path}${Platform.pathSeparator}$_remoteSettingsFileName',
    );
  }

  Future<Directory> _libraryRoot() async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final libraryRoot = Directory(
      '${documentsDirectory.path}${Platform.pathSeparator}$_libraryFolderName',
    );

    if (!await libraryRoot.exists()) {
      await libraryRoot.create(recursive: true);
    }

    return libraryRoot;
  }

  Future<Directory> _remoteCoversDirectory() async {
    final libraryRoot = await _libraryRoot();
    final remoteCovers = Directory(
      '${libraryRoot.path}${Platform.pathSeparator}$_remoteCoversFolderName',
    );
    if (!await remoteCovers.exists()) {
      await remoteCovers.create(recursive: true);
    }

    return remoteCovers;
  }

  Future<File> _remoteCoverMetadataFile(String assetId) async {
    final directory = await _remoteCoversDirectory();
    return File('${directory.path}${Platform.pathSeparator}$assetId.json');
  }

  Future<File> _remoteCoverBinaryFile(String assetId, String extension) async {
    final directory = await _remoteCoversDirectory();
    return File(
      '${directory.path}${Platform.pathSeparator}$assetId.${extension.replaceFirst('.', '').toLowerCase()}',
    );
  }
}
