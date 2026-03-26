import 'package:flutter_test/flutter_test.dart';
import 'package:idb_shim/idb_client_memory.dart';

import 'package:bookshelf/core/models/models.dart';
import 'package:bookshelf/core/services/google_drive_auth_client.dart';
import 'package:bookshelf/core/services/in_memory_connection_session_service.dart';
import 'package:bookshelf/core/services/web_connection_session_service.dart';
import 'package:bookshelf/core/services/web_database_opener.dart';

void main() {
  test(
    'in-memory session service switches between guest and Google session',
    () async {
      final service = InMemoryConnectionSessionService();

      expect((await service.loadSession()).isGuest, isTrue);

      final connected = await service.connectGoogle();

      expect(connected.isConnected, isTrue);
      expect(connected.accountId, 'in-memory@example.com');
      expect(connected.displayName, 'In Memory');

      final disconnected = await service.disconnect();
      expect(disconnected.isGuest, isTrue);
    },
  );

  test(
    'web session service persists Google session and disconnects cleanly',
    () async {
      final databaseOpener = createSessionTestDatabaseOpener();
      final service = WebConnectionSessionService(
        databaseOpener: databaseOpener,
        authClient: const _FakeConfiguredGoogleDriveAuthClient(),
      );

      expect((await service.loadSession()).isGuest, isTrue);

      await service.connectGoogle();

      final reloaded = WebConnectionSessionService(
        databaseOpener: databaseOpener,
        authClient: const _FakeConfiguredGoogleDriveAuthClient(),
      );
      final persistedSession = await reloaded.loadSession();
      expect(persistedSession.isConnected, isTrue);
      expect(persistedSession.email, 'reader@example.com');
      expect(persistedSession.summaryLabel, 'Reader');

      await reloaded.disconnect();
      expect((await service.loadSession()).isGuest, isTrue);
    },
  );

  test('connection session normalizes Google account values', () {
    final session = ConnectionSession.google(
      accountId: ' Reader@Example.com ',
      email: ' Reader@Example.com ',
      displayName: ' Reader ',
    );

    expect(session.accountId, 'reader@example.com');
    expect(session.email, 'reader@example.com');
    expect(session.displayName, 'Reader');
    expect(session.storageKey, 'google:reader@example.com');
  });
}

class _FakeConfiguredGoogleDriveAuthClient
    implements GoogleDriveAuthClient {
  const _FakeConfiguredGoogleDriveAuthClient();

  @override
  bool get isConfigured => true;

  @override
  Future<void> disconnect() async {}

  @override
  Future<GoogleDriveUserProfile> fetchCurrentUserProfile() async {
    return const GoogleDriveUserProfile(
      email: 'reader@example.com',
      displayName: 'Reader',
    );
  }

  @override
  Future<String> requestAccessToken({bool interactive = false}) async =>
      'token';
}

int _databaseCounter = 0;

WebDatabaseOpener createSessionTestDatabaseOpener() {
  final databaseName = 'bookshelf_session_test_${_databaseCounter++}';
  return () {
    return idbFactoryMemory.open(
      databaseName,
      version: 1,
      onUpgradeNeeded: (event) {
        final database = event.database;
        if (!database.objectStoreNames.contains('settings')) {
          database.createObjectStore('settings');
        }
      },
    );
  };
}
