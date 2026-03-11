import '../models/models.dart';
import 'library_repository.dart';
import 'library_seed_data.dart';

class InMemoryLibraryRepository implements LibraryRepository {
  InMemoryLibraryRepository({
    LibraryData? initialData,
  }) : _libraryData = initialData ?? sampleLibraryData;

  LibraryData _libraryData;

  @override
  Future<LibraryData> loadLibrary() async {
    return _libraryData;
  }

  @override
  Future<void> saveLibrary(LibraryData libraryData) async {
    _libraryData = libraryData;
  }
}
