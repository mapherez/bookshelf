import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/models.dart';
import 'fake_remote_store.dart';

class FileFakeRemoteStore implements FakeRemoteStore {
  static const _libraryFolderName = 'MyLibrary';
  static const _remoteFileName = 'remote_books.json';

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
  Future<String> getRemoteLabel() async {
    final file = await _remoteFile();
    return file.path;
  }

  Future<File> _remoteFile() async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final libraryRoot = Directory(
      '${documentsDirectory.path}${Platform.pathSeparator}$_libraryFolderName',
    );

    if (!await libraryRoot.exists()) {
      await libraryRoot.create(recursive: true);
    }

    return File(
      '${libraryRoot.path}${Platform.pathSeparator}$_remoteFileName',
    );
  }
}
