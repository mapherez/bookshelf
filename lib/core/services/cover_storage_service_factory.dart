import 'package:flutter/foundation.dart';

import 'cover_storage_service.dart';
import 'file_cover_storage_service.dart';
import 'web_cover_storage_service.dart';

CoverStorageService createCoverStorageService() {
  if (kIsWeb) {
    return WebCoverStorageService();
  }

  return FileCoverStorageService();
}
