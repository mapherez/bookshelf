enum ConnectionImportChoice { uploadLocalData, loadCloudBackup }

enum ConnectionFlowDisposition {
  connected,
  uploadedLocalData,
  loadedCloudBackup,
}

class ConnectionImportPrompt {
  const ConnectionImportPrompt({
    required this.remoteBackupExists,
    required this.guestDataExists,
    required this.remoteLabel,
  });

  final bool remoteBackupExists;
  final bool guestDataExists;
  final String remoteLabel;
}

class ConnectionFlowResult {
  const ConnectionFlowResult({
    required this.disposition,
    required this.remoteBackupExists,
  });

  final ConnectionFlowDisposition disposition;
  final bool remoteBackupExists;
}
