import '../models/connection_session.dart';
import 'connection_session_service.dart';

class InMemoryConnectionSessionService extends ConnectionSessionService {
  InMemoryConnectionSessionService({ConnectionSession? initialSession})
    : _session = initialSession ?? const ConnectionSession.guest();

  ConnectionSession _session;

  @override
  Future<ConnectionSession> loadSession() async {
    return _session;
  }

  @override
  Future<ConnectionSession> connectGoogle() async {
    // For non-web environments/tests we don't have real OAuth.
    // We still expose a "connected" session so the rest of the app works.
    _session = ConnectionSession.google(
      accountId: 'in-memory@example.com',
      email: 'in-memory@example.com',
      displayName: 'In Memory',
    );
    return _session;
  }

  @override
  Future<ConnectionSession> disconnect() async {
    _session = const ConnectionSession.guest();
    return _session;
  }
}
