import '../models/models.dart';
import 'library_repository.dart';
import 'library_seed_data.dart';

class InMemoryLibraryRepository extends LibraryRepository {
  InMemoryLibraryRepository({
    LibraryDocument? initialDocument,
    LibraryData? initialData,
  }) : _document = initialDocument ??
            LibraryDocument.initial(
              libraryData: initialData ?? sampleLibraryData,
              deviceId: 'in-memory-device',
            );

  LibraryDocument _document;

  @override
  Future<LibraryDocument> loadDocument() async {
    return _document;
  }

  @override
  Future<void> saveDocument(LibraryDocument document) async {
    _document = document;
  }
}
