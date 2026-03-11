import 'package:flutter/material.dart';

import '../features/home/presentation/home_screen.dart';

class PersonalLibraryApp extends StatelessWidget {
  const PersonalLibraryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bookshelf',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6B4F3A)),
        scaffoldBackgroundColor: const Color(0xFFF6F1EA),
      ),
      home: const HomeScreen(),
    );
  }
}
