import 'dart:convert';

import '../models/app_settings.dart';
import 'app_settings_repository.dart';
import 'web_database_factory.dart';

class WebAppSettingsRepository extends AppSettingsRepository {
  WebAppSettingsRepository();

  static const _settingsKey = 'app_settings';

  @override
  Future<AppSettings> loadSettings() async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction('settings', 'readonly');
    final store = transaction.objectStore('settings');
    final rawJson = await store.getObject(_settingsKey) as String?;
    await transaction.completed;
    database.close();

    if (rawJson == null || rawJson.trim().isEmpty) {
      final initialSettings = AppSettings.initial();
      await saveSettings(initialSettings);
      return initialSettings;
    }

    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    return AppSettings.fromJson(decoded);
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    final database = await openLibraryDatabase();
    final transaction = database.transaction('settings', 'readwrite');
    final store = transaction.objectStore('settings');
    final encoded = const JsonEncoder.withIndent('  ').convert(settings.toJson());
    await store.put(encoded, _settingsKey);
    await transaction.completed;
    database.close();
  }
}
