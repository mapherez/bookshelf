import '../models/models.dart';

abstract class LibraryRepository {
  Future<LibraryDocument> loadDocument();

  Future<void> saveDocument(LibraryDocument document);

  Future<LibraryData> loadLibrary() async {
    return (await loadDocument()).libraryData;
  }

  Future<void> saveLibrary(LibraryData libraryData) async {
    final currentDocument = await loadDocument();
    final updatedDocument = currentDocument.copyWith(
      libraryData: libraryData,
      syncMetadata: currentDocument.syncMetadata.registerLocalChange(),
    );
    await saveDocument(updatedDocument);
  }
}
