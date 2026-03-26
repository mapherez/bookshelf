import 'dart:convert';

import '../models/connection_session.dart';
import 'connection_session_service.dart';
import 'google_drive_auth_client.dart';
import 'google_drive_auth_client_factory.dart';
import 'google_drive_config.dart';
import 'web_database_factory.dart';
import 'web_database_opener.dart';

class WebConnectionSessionService extends ConnectionSessionService {
  WebConnectionSessionService({
    WebDatabaseOpener databaseOpener = openLibraryDatabase,
    GoogleDriveAuthClient? authClient,
  }) : _databaseOpener = databaseOpener,
       _authClient = authClient ?? createGoogleDriveAuthClient();

  static const _sessionKey = 'app_connection_session';

  final WebDatabaseOpener _databaseOpener;
  final GoogleDriveAuthClient _authClient;

  @override
  Future<ConnectionSession> loadSession() async {
    final database = await _databaseOpener();
    final transaction = database.transaction('settings', 'readonly');
    final store = transaction.objectStore('settings');
    final rawJson = await store.getObject(_sessionKey) as String?;
    await transaction.completed;
    database.close();

    if (rawJson == null || rawJson.trim().isEmpty) {
      return const ConnectionSession.guest();
    }

    return ConnectionSession.fromJson(
      jsonDecode(rawJson) as Map<String, dynamic>,
    );
  }

  @override
  Future<ConnectionSession> connectGoogle() async {
    final session = await _createGoogleSession();

    final database = await _databaseOpener();
    final transaction = database.transaction('settings', 'readwrite');
    final store = transaction.objectStore('settings');
    await store.put(
      const JsonEncoder.withIndent('  ').convert(session.toJson()),
      _sessionKey,
    );
    await transaction.completed;
    database.close();

    return session;
  }

  @override
  Future<ConnectionSession> disconnect() async {
    await _authClient.disconnect();
    final database = await _databaseOpener();
    final transaction = database.transaction('settings', 'readwrite');
    final store = transaction.objectStore('settings');
    await store.delete(_sessionKey);
    await transaction.completed;
    database.close();

    return const ConnectionSession.guest();
  }

  Future<ConnectionSession> _createGoogleSession() async {
    if (!_authClient.isConfigured) {
      throw StateError(
        'Google OAuth is not configured. Set GOOGLE_DRIVE_CLIENT_ID and ensure the Google Identity Services script loads.',
      );
    }

    final profile = await _authClient.fetchCurrentUserProfile();
    return ConnectionSession.google(
      accountId: profile.email,
      email: profile.email,
      displayName: profile.displayName,
    );
  }
}
