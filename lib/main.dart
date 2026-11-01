import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const MimbryApp());
}

class MimbryApp extends StatelessWidget {
  const MimbryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'mimbry',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const HomeScreen(),
    );
  }
}
