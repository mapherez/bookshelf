import '../models/models.dart';

abstract class FakeRemoteStore {
  Future<LibraryDocument?> loadRemoteDocument();

  Future<void> saveRemoteDocument(LibraryDocument document);

  Future<String> getRemoteLabel();
}
