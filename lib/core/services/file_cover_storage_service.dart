import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../models/cover_asset.dart';
import 'cover_storage_service.dart';

class FileCoverStorageService implements CoverStorageService {
  static const _libraryFolderName = 'MyLibrary';
  static const _coversFolderName = 'covers';

  @override
  Future<List<CoverAsset>> listCovers() async {
    final directory = await _coversDirectory();
    final entities = await directory.list().toList();
    final metadataFiles = entities
        .whereType<File>()
        .where((file) => file.path.endsWith('.json'));

    final assets = <CoverAsset>[];
    for (final file in metadataFiles) {
      final decoded = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      assets.add(CoverAsset.fromJson(decoded));
    }

    return assets;
  }

  @override
  Future<void> deleteCover(String assetId) async {
    final metadataFile = await _metadataFile(assetId);
    if (!await metadataFile.exists()) {
      return;
    }

    final asset = CoverAsset.fromJson(
      jsonDecode(await metadataFile.readAsString()) as Map<String, dynamic>,
    );
    final binaryFile = await _binaryFile(asset.id, asset.fileExtension);

    if (await binaryFile.exists()) {
      await binaryFile.delete();
    }

    await metadataFile.delete();
  }

  @override
  Future<CoverAsset?> getCover(String assetId) async {
    final metadataFile = await _metadataFile(assetId);
    if (!await metadataFile.exists()) {
      return null;
    }

    return CoverAsset.fromJson(
      jsonDecode(await metadataFile.readAsString()) as Map<String, dynamic>,
    );
  }

  @override
  Future<Uint8List?> readCoverBytes(String assetId) async {
    final asset = await getCover(assetId);
    if (asset == null) {
      return null;
    }

    final binaryFile = await _binaryFile(asset.id, asset.fileExtension);
    if (!await binaryFile.exists()) {
      return null;
    }

    return binaryFile.readAsBytes();
  }

  @override
  Future<CoverAsset> saveCover({
    required Uint8List bytes,
    required String mimeType,
    required String fileExtension,
    String? assetId,
  }) async {
    final normalizedExtension = _normalizeExtension(fileExtension);
    final id = assetId ?? _generateAssetId();
    final now = DateTime.now().toUtc();
    final existing = await getCover(id);
    final asset = CoverAsset(
      id: id,
      mimeType: mimeType,
      fileExtension: normalizedExtension,
      byteLength: bytes.length,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    final binaryFile = await _binaryFile(id, normalizedExtension);
    await binaryFile.writeAsBytes(bytes, flush: true);

    final metadataFile = await _metadataFile(id);
    await metadataFile.writeAsString(jsonEncode(asset.toJson()), flush: true);

    if (existing != null &&
        existing.fileExtension != normalizedExtension) {
      final previousBinary = await _binaryFile(id, existing.fileExtension);
      if (await previousBinary.exists()) {
        await previousBinary.delete();
      }
    }

    return asset;
  }

  Future<Directory> _coversDirectory() async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final libraryRoot = Directory(
      '${documentsDirectory.path}${Platform.pathSeparator}$_libraryFolderName',
    );
    if (!await libraryRoot.exists()) {
      await libraryRoot.create(recursive: true);
    }

    final coversDirectory = Directory(
      '${libraryRoot.path}${Platform.pathSeparator}$_coversFolderName',
    );
    if (!await coversDirectory.exists()) {
      await coversDirectory.create(recursive: true);
    }

    return coversDirectory;
  }

  Future<File> _metadataFile(String assetId) async {
    final directory = await _coversDirectory();
    return File('${directory.path}${Platform.pathSeparator}$assetId.json');
  }

  Future<File> _binaryFile(String assetId, String extension) async {
    final directory = await _coversDirectory();
    return File(
      '${directory.path}${Platform.pathSeparator}$assetId.${_normalizeExtension(extension)}',
    );
  }

  String _generateAssetId() {
    return 'cover_${DateTime.now().microsecondsSinceEpoch}';
  }

  String _normalizeExtension(String extension) {
    return extension.replaceFirst('.', '').toLowerCase();
  }
}
