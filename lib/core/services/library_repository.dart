import '../models/models.dart';

abstract class LibraryRepository {
  Future<LibraryData> loadLibrary();

  Future<void> saveLibrary(LibraryData libraryData);
}
