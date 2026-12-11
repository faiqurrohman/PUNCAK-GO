import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/booking.dart';
import '../../models/destination.dart';
import '../../services/booking_service.dart';
import '../../services/guest_booking_store.dart';
import '../booking/payment_and_eticket_screen.dart';

class CheckTicketScreen extends StatefulWidget {
  const CheckTicketScreen({super.key, this.destination});

  final Destination? destination;

  @override
  State<CheckTicketScreen> createState() => _CheckTicketScreenState();
}

class _CheckTicketScreenState extends State<CheckTicketScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _phoneController = TextEditingController();
  final _bookingService = BookingService();
  final _guestStore = GuestBookingStore();

  bool _isLoading = false;
  Booking? _foundBooking;
  bool _hasSearched = false;
  List<SavedGuestBooking> _recentGuestBookings = [];

  @override
  void initState() {
    super.initState();
    _loadSavedBookings();
  }

  @override
  void dispose() {
    _codeController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedBookings() async {
    final list = await _guestStore.getSavedBookings();
    if (mounted) {
      setState(() => _recentGuestBookings = list);
    }
  }

  Future<void> _searchTicket() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _hasSearched = true;
    });

    try {
      final result = await _bookingService.checkETicket(
        bookingCode: _codeController.text,
        visitorPhone: _phoneController.text,
      );
      await _loadSavedBookings();
      if (!mounted) return;
      setState(() {
        _foundBooking = result;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _foundBooking = null;
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Gagal memeriksa E-Ticket: ${AppFormatters.formatError(e)}',
          ),
        ),
      );
    }
  }

  Future<void> _openSavedTicket(SavedGuestBooking saved) async {
    _codeController.text = saved.bookingCode;
    _phoneController.text = saved.visitorPhone;
    await _searchTicket();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cek Status E-Ticket')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Cari Tiket Anda',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Masukkan Kode Booking dan Nomor HP yang digunakan saat pemesanan untuk memeriksa status E-Ticket Anda.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _codeController,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Kode Booking',
                          hintText: 'Contoh: PR-20261206-A1B2',
                          prefixIcon: Icon(Icons.qr_code_outlined),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Kode booking wajib diisi'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Nomor HP Pemesan',
                          hintText: '081234567890',
                          prefixIcon: Icon(Icons.phone_outlined),
                        ),
                        validator: (v) {
                          final digits =
                              AppFormatters.normalizePhoneForStorage(v ?? '');
                          if (digits.length < 9) {
                            return 'Nomor HP wajib diisi dengan benar';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _isLoading ? null : _searchTicket,
                        icon: _isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.search_rounded),
                        label: const Text('Cek E-Ticket'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_hasSearched && !_isLoading && _foundBooking == null)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Icon(
                        Icons.search_off_rounded,
                        size: 44,
                        color: Colors.grey,
                      ),
                      SizedBox(height: 8),
                      Text(
                        'E-Ticket Tidak Ditemukan',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Pastikan Kode Booking dan Nomor HP sesuai dengan data saat pemesanan.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            if (_foundBooking != null) ...[
              _buildResultCard(_foundBooking!),
              const SizedBox(height: 16),
            ],
            if (_recentGuestBookings.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'Pesanan Terakhir di Perangkat Ini',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),
              ..._recentGuestBookings.map((saved) {
                final status = BookingStatus.fromValue(saved.statusValue);
                final visitDate = DateTime.tryParse(saved.visitDateIso);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    child: ListTile(
                      onTap: () => _openSavedTicket(saved),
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
                            BookingStatusBadge(status: status),
                          ],
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${saved.ticketName ?? 'Tiket Puncak Ratu'} • '
                          '${visitDate != null ? AppFormatters.formatDate(visitDate) : '-'} • '
                          '${AppFormatters.formatRupiah(saved.totalAmount)}',
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                    ),
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(Booking booking) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  booking.bookingCode,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    color: AppTheme.primaryGreen,
                  ),
                ),
                BookingStatusBadge(status: booking.status),
              ],
            ),
            const Divider(height: 20),
            Text(
              booking.ticketTypeName ?? 'Tiket Wisata Puncak Ratu',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text('Pengunjung: ${booking.visitorName}'),
            Text('Tanggal: ${AppFormatters.formatDate(booking.visitDate)}'),
            Text(
              'Jumlah: ${booking.quantity} tiket • ${AppFormatters.formatRupiah(booking.totalAmount)}',
            ),
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context)
                    .push(
                      MaterialPageRoute(
                        builder: (_) => PaymentAndETicketScreen(
                          booking: booking,
                          destination: widget.destination,
                        ),
                      ),
                    )
                    .then((_) => _searchTicket());
              },
              child: Text(
                booking.status == BookingStatus.pendingPayment
                    ? 'Bayar / Unggah Bukti Pembayaran'
                    : 'Lihat E-Ticket Lengkap',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
