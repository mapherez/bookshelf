import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/app_settings.dart';
import 'app_settings_repository.dart';
import 'app_storage_paths.dart';

class FileAppSettingsRepository extends AppSettingsRepository {
  FileAppSettingsRepository();

  @override
  Future<AppSettings> loadSettings() async {
    final settingsFile = await _ensureSettingsFile();
    final contents = await settingsFile.readAsString();

    if (contents.trim().isEmpty) {
      final initialSettings = AppSettings.initial();
      await saveSettings(initialSettings);
      return initialSettings;
    }

    final decoded = jsonDecode(contents) as Map<String, dynamic>;
    return AppSettings.fromJson(decoded);
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    final settingsFile = await _ensureSettingsFile();
    final encoder = const JsonEncoder.withIndent('  ');
    await settingsFile.writeAsString(encoder.convert(settings.toJson()));
  }

  Future<Directory> _ensureLibraryRoot() async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final libraryRoot = Directory(
      '${documentsDirectory.path}${Platform.pathSeparator}${AppStoragePaths.libraryFolderName}',
    );

    if (!await libraryRoot.exists()) {
      await libraryRoot.create(recursive: true);
    }

    final coversDirectory = Directory(
      '${libraryRoot.path}${Platform.pathSeparator}${AppStoragePaths.coversFolderName}',
    );

    if (!await coversDirectory.exists()) {
      await coversDirectory.create(recursive: true);
    }

    return libraryRoot;
  }

  Future<File> _ensureSettingsFile() async {
    final libraryRoot = await _ensureLibraryRoot();
    final settingsFile = File(
      '${libraryRoot.path}${Platform.pathSeparator}${AppStoragePaths.settingsFileName}',
    );

    if (!await settingsFile.exists()) {
      await settingsFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(
          AppSettings.initial().toJson(),
        ),
      );
    }

    return settingsFile;
  }
}
