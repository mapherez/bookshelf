import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/models.dart';
import 'app_storage_paths.dart';
import 'library_repository.dart';
import 'library_seed_data.dart';

class FileLibraryRepository extends LibraryRepository {
  FileLibraryRepository();

  @override
  Future<LibraryDocument> loadDocument() async {
    final booksFile = await _ensureBooksFile();
    final contents = await booksFile.readAsString();

    if (contents.trim().isEmpty) {
      final initialDocument = _createInitialDocument();
      await saveDocument(initialDocument);
      return initialDocument;
    }

    final decoded = jsonDecode(contents) as Map<String, dynamic>;
    return LibraryDocument.fromJson(decoded);
  }

  @override
  Future<void> saveDocument(LibraryDocument document) async {
    final booksFile = await _ensureBooksFile();
    final encoder = const JsonEncoder.withIndent('  ');
    await booksFile.writeAsString(encoder.convert(document.toJson()));
  }

  Future<String> getLibraryRootPath() async {
    final rootDirectory = await _ensureLibraryRoot();
    return rootDirectory.path;
  }

  Future<Directory> _ensureLibraryRoot() async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final libraryRoot = Directory(
      '${documentsDirectory.path}${Platform.pathSeparator}${AppStoragePaths.libraryFolderName}',
    );

    if (!await libraryRoot.exists()) {
      await libraryRoot.create(recursive: true);
    }

    final coversDirectory = Directory(
      '${libraryRoot.path}${Platform.pathSeparator}${AppStoragePaths.coversFolderName}',
    );

    if (!await coversDirectory.exists()) {
      await coversDirectory.create(recursive: true);
    }

    return libraryRoot;
  }

  Future<File> _ensureBooksFile() async {
    final libraryRoot = await _ensureLibraryRoot();
    final booksFile = File(
      '${libraryRoot.path}${Platform.pathSeparator}${AppStoragePaths.booksFileName}',
    );

    if (!await booksFile.exists()) {
      await booksFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(
          _createInitialDocument().toJson(),
        ),
      );
    }

    return booksFile;
  }

  LibraryDocument _createInitialDocument() {
    return LibraryDocument.initial(
      libraryData: sampleLibraryData,
      deviceId: 'file-device-${DateTime.now().microsecondsSinceEpoch}',
    );
  }
}
