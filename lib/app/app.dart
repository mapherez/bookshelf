import 'package:flutter/material.dart';

import '../core/models/models.dart';
import '../core/services/app_settings_repository.dart';
import '../core/services/connection_flow_types.dart';
import '../core/services/connection_session_service.dart';
import '../core/services/connection_session_service_factory.dart';
import '../core/services/cover_storage_service.dart';
import '../core/services/cover_storage_service_factory.dart';
import '../core/services/fake_remote_store.dart';
import '../core/services/fake_remote_store_factory.dart';
import '../core/services/library_repository.dart';
import '../core/services/library_repository_factory.dart';
import '../core/services/remote_store_factory.dart';
import '../core/services/settings_repository_factory.dart';
import '../core/services/sync_engine.dart';
import '../core/services/web_storage_namespace.dart';
import '../features/home/presentation/home_screen.dart';

class PersonalLibraryApp extends StatefulWidget {
  const PersonalLibraryApp({
    super.key,
    this.repository,
    this.settingsRepository,
    this.coverStorageService,
    this.syncEngine,
    this.connectionSessionService,
  });

  final LibraryRepository? repository;
  final AppSettingsRepository? settingsRepository;
  final CoverStorageService? coverStorageService;
  final SyncEngine? syncEngine;
  final ConnectionSessionService? connectionSessionService;

  @override
  State<PersonalLibraryApp> createState() => _PersonalLibraryAppState();
}

class _PersonalLibraryAppState extends State<PersonalLibraryApp> {
  late final ConnectionSessionService _connectionSessionService =
      widget.connectionSessionService ?? createConnectionSessionService();

  ConnectionSession _session = const ConnectionSession.guest();
  bool _sessionLoaded = false;

  bool get _managesDependencies =>
      widget.repository == null &&
      widget.settingsRepository == null &&
      widget.coverStorageService == null &&
      widget.syncEngine == null;

  @override
  void initState() {
    super.initState();
    _initializeSession();
  }

  Future<void> _initializeSession() async {
    final session = await _connectionSessionService.loadSession();
    if (!mounted) {
      return;
    }

    setState(() {
      _session = session;
      _sessionLoaded = true;
    });
  }

  Future<ConnectionFlowResult> _connectGoogle({
    required String email,
    String? displayName,
    required ConnectionImportPrompter promptForImportChoice,
  }) async {
    final guestServices = _buildServicesForSession(_session);
    final guestDocument = await guestServices.repository.loadDocument();
    final guestSettings = await guestServices.settingsRepository.loadSettings();
    final guestDataExists = _hasGuestData(
      document: guestDocument,
      settings: guestSettings,
    );

    final session = await _connectionSessionService.connectGoogle(
      email: email,
      displayName: displayName,
    );
    final connectedServices = _buildServicesForSession(session);
    final remoteStore = connectedServices.remoteStore;

    var disposition = ConnectionFlowDisposition.connected;
    var remoteBackupExists = false;

    if (remoteStore.isAvailable) {
      final remoteDocument = await remoteStore.loadRemoteDocument();
      final remoteSettings = await remoteStore.loadRemoteSettings();
      remoteBackupExists = remoteDocument != null || remoteSettings != null;

      if (remoteBackupExists || guestDataExists) {
        final choice = await promptForImportChoice(
          ConnectionImportPrompt(
            remoteBackupExists: remoteBackupExists,
            guestDataExists: guestDataExists,
            remoteLabel: await remoteStore.getRemoteLabel(),
          ),
        );

        if (choice == ConnectionImportChoice.uploadLocalData) {
          await connectedServices.repository.saveDocument(guestDocument);
          await connectedServices.settingsRepository.saveSettings(
            guestSettings,
          );
          await connectedServices.syncEngine.sync(
            resolution: ConflictResolution.keepLocal,
          );
          disposition = ConnectionFlowDisposition.uploadedLocalData;
        } else if (choice == ConnectionImportChoice.loadCloudBackup) {
          await connectedServices.syncEngine.sync(
            resolution: ConflictResolution.keepRemote,
          );
          disposition = ConnectionFlowDisposition.loadedCloudBackup;
        }
      }
    }

    if (!mounted) {
      return ConnectionFlowResult(
        disposition: disposition,
        remoteBackupExists: remoteBackupExists,
      );
    }

    setState(() {
      _session = session;
    });

    return ConnectionFlowResult(
      disposition: disposition,
      remoteBackupExists: remoteBackupExists,
    );
  }

  Future<void> _disconnectGoogle() async {
    final session = await _connectionSessionService.disconnect();
    if (!mounted) {
      return;
    }

    setState(() {
      _session = session;
    });
  }

  bool _hasGuestData({
    required LibraryDocument document,
    required AppSettings settings,
  }) {
    return document.libraryData.bookcases.isNotEmpty ||
        settings.displayMode != LibraryDisplayMode.cover;
  }

  @override
  Widget build(BuildContext context) {
    if (!_sessionLoaded) {
      return MaterialApp(
        title: 'Bookshelf',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6B4F3A)),
          scaffoldBackgroundColor: const Color(0xFFF6F1EA),
        ),
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    final services = _buildServicesForSession(_session);

    return MaterialApp(
      title: 'Bookshelf',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6B4F3A)),
        scaffoldBackgroundColor: const Color(0xFFF6F1EA),
      ),
      home: HomeScreen(
        key: ValueKey(
          'home:${_session.storageKey}:${_managesDependencies ? 'managed' : 'static'}',
        ),
        repository: services.repository,
        settingsRepository: services.settingsRepository,
        coverStorageService: services.coverStorageService,
        syncEngine: services.syncEngine,
        connectionSession: _session,
        canManageConnection: _managesDependencies,
        onConnectGoogle: _managesDependencies ? _connectGoogle : null,
        onDisconnectGoogle: _managesDependencies ? _disconnectGoogle : null,
      ),
    );
  }

  _AppServices _buildServicesForSession(ConnectionSession session) {
    if (!_managesDependencies) {
      final repository = widget.repository ?? createLibraryRepository();
      final settingsRepository =
          widget.settingsRepository ?? createAppSettingsRepository();
      final coverStorageService =
          widget.coverStorageService ?? createCoverStorageService();
      final remoteStore = createFakeRemoteStore(repository);
      final syncEngine =
          widget.syncEngine ??
          SyncEngine(
            localRepository: repository,
            localSettingsRepository: settingsRepository,
            localCoverStorage: coverStorageService,
            remoteStore: remoteStore,
          );

      return _AppServices(
        repository: repository,
        settingsRepository: settingsRepository,
        coverStorageService: coverStorageService,
        remoteStore: remoteStore,
        syncEngine: syncEngine,
      );
    }

    final namespace = session.isGuest
        ? WebStorageNamespace.guest
        : WebStorageNamespace.googleAccount(session.accountId!);
    final repository = createLibraryRepository(webNamespace: namespace);
    final settingsRepository = createAppSettingsRepository(
      webNamespace: namespace,
    );
    final coverStorageService = createCoverStorageService(
      webNamespace: namespace,
    );
    final remoteStore = createRemoteStore(
      session: session,
      repository: repository,
    );
    final syncEngine = SyncEngine(
      localRepository: repository,
      localSettingsRepository: settingsRepository,
      localCoverStorage: coverStorageService,
      remoteStore: remoteStore,
    );
    return _AppServices(
      repository: repository,
      settingsRepository: settingsRepository,
      coverStorageService: coverStorageService,
      remoteStore: remoteStore,
      syncEngine: syncEngine,
    );
  }
}

class _AppServices {
  const _AppServices({
    required this.repository,
    required this.settingsRepository,
    required this.coverStorageService,
    required this.remoteStore,
    required this.syncEngine,
  });

  final LibraryRepository repository;
  final AppSettingsRepository settingsRepository;
  final CoverStorageService coverStorageService;
  final FakeRemoteStore remoteStore;
  final SyncEngine syncEngine;
}
