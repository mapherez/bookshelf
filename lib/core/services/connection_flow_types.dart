import '../models/connection_flow.dart';

typedef ConnectionImportPrompter =
    Future<ConnectionImportChoice?> Function(ConnectionImportPrompt prompt);
