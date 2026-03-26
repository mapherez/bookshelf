import '../models/connection_session.dart';

abstract class ConnectionSessionService {
  Future<ConnectionSession> loadSession();

  /// Connects using the real Google OAuth flow.
  /// Throws when OAuth is not configured/available.
  Future<ConnectionSession> connectGoogle();

  Future<ConnectionSession> disconnect();
}
