import 'fake_remote_store.dart';
import 'fake_remote_store_file.dart';
import 'fake_remote_store_web.dart';
import 'in_memory_fake_remote_store.dart';
import 'library_repository.dart';

FakeRemoteStore createFakeRemoteStore(LibraryRepository repository) {
  if (repository.runtimeType.toString() == 'WebLibraryRepository') {
    return WebFakeRemoteStore();
  }

  if (repository.runtimeType.toString() == 'InMemoryLibraryRepository') {
    return InMemoryFakeRemoteStore();
  }

  return FileFakeRemoteStore();
}
