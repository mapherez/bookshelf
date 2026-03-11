enum SyncStatus {
  idle,
  pending,
  syncing,
  conflict,
  error,
}

class SyncMetadata {
  const SyncMetadata({
    required this.deviceId,
    required this.lastLocalChangeAt,
    this.lastSuccessfulSyncAt,
    this.lastKnownRemoteRevision,
    this.syncStatus = SyncStatus.idle,
    this.pendingChanges = 0,
    this.autoSyncEnabled = false,
    this.accountProvider,
    this.accountId,
    this.conflictDetectedAt,
  });

  final String deviceId;
  final DateTime lastLocalChangeAt;
  final DateTime? lastSuccessfulSyncAt;
  final String? lastKnownRemoteRevision;
  final SyncStatus syncStatus;
  final int pendingChanges;
  final bool autoSyncEnabled;
  final String? accountProvider;
  final String? accountId;
  final DateTime? conflictDetectedAt;

  factory SyncMetadata.initial({
    required String deviceId,
    DateTime? now,
  }) {
    final timestamp = now ?? DateTime.now().toUtc();
    return SyncMetadata(
      deviceId: deviceId,
      lastLocalChangeAt: timestamp,
    );
  }

  factory SyncMetadata.fromJson(Map<String, dynamic> json) {
    return SyncMetadata(
      deviceId: json['deviceId'] as String? ?? 'unknown-device',
      lastLocalChangeAt: _readDateTime(json['lastLocalChangeAt']) ??
          DateTime.now().toUtc(),
      lastSuccessfulSyncAt: _readDateTime(json['lastSuccessfulSyncAt']),
      lastKnownRemoteRevision: json['lastKnownRemoteRevision'] as String?,
      syncStatus: _readSyncStatus(json['syncStatus'] as String?),
      pendingChanges: json['pendingChanges'] as int? ?? 0,
      autoSyncEnabled: json['autoSyncEnabled'] as bool? ?? false,
      accountProvider: json['accountProvider'] as String?,
      accountId: json['accountId'] as String?,
      conflictDetectedAt: _readDateTime(json['conflictDetectedAt']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'deviceId': deviceId,
      'lastLocalChangeAt': lastLocalChangeAt.toIso8601String(),
      'lastSuccessfulSyncAt': lastSuccessfulSyncAt?.toIso8601String(),
      'lastKnownRemoteRevision': lastKnownRemoteRevision,
      'syncStatus': syncStatus.name,
      'pendingChanges': pendingChanges,
      'autoSyncEnabled': autoSyncEnabled,
      'accountProvider': accountProvider,
      'accountId': accountId,
      'conflictDetectedAt': conflictDetectedAt?.toIso8601String(),
    };
  }

  SyncMetadata copyWith({
    String? deviceId,
    DateTime? lastLocalChangeAt,
    DateTime? lastSuccessfulSyncAt,
    String? lastKnownRemoteRevision,
    SyncStatus? syncStatus,
    int? pendingChanges,
    bool? autoSyncEnabled,
    String? accountProvider,
    String? accountId,
    DateTime? conflictDetectedAt,
  }) {
    return SyncMetadata(
      deviceId: deviceId ?? this.deviceId,
      lastLocalChangeAt: lastLocalChangeAt ?? this.lastLocalChangeAt,
      lastSuccessfulSyncAt: lastSuccessfulSyncAt ?? this.lastSuccessfulSyncAt,
      lastKnownRemoteRevision:
          lastKnownRemoteRevision ?? this.lastKnownRemoteRevision,
      syncStatus: syncStatus ?? this.syncStatus,
      pendingChanges: pendingChanges ?? this.pendingChanges,
      autoSyncEnabled: autoSyncEnabled ?? this.autoSyncEnabled,
      accountProvider: accountProvider ?? this.accountProvider,
      accountId: accountId ?? this.accountId,
      conflictDetectedAt: conflictDetectedAt ?? this.conflictDetectedAt,
    );
  }

  SyncMetadata registerLocalChange({
    DateTime? at,
    int delta = 1,
  }) {
    final timestamp = at ?? DateTime.now().toUtc();
    return copyWith(
      lastLocalChangeAt: timestamp,
      syncStatus: SyncStatus.pending,
      pendingChanges: pendingChanges + delta,
    );
  }
}

DateTime? _readDateTime(Object? value) {
  final raw = value as String?;
  return raw == null ? null : DateTime.tryParse(raw)?.toUtc();
}

SyncStatus _readSyncStatus(String? value) {
  return SyncStatus.values.firstWhere(
    (status) => status.name == value,
    orElse: () => SyncStatus.idle,
  );
}
