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
  Future<ConnectionSession> connectGoogle({
    required String email,
    String? displayName,
  }) async {
    _session = ConnectionSession.google(
      accountId: email,
      email: email,
      displayName: displayName,
    );
    return _session;
  }

  @override
  Future<ConnectionSession> disconnect() async {
    _session = const ConnectionSession.guest();
    return _session;
  }
}
