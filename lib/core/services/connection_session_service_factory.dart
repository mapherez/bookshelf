import 'package:flutter/foundation.dart';

import 'connection_session_service.dart';
import 'in_memory_connection_session_service.dart';
import 'web_connection_session_service.dart';

ConnectionSessionService createConnectionSessionService() {
  if (kIsWeb) {
    return WebConnectionSessionService();
  }

  return InMemoryConnectionSessionService();
}
