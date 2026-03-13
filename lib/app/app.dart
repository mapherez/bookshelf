import 'package:flutter/material.dart';

import '../core/services/cover_storage_service.dart';
import '../core/services/cover_storage_service_factory.dart';
import '../core/services/fake_remote_store_factory.dart';
import '../core/services/library_repository.dart';
import '../core/services/library_repository_factory.dart';
import '../core/services/sync_engine.dart';
import '../features/home/presentation/home_screen.dart';

class PersonalLibraryApp extends StatelessWidget {
  factory PersonalLibraryApp({
    Key? key,
    LibraryRepository? repository,
    CoverStorageService? coverStorageService,
    SyncEngine? syncEngine,
  }) {
    final resolvedRepository = repository ?? createLibraryRepository();
    final resolvedCoverStorageService =
        coverStorageService ?? createCoverStorageService();
    final resolvedSyncEngine = syncEngine ??
        SyncEngine(
          localRepository: resolvedRepository,
          localCoverStorage: resolvedCoverStorageService,
          remoteStore: createFakeRemoteStore(resolvedRepository),
        );

    return PersonalLibraryApp._(
      key: key,
      repository: resolvedRepository,
      coverStorageService: resolvedCoverStorageService,
      syncEngine: resolvedSyncEngine,
    );
  }

  const PersonalLibraryApp._({
    super.key,
    required this.repository,
    required this.coverStorageService,
    required this.syncEngine,
  });

  final LibraryRepository repository;
  final CoverStorageService coverStorageService;
  final SyncEngine syncEngine;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bookshelf',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6B4F3A)),
        scaffoldBackgroundColor: const Color(0xFFF6F1EA),
      ),
      home: HomeScreen(
        repository: repository,
        coverStorageService: coverStorageService,
        syncEngine: syncEngine,
      ),
    );
  }
}
