import 'package:flutter/material.dart';
import '../../services/guest_booking_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'status_badge.dart';

class SavedBookingHistorySection extends StatelessWidget {
  const SavedBookingHistorySection({
    super.key,
    required this.title,
    required this.bookings,
    required this.onTapBooking,
    required this.onDeleteBooking,
    required this.onClearAll,
  });

  final String title;
  final List<SavedGuestBooking> bookings;
  final ValueChanged<SavedGuestBooking> onTapBooking;
  final ValueChanged<SavedGuestBooking> onDeleteBooking;
  final VoidCallback onClearAll;

  Future<void> _confirmClearAll(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bersihkan Riwayat Perangkat?'),
        content: const Text(
          'Daftar pintasan pesanan di perangkat ini akan dihapus. Data transaksi yang sudah tercatat di server tidak terpengaruh.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus Semua'),
          ),
        ],
      ),
    );
    if (ok == true) {
      onClearAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            TextButton.icon(
              onPressed: () => _confirmClearAll(context),
              style: TextButton.styleFrom(
                foregroundColor: Colors.red.shade700,
              ),
              icon: const Icon(Icons.delete_sweep_outlined, size: 18),
              label: const Text('Bersihkan'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...bookings.map((saved) {
          final visitDate = saved.visitDate;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ListTile(
                onTap: () => onTapBooking(saved),
                title: SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        saved.bookingCode,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryGreen,
                        ),
                      ),
                      BookingStatusBadge(
                        status: saved.status,
                        isExpired: saved.isExpired,
                      ),
                    ],
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    '${saved.ticketName ?? 'Tiket Wisata'} • '
                    '${visitDate != null ? AppFormatters.formatDate(visitDate) : '-'} • '
                    '${AppFormatters.formatRupiah(saved.totalAmount)}',
                  ),
                ),
                trailing: IconButton(
                  tooltip: 'Hapus dari riwayat perangkat',
                  onPressed: () => onDeleteBooking(saved),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}
