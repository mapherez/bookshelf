import 'package:flutter/material.dart';

import '../core/services/fake_remote_store_factory.dart';
import '../core/services/library_repository.dart';
import '../core/services/library_repository_factory.dart';
import '../core/services/sync_engine.dart';
import '../features/home/presentation/home_screen.dart';

class PersonalLibraryApp extends StatelessWidget {
  factory PersonalLibraryApp({
    Key? key,
    LibraryRepository? repository,
    SyncEngine? syncEngine,
  }) {
    final resolvedRepository = repository ?? createLibraryRepository();
    final resolvedSyncEngine = syncEngine ??
        SyncEngine(
          localRepository: resolvedRepository,
          remoteStore: createFakeRemoteStore(resolvedRepository),
        );

    return PersonalLibraryApp._(
      key: key,
      repository: resolvedRepository,
      syncEngine: resolvedSyncEngine,
    );
  }

  const PersonalLibraryApp._({
    super.key,
    required this.repository,
    required this.syncEngine,
  });

  final LibraryRepository repository;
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
      home: HomeScreen(repository: repository, syncEngine: syncEngine),
    );
  }
}
