class GoogleDriveUserProfile {
  const GoogleDriveUserProfile({
    required this.email,
    required this.displayName,
  });

  final String email;
  final String displayName;
}

abstract class GoogleDriveAuthClient {
  bool get isConfigured;

  Future<String> requestAccessToken({bool interactive = false});

  Future<GoogleDriveUserProfile> fetchCurrentUserProfile();

  Future<void> disconnect();
}
