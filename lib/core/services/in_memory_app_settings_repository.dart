import '../models/app_settings.dart';
import 'app_settings_repository.dart';

class InMemoryAppSettingsRepository extends AppSettingsRepository {
  InMemoryAppSettingsRepository({
    AppSettings? initialSettings,
  }) : _settings = initialSettings ?? AppSettings.initial();

  AppSettings _settings;

  @override
  Future<AppSettings> loadSettings() async {
    return _settings;
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    _settings = settings;
  }
}
