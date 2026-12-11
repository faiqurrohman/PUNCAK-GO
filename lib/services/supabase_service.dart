import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  static bool _initialized = false;
  static String? initError;

  static bool get isInitialized => _initialized;
  static SupabaseClient get client => Supabase.instance.client;

  static Future<void> initialize() async {
    try {
      initError = null;
      await dotenv.load(fileName: '.env');

      final envUrl = dotenv.env['SUPABASE_URL']?.trim() ?? '';
      final envKey = dotenv.env['SUPABASE_ANON_KEY']?.trim() ?? '';

      const defineUrl = String.fromEnvironment('SUPABASE_URL');
      const defineKey = String.fromEnvironment('SUPABASE_ANON_KEY');

      final url = envUrl.isNotEmpty ? envUrl : defineUrl.trim();
      final anonKey = envKey.isNotEmpty ? envKey : defineKey.trim();

      if (url.isEmpty || anonKey.isEmpty) {
        throw StateError(
          'SUPABASE_URL atau SUPABASE_ANON_KEY kosong. Periksa file .env dan pubspec.yaml assets.',
        );
      }

      if (!url.startsWith('https://') && !url.startsWith('http://')) {
        throw FormatException('Format SUPABASE_URL tidak valid: $url');
      }

      await Supabase.initialize(
        url: url,
        publishableKey: anonKey,
      );
      _initialized = true;
    } catch (e) {
      _initialized = false;
      initError = e.toString();
      rethrow;
    }
  }
}
