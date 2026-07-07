import 'package:flutter/material.dart';

import 'database/sqlite_service.dart';
import 'screens/resident_shell_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SQLiteService.initialize();
  runApp(const HopeKioskApp());
}

class HopeKioskApp extends StatelessWidget {
  const HopeKioskApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hope Kiosk',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1565C0),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1565C0),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      themeMode: ThemeMode.system,
      home: const ResidentShellScreen(),
    );
  }
}
