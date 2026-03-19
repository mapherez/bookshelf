import 'package:flutter/foundation.dart';

import 'cover_storage_service.dart';
import 'file_cover_storage_service.dart';
import 'web_cover_storage_service.dart';
import 'web_storage_namespace.dart';

CoverStorageService createCoverStorageService({
  WebStorageNamespace webNamespace = WebStorageNamespace.guest,
}) {
  if (kIsWeb) {
    return WebCoverStorageService(namespace: webNamespace);
  }

  return FileCoverStorageService();
}
