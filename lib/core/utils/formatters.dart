import 'dart:io';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class AppFormatters {
  static String formatRupiah(num amount) {
    final value = amount.round();
    final isNegative = value < 0;
    final digits = value.abs().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final reverseIndex = digits.length - i;
      buffer.write(digits[i]);
      if (reverseIndex > 1 && reverseIndex % 3 == 1) {
        buffer.write('.');
      }
    }
    return '${isNegative ? '-' : ''}Rp $buffer';
  }

  static String formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    final day = date.day.toString().padLeft(2, '0');
    final month = months[date.month - 1];
    return '$day $month ${date.year}';
  }

  static String formatApiDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static String normalizeWhatsappNumber(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0')) {
      return '62${digits.substring(1)}';
    }
    return digits;
  }

  /// Menormalkan nomor HP lokal agar konsisten antara booking & cek E-Ticket (08...).
  static String normalizePhoneForStorage(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('62')) {
      return '0${digits.substring(2)}';
    }
    if (digits.startsWith('8')) {
      return '0$digits';
    }
    return digits;
  }

  /// Menghitung status buka/tutup sementara berdasarkan jam WIB (07.00 - 17.00 default).
  static bool isWithinOperatingHours({DateTime? now}) {
    final current = (now ?? DateTime.now().toUtc().add(const Duration(hours: 7)));
    final minutes = current.hour * 60 + current.minute;
    return minutes >= 7 * 60 && minutes < 17 * 60;
  }

  /// Pesanan belum dibayar yang tanggal kunjungannya sudah lewat dari hari ini.
  static bool isBookingExpired(
    DateTime visitDate,
    Object status, {
    DateTime? today,
  }) {
    final statusStr = status.toString();
    final isPending = statusStr.contains('pendingPayment') ||
        statusStr.contains('pending_payment');
    if (!isPending) return false;

    final ref = today ?? DateTime.now();
    final todayDate = DateTime(ref.year, ref.month, ref.day);
    final visitOnly = DateTime(visitDate.year, visitDate.month, visitDate.day);
    return visitOnly.isBefore(todayDate);
  }

  static String initialsFromName(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'PR';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  static Future<void> openExternalUrl(
    BuildContext context,
    String url, {
    String? fallbackMessage,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(fallbackMessage ?? 'Tautan tidak valid.')),
        );
      }
      return;
    }

    final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(fallbackMessage ?? 'Tidak dapat membuka tautan.'),
        ),
      );
    }
  }

  static Future<void> openWhatsApp(
    BuildContext context, {
    required String rawNumber,
    required String message,
  }) async {
    final phone = normalizeWhatsappNumber(rawNumber);
    if (phone.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nomor WhatsApp pengelola belum tersedia.')),
        );
      }
      return;
    }
    final encoded = Uri.encodeComponent(message);
    await openExternalUrl(
      context,
      'https://wa.me/$phone?text=$encoded',
      fallbackMessage: 'Gagal membuka WhatsApp.',
    );
  }

  static String formatError(Object error) {
    if (error is AuthRetryableFetchException) {
      return 'Gagal terhubung ke layanan Auth (${error.statusCode ?? '-'}): ${error.message}';
    }
    if (error is AuthException) {
      return 'AuthException (${error.statusCode ?? '-'}): ${error.message}';
    }
    if (error is SocketException) {
      final host = error.address?.host;
      final hostSuffix = (host != null && host.isNotEmpty) ? ' [$host]' : '';
      return 'SocketException$hostSuffix: ${error.message} (OS Error: ${error.osError?.message ?? '-'})';
    }
    if (error is HandshakeException) {
      return 'SSL HandshakeException: ${error.message}';
    }
    if (error is PostgrestException) {
      return 'Database error (${error.code ?? '-'}): ${error.message}';
    }
    if (error is StorageException) {
      return 'Storage error (${error.statusCode ?? '-'}): ${error.message}';
    }
    return error.toString();
  }
}
