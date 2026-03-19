import 'package:flutter/foundation.dart';

import 'app_settings_repository.dart';
import 'file_app_settings_repository.dart';
import 'web_app_settings_repository.dart';
import 'web_storage_namespace.dart';

AppSettingsRepository createAppSettingsRepository({
  WebStorageNamespace webNamespace = WebStorageNamespace.guest,
}) {
  if (kIsWeb) {
    return WebAppSettingsRepository(namespace: webNamespace);
  }

  return FileAppSettingsRepository();
}
