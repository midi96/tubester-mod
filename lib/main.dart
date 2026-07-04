// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/material.dart';

import 'ui/home_screen.dart';

void main() {
  runApp(const TubesterApp());
}

class TubesterApp extends StatelessWidget {
  const TubesterApp({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFFE5322D), // warm red
      brightness: Brightness.dark,
    );
    return MaterialApp(
      title: 'Tubester',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: scheme.surface,
      ),
      home: const HomeScreen(),
    );
  }
}
