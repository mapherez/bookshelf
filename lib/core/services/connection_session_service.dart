import '../models/connection_session.dart';

abstract class ConnectionSessionService {
  Future<ConnectionSession> loadSession();

  Future<ConnectionSession> connectGoogle({
    required String email,
    String? displayName,
  });

  Future<ConnectionSession> disconnect();
}
