import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import 'library_repository.dart';
import 'library_seed_data.dart';

class WebLibraryRepository implements LibraryRepository {
  WebLibraryRepository();

  static const _storageKey = 'bookshelf.library_data';

  @override
  Future<LibraryData> loadLibrary() async {
    final preferences = await SharedPreferences.getInstance();
    final rawJson = preferences.getString(_storageKey);

    if (rawJson == null || rawJson.trim().isEmpty) {
      await saveLibrary(sampleLibraryData);
      return sampleLibraryData;
    }

    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    return LibraryData.fromJson(decoded);
  }

  @override
  Future<void> saveLibrary(LibraryData libraryData) async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = const JsonEncoder.withIndent('  ').convert(
      libraryData.toJson(),
    );
    await preferences.setString(_storageKey, encoded);
  }

  Future<String> getLibraryRootPath() async {
    return 'Browser local storage';
  }
}
