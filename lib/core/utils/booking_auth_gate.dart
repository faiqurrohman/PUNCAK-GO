import 'package:flutter/material.dart';
import '../../models/destination.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/auth/register_screen.dart';
import '../../services/auth_service.dart';

/// Memastikan pengguna sudah login sebelum membuka formulir pemesanan tiket.
Future<bool> ensureAuthenticatedForBooking(
  BuildContext context, {
  Destination? destination,
}) async {
  final authService = AuthService();
  if (authService.isLoggedIn) return true;

  final action = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Masuk untuk Memesan Tiket'),
      content: const Text(
        'Mode Tamu hanya dapat melihat informasi wisata dan daftar harga tiket. Silakan masuk atau daftar akun terlebih dahulu agar tiket dan bukti pembayaran Anda tersimpan aman.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, 'cancel'),
          child: const Text('Batal'),
        ),
        OutlinedButton(
          onPressed: () => Navigator.pop(ctx, 'register'),
          child: const Text('Daftar Akun'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, 'login'),
          child: const Text('Masuk'),
        ),
      ],
    ),
  );

  if (!context.mounted) return false;

  if (action == 'login') {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => LoginScreen(
          initialDestination: destination,
          returnResultOnAuth: true,
        ),
      ),
    );
    return result == true && authService.isLoggedIn;
  }

  if (action == 'register') {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RegisterScreen(
          initialDestination: destination,
          returnResultOnAuth: true,
        ),
      ),
    );
    return result == true && authService.isLoggedIn;
  }

  return false;
}
