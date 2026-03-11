import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/models.dart';
import 'library_repository.dart';
import 'library_seed_data.dart';

class FileLibraryRepository implements LibraryRepository {
  FileLibraryRepository();

  static const _libraryFolderName = 'MyLibrary';
  static const _booksFileName = 'books.json';
  static const _coversFolderName = 'covers';

  @override
  Future<LibraryData> loadLibrary() async {
    final booksFile = await _ensureBooksFile();
    final contents = await booksFile.readAsString();

    if (contents.trim().isEmpty) {
      await saveLibrary(sampleLibraryData);
      return sampleLibraryData;
    }

    final decoded = jsonDecode(contents) as Map<String, dynamic>;
    return LibraryData.fromJson(decoded);
  }

  @override
  Future<void> saveLibrary(LibraryData libraryData) async {
    final booksFile = await _ensureBooksFile();
    final encoder = const JsonEncoder.withIndent('  ');
    await booksFile.writeAsString(encoder.convert(libraryData.toJson()));
  }

  Future<String> getLibraryRootPath() async {
    final rootDirectory = await _ensureLibraryRoot();
    return rootDirectory.path;
  }

  Future<Directory> _ensureLibraryRoot() async {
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

    return libraryRoot;
  }

  Future<File> _ensureBooksFile() async {
    final libraryRoot = await _ensureLibraryRoot();
    final booksFile = File(
      '${libraryRoot.path}${Platform.pathSeparator}$_booksFileName',
    );

    if (!await booksFile.exists()) {
      await booksFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(sampleLibraryData.toJson()),
      );
    }

    return booksFile;
  }
}
