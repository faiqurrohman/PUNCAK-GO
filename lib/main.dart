import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'screens/desktop/login_window.dart';
import 'screens/splash_screen.dart';
import 'services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? startupError;
  try {
    await SupabaseService.initialize();
  } catch (e) {
    startupError = e.toString();
  }
  runApp(PuncakRatuApp(startupError: startupError));
}

class PuncakRatuApp extends StatelessWidget {
  const PuncakRatuApp({super.key, this.home, this.startupError});

  final Widget? home;
  final String? startupError;

  @override
  Widget build(BuildContext context) {
    final Widget resolvedHome;
    if (home != null) {
      resolvedHome = home!;
    } else if (startupError != null) {
      resolvedHome = _StartupErrorScreen(errorMessage: startupError!);
    } else if (!kIsWeb && Platform.isWindows) {
      resolvedHome = const LoginWindow();
    } else {
      resolvedHome = const SplashScreen();
    }

    return MaterialApp(
      title: 'Wisata Desa Puncak Ratu',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: resolvedHome,
    );
  }
}

class _StartupErrorScreen extends StatelessWidget {
  const _StartupErrorScreen({required this.errorMessage});

  final String errorMessage;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 56, color: Colors.red.shade700),
                const SizedBox(height: 16),
                const Text(
                  'Gagal Menginisialisasi Konfigurasi Aplikasi',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                SelectableText(
                  errorMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.red.shade900),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
