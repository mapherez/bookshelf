class GoogleDriveConfig {
  static const clientId = String.fromEnvironment('GOOGLE_DRIVE_CLIENT_ID');
  static const driveFileScope = 'https://www.googleapis.com/auth/drive.file';
  static const filesScope = driveFileScope;

  static bool get isConfigured => clientId.trim().isNotEmpty;
}
