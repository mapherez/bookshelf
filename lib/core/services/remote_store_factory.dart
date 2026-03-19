import '../models/connection_session.dart';
import 'fake_remote_store.dart';
import 'fake_remote_store_factory.dart';
import 'google_drive_auth_client_factory.dart';
import 'google_drive_config.dart';
import 'google_drive_remote_store.dart';
import 'library_repository.dart';
import 'unavailable_remote_store.dart';

FakeRemoteStore createRemoteStore({
  required ConnectionSession session,
  required LibraryRepository repository,
}) {
  if (session.isGuest) {
    return const UnavailableRemoteStore(
      label: 'Google Drive (connect required)',
    );
  }

  final authClient = createGoogleDriveAuthClient();
  if (!GoogleDriveConfig.isConfigured || !authClient.isConfigured) {
    return const UnavailableRemoteStore(
      label: 'Google Drive (missing GOOGLE_DRIVE_CLIENT_ID)',
    );
  }

  if (session.provider == ConnectionProvider.google) {
    return GoogleDriveRemoteStore(
      authClient: authClient,
      connectionLabel: session.summaryLabel,
    );
  }

  return createFakeRemoteStore(repository);
}
