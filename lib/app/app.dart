import 'package:flutter/material.dart';

import '../core/services/library_repository.dart';
import '../core/services/library_repository_factory.dart';
import '../features/home/presentation/home_screen.dart';

class PersonalLibraryApp extends StatelessWidget {
  PersonalLibraryApp({
    super.key,
    LibraryRepository? repository,
  }) : repository = repository ?? createLibraryRepository();

  final LibraryRepository repository;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bookshelf',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6B4F3A)),
        scaffoldBackgroundColor: const Color(0xFFF6F1EA),
      ),
      home: HomeScreen(repository: repository),
    );
  }
}
