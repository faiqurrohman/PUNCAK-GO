import 'package:flutter/material.dart';
import '../../models/booking.dart';

class BookingStatusBadge extends StatelessWidget {
  const BookingStatusBadge({super.key, required this.status});

  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, bgColor, textColor, icon) = switch (status) {
      BookingStatus.pendingPayment => (
          'Menunggu Pembayaran',
          const Color(0xFFFEF3C7),
          const Color(0xFF92400E),
          Icons.schedule_rounded,
        ),
      BookingStatus.waitingVerify => (
          'Menunggu Verifikasi',
          const Color(0xFFDBEAFE),
          const Color(0xFF1E40AF),
          Icons.hourglass_top_rounded,
        ),
      BookingStatus.confirmed => (
          'Terkonfirmasi',
          const Color(0xFFDCFCE7),
          const Color(0xFF166534),
          Icons.verified_rounded,
        ),
      BookingStatus.visited => (
          'Sudah Berkunjung',
          const Color(0xFFE0E7FF),
          const Color(0xFF3730A3),
          Icons.check_circle_rounded,
        ),
      BookingStatus.cancelled => (
          'Dibatalkan',
          const Color(0xFFFEE2E2),
          const Color(0xFF991B1B),
          Icons.cancel_rounded,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: textColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
