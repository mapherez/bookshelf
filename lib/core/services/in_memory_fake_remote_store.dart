import '../models/models.dart';
import 'fake_remote_store.dart';

class InMemoryFakeRemoteStore implements FakeRemoteStore {
  InMemoryFakeRemoteStore({
    LibraryDocument? initialDocument,
  }) : _document = initialDocument;

  LibraryDocument? _document;

  @override
  Future<LibraryDocument?> loadRemoteDocument() async {
    return _document;
  }

  @override
  Future<void> saveRemoteDocument(LibraryDocument document) async {
    _document = document;
  }

  @override
  Future<String> getRemoteLabel() async {
    return 'Remote simulator (memory)';
  }
}
