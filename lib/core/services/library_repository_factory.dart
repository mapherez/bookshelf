import 'package:flutter/foundation.dart';

import 'file_library_repository.dart';
import 'library_repository.dart';
import 'web_library_repository.dart';
import 'web_storage_namespace.dart';

LibraryRepository createLibraryRepository({
  WebStorageNamespace webNamespace = WebStorageNamespace.guest,
}) {
  if (kIsWeb) {
    return WebLibraryRepository(namespace: webNamespace);
  }

  return FileLibraryRepository();
}
