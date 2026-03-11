import 'library_data.dart';
import 'sync_metadata.dart';

class LibraryDocument {
  const LibraryDocument({
    required this.schemaVersion,
    required this.libraryData,
    required this.syncMetadata,
  });

  final int schemaVersion;
  final LibraryData libraryData;
  final SyncMetadata syncMetadata;

  factory LibraryDocument.initial({
    required LibraryData libraryData,
    required String deviceId,
  }) {
    return LibraryDocument(
      schemaVersion: 1,
      libraryData: libraryData,
      syncMetadata: SyncMetadata.initial(deviceId: deviceId),
    );
  }

  factory LibraryDocument.fromJson(Map<String, dynamic> json) {
    final hasEnvelope = json.containsKey('libraryData') ||
        json.containsKey('syncMetadata') ||
        json.containsKey('schemaVersion');

    if (!hasEnvelope) {
      return LibraryDocument.initial(
        libraryData: LibraryData.fromJson(json),
        deviceId: 'migrated-device',
      );
    }

    return LibraryDocument(
      schemaVersion: json['schemaVersion'] as int? ?? 1,
      libraryData: LibraryData.fromJson(
        (json['libraryData'] as Map<String, dynamic>?) ??
            <String, dynamic>{'bookcases': <dynamic>[]},
      ),
      syncMetadata: SyncMetadata.fromJson(
        (json['syncMetadata'] as Map<String, dynamic>?) ??
            <String, dynamic>{'deviceId': 'unknown-device'},
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'schemaVersion': schemaVersion,
      'libraryData': libraryData.toJson(),
      'syncMetadata': syncMetadata.toJson(),
    };
  }

  LibraryDocument copyWith({
    int? schemaVersion,
    LibraryData? libraryData,
    SyncMetadata? syncMetadata,
  }) {
    return LibraryDocument(
      schemaVersion: schemaVersion ?? this.schemaVersion,
      libraryData: libraryData ?? this.libraryData,
      syncMetadata: syncMetadata ?? this.syncMetadata,
    );
  }
}
