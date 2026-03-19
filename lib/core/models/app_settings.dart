import 'library_display_mode.dart';

class AppSettings {
  const AppSettings({
    required this.schemaVersion,
    required this.displayMode,
  });

  final int schemaVersion;
  final LibraryDisplayMode displayMode;

  factory AppSettings.initial() {
    return const AppSettings(
      schemaVersion: 1,
      displayMode: LibraryDisplayMode.cover,
    );
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final displayModeName = json['displayMode'] as String?;

    return AppSettings(
      schemaVersion: json['schemaVersion'] as int? ?? 1,
      displayMode: LibraryDisplayMode.values.firstWhere(
        (value) => value.name == displayModeName,
        orElse: () => LibraryDisplayMode.cover,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'schemaVersion': schemaVersion,
      'displayMode': displayMode.name,
    };
  }

  AppSettings copyWith({
    int? schemaVersion,
    LibraryDisplayMode? displayMode,
  }) {
    return AppSettings(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      displayMode: displayMode ?? this.displayMode,
    );
  }
}
