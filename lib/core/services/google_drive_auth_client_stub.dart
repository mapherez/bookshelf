import 'google_drive_auth_client.dart';

GoogleDriveAuthClient createGoogleDriveAuthClient() =>
    const UnsupportedGoogleDriveAuthClient();

class UnsupportedGoogleDriveAuthClient implements GoogleDriveAuthClient {
  const UnsupportedGoogleDriveAuthClient();

  @override
  bool get isConfigured => false;

  @override
  Future<void> disconnect() async {}

  @override
  Future<GoogleDriveUserProfile> fetchCurrentUserProfile() {
    throw UnsupportedError('Google Drive auth is only available on Web.');
  }

  @override
  Future<String> requestAccessToken({bool interactive = false}) {
    throw UnsupportedError('Google Drive auth is only available on Web.');
  }
}
