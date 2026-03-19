import 'package:flutter/foundation.dart';

import 'app_settings_repository.dart';
import 'file_app_settings_repository.dart';
import 'web_app_settings_repository.dart';

AppSettingsRepository createAppSettingsRepository() {
  if (kIsWeb) {
    return WebAppSettingsRepository();
  }

  return FileAppSettingsRepository();
}
