import 'package:flutter/foundation.dart';

import 'file_library_repository.dart';
import 'library_repository.dart';
import 'web_library_repository.dart';

LibraryRepository createLibraryRepository() {
  if (kIsWeb) {
    return WebLibraryRepository();
  }

  return FileLibraryRepository();
}
