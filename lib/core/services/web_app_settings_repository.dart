import 'dart:convert';

import '../models/app_settings.dart';
import 'app_settings_repository.dart';
import 'web_database_factory.dart';
import 'web_database_opener.dart';
import 'web_storage_namespace.dart';

class WebAppSettingsRepository extends AppSettingsRepository {
  WebAppSettingsRepository({
    WebStorageNamespace namespace = WebStorageNamespace.guest,
    WebDatabaseOpener databaseOpener = openLibraryDatabase,
  }) : _namespace = namespace,
       _databaseOpener = databaseOpener;

  static const _settingsKey = 'app_settings';

  final WebStorageNamespace _namespace;
  final WebDatabaseOpener _databaseOpener;

  @override
  Future<AppSettings> loadSettings() async {
    final database = await _databaseOpener();
    final transaction = database.transaction('settings', 'readonly');
    final store = transaction.objectStore('settings');
    final scopedJson =
        await store.getObject(_namespace.scopedSettingsKey(_settingsKey))
            as String?;
    final legacyJson = _namespace.isGuest
        ? await store.getObject(_settingsKey) as String?
        : null;
    await transaction.completed;
    database.close();

    final rawJson = scopedJson ?? legacyJson;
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
    final database = await _databaseOpener();
    final transaction = database.transaction('settings', 'readwrite');
    final store = transaction.objectStore('settings');
    final encoded = const JsonEncoder.withIndent(
      '  ',
    ).convert(settings.toJson());
    await store.put(encoded, _namespace.scopedSettingsKey(_settingsKey));
    await transaction.completed;
    database.close();
  }
}
