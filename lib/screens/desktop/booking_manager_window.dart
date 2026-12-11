import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/booking.dart';
import '../../models/user_profile.dart';
import '../../services/desktop_staff_service.dart';

class BookingManagerWindow extends StatefulWidget {
  const BookingManagerWindow({
    super.key,
    required this.profile,
    required this.bookings,
    required this.isLoading,
    required this.onRefresh,
  });

  final UserProfile profile;
  final List<Booking> bookings;
  final bool isLoading;
  final Future<void> Function() onRefresh;

  @override
  State<BookingManagerWindow> createState() => _BookingManagerWindowState();
}

class _BookingManagerWindowState extends State<BookingManagerWindow> {
  final _staffService = DesktopStaffService();
  final _searchController = TextEditingController();

  BookingStatus? _statusFilter;
  DateTime? _dateFilter;
  String? _busyBookingId;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Booking> get _filteredBookings {
    final query = _searchController.text.trim().toLowerCase();
    return widget.bookings.where((b) {
      if (_statusFilter != null && b.status != _statusFilter) {
        return false;
      }
      if (_dateFilter != null) {
        final d = b.visitDate;
        if (d.year != _dateFilter!.year ||
            d.month != _dateFilter!.month ||
            d.day != _dateFilter!.day) {
          return false;
        }
      }
      if (query.isNotEmpty) {
        final matchesCode = b.bookingCode.toLowerCase().contains(query);
        final matchesName = b.visitorName.toLowerCase().contains(query);
        final matchesPhone = b.visitorPhone.toLowerCase().contains(query);
        if (!matchesCode && !matchesName && !matchesPhone) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  Future<void> _pickFilterDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateFilter ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) {
      setState(() => _dateFilter = picked);
    }
  }

  Future<void> _showProofPreview(Booking booking) async {
    if (booking.paymentProofUrl == null || booking.paymentProofUrl!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengunjung belum mengunggah bukti bayar.')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Bukti Pembayaran • ${booking.bookingCode}'),
        content: SizedBox(
          width: 440,
          height: 360,
          child: FutureBuilder<String?>(
            future:
                _staffService.getPaymentProofSignedUrl(booking.paymentProofUrl),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final url = snapshot.data;
              if (url == null) {
                return const Center(
                  child: Text('Gagal memuat gambar bukti pembayaran.'),
                );
              }
              return InteractiveViewer(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Center(
                    child: Text('Format gambar bukti bayar tidak dapat dimuat.'),
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<void> _changeStatus(
    Booking booking,
    BookingStatus targetStatus, {
    String? confirmTitle,
    String? confirmBody,
  }) async {
    if (confirmTitle != null) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(confirmTitle),
          content: Text(confirmBody ?? ''),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ya, Lanjutkan'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    setState(() => _busyBookingId = booking.id);
    try {
      await _staffService.updateBookingStatus(
        bookingId: booking.id,
        newStatus: targetStatus,
        verifiedBy: widget.profile.isPengelola ? widget.profile.id : null,
      );
      await widget.onRefresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Status ${booking.bookingCode} diperbarui menjadi ${targetStatus.value}.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memperbarui status: $e')),
      );
    } finally {
      if (mounted) setState(() => _busyBookingId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPengelola = widget.profile.isPengelola;
    final items = _filteredBookings;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Manajemen Reservasi & Check-In',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    isPengelola
                        ? 'Pantau pesanan real-time, verifikasi bukti bayar, dan lakukan check-in loket.'
                        : 'Pantau pesanan real-time dan lakukan check-in E-Ticket pengunjung terkonfirmasi.',
                    style: const TextStyle(color: AppTheme.textMuted),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: widget.onRefresh,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Refresh'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 280,
                    child: TextField(
                      controller: _searchController,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Cari Kode Booking / Nama / HP',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {});
                                },
                                icon: const Icon(Icons.clear_rounded),
                              )
                            : null,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 240,
                    child: DropdownButtonFormField<BookingStatus?>(
                      isExpanded: true,
                      initialValue: _statusFilter,
                      decoration: const InputDecoration(labelText: 'Filter Status'),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('Semua Status')),
                        DropdownMenuItem(
                          value: BookingStatus.pendingPayment,
                          child: Text('Menunggu Pembayaran'),
                        ),
                        DropdownMenuItem(
                          value: BookingStatus.waitingVerify,
                          child: Text('Menunggu Verifikasi'),
                        ),
                        DropdownMenuItem(
                          value: BookingStatus.confirmed,
                          child: Text('Terkonfirmasi'),
                        ),
                        DropdownMenuItem(
                          value: BookingStatus.visited,
                          child: Text('Sudah Berkunjung'),
                        ),
                        DropdownMenuItem(
                          value: BookingStatus.cancelled,
                          child: Text('Dibatalkan'),
                        ),
                      ],
                      onChanged: (v) => setState(() => _statusFilter = v),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _pickFilterDate,
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(
                      _dateFilter == null
                          ? 'Semua Tanggal'
                          : AppFormatters.formatDate(_dateFilter!),
                    ),
                  ),
                  if (_dateFilter != null)
                    TextButton(
                      onPressed: () => setState(() => _dateFilter = null),
                      child: const Text('Reset Tanggal'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: widget.isLoading
                ? const Center(child: CircularProgressIndicator())
                : Card(
                    child: items.isEmpty
                        ? const Center(
                            child: Text('Tidak ada data reservasi yang cocok.'),
                          )
                        : SingleChildScrollView(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: DataTable(
                                columnSpacing: 20,
                                headingRowColor: WidgetStatePropertyAll(
                                  AppTheme.primaryGreen.withValues(alpha: 0.08),
                                ),
                                columns: const [
                                  DataColumn(label: Text('Kode Booking')),
                                  DataColumn(label: Text('Pengunjung')),
                                  DataColumn(label: Text('Tiket & Jml')),
                                  DataColumn(label: Text('Tgl Kunjungan')),
                                  DataColumn(label: Text('Total')),
                                  DataColumn(label: Text('Status')),
                                  DataColumn(label: Text('Bukti Bayar')),
                                  DataColumn(label: Text('Aksi')),
                                ],
                                rows: items.map((booking) {
                                  final isBusy = _busyBookingId == booking.id;
                                  final canVerify = isPengelola &&
                                      (booking.status ==
                                              BookingStatus.waitingVerify ||
                                          booking.status ==
                                              BookingStatus.pendingPayment);
                                  final canCheckIn =
                                      booking.status == BookingStatus.confirmed;

                                  return DataRow(
                                    cells: [
                                      DataCell(
                                        Text(
                                          booking.bookingCode,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: AppTheme.primaryGreen,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              booking.visitorName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              booking.visitorPhone,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppTheme.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          '${booking.ticketTypeName ?? 'Tiket'} (${booking.quantity}x)',
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          AppFormatters.formatDate(
                                            booking.visitDate,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        Text(
                                          AppFormatters.formatRupiah(
                                            booking.totalAmount,
                                          ),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      DataCell(
                                        BookingStatusBadge(
                                          status: booking.status,
                                        ),
                                      ),
                                      DataCell(
                                        booking.paymentProofUrl != null
                                            ? TextButton.icon(
                                                onPressed: () =>
                                                    _showProofPreview(booking),
                                                icon: const Icon(
                                                  Icons.image_outlined,
                                                  size: 18,
                                                ),
                                                label: const Text('Lihat'),
                                              )
                                            : const Text(
                                                '-',
                                                style: TextStyle(
                                                  color: Colors.grey,
                                                ),
                                              ),
                                      ),
                                      DataCell(
                                        isBusy
                                            ? const SizedBox(
                                                width: 18,
                                                height: 18,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                ),
                                              )
                                            : Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  if (canVerify) ...[
                                                    FilledButton(
                                                      onPressed: () =>
                                                          _changeStatus(
                                                        booking,
                                                        BookingStatus.confirmed,
                                                        confirmTitle:
                                                            'Verifikasi Pembayaran?',
                                                        confirmBody:
                                                            'Konfirmasi pembayaran untuk ${booking.bookingCode} (${AppFormatters.formatRupiah(booking.totalAmount)})?',
                                                      ),
                                                      child: const Text(
                                                        'Verifikasi',
                                                      ),
                                                    ),
                                                    const SizedBox(width: 6),
                                                    OutlinedButton(
                                                      onPressed: () =>
                                                          _changeStatus(
                                                        booking,
                                                        BookingStatus.cancelled,
                                                        confirmTitle:
                                                            'Tolak / Batalkan Pesanan?',
                                                        confirmBody:
                                                            'Pesanan ${booking.bookingCode} akan dibatalkan.',
                                                      ),
                                                      style: OutlinedButton
                                                          .styleFrom(
                                                        foregroundColor:
                                                            Colors.red.shade700,
                                                        side: BorderSide(
                                                          color: Colors
                                                              .red.shade300,
                                                        ),
                                                      ),
                                                      child: const Text('Tolak'),
                                                    ),
                                                  ],
                                                  if (canCheckIn)
                                                    FilledButton.icon(
                                                      onPressed: () =>
                                                          _changeStatus(
                                                        booking,
                                                        BookingStatus.visited,
                                                        confirmTitle:
                                                            'Check-In Pengunjung?',
                                                        confirmBody:
                                                            'Tandai E-Ticket ${booking.bookingCode} sebagai sudah berkunjung?',
                                                      ),
                                                      icon: const Icon(
                                                        Icons
                                                            .check_circle_outline,
                                                        size: 18,
                                                      ),
                                                      label: const Text(
                                                        'Check-In',
                                                      ),
                                                    ),
                                                  if (!canVerify && !canCheckIn)
                                                    const Text(
                                                      '-',
                                                      style: TextStyle(
                                                        color: Colors.grey,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                      ),
                                    ],
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
