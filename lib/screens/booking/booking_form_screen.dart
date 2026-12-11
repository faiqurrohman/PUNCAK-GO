import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/booking_auth_gate.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../models/destination.dart';
import '../../models/ticket_type.dart';
import '../../services/auth_service.dart';
import '../../services/booking_service.dart';
import 'payment_and_eticket_screen.dart';

class BookingFormScreen extends StatefulWidget {
  const BookingFormScreen({
    super.key,
    required this.tickets,
    required this.initialTicket,
    this.destination,
  });

  final List<TicketType> tickets;
  final TicketType initialTicket;
  final Destination? destination;

  @override
  State<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends State<BookingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _authService = AuthService();
  final _bookingService = BookingService();

  late TicketType _selectedTicket;
  DateTime _visitDate = _dateOnly(DateTime.now());
  int _quantity = 1;
  String _paymentMethod = 'QRIS';
  bool _isSubmitting = false;

  static DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  @override
  void initState() {
    super.initState();
    _selectedTicket = widget.initialTicket;
    _prefillProfile();
  }

  Future<void> _prefillProfile() async {
    if (!_authService.isLoggedIn) return;
    try {
      final profile = await _authService.getCurrentProfile();
      if (!mounted || profile == null) return;
      if (_nameController.text.isEmpty) {
        _nameController.text = profile.fullName;
      }
      if (_phoneController.text.isEmpty && profile.phone != null) {
        _phoneController.text = profile.phone!;
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  DateTime _nextWeekday(int targetWeekday) {
    final today = _dateOnly(DateTime.now());
    final diff = (targetWeekday - today.weekday) % 7;
    return today.add(Duration(days: diff));
  }

  Future<void> _pickDate() async {
    final today = _dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _visitDate.isBefore(today) ? today : _visitDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 180)),
    );
    if (picked != null) {
      setState(() => _visitDate = _dateOnly(picked));
    }
  }

  Future<void> _confirmAndSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    final normalizedPhone =
        AppFormatters.normalizePhoneForStorage(_phoneController.text);
    final totalAmount = _selectedTicket.price * _quantity;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi Pesanan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tiket: ${_selectedTicket.name}'),
            Text('Tanggal: ${AppFormatters.formatDate(_visitDate)}'),
            Text('Jumlah: $_quantity tiket'),
            Text('Pemesan: ${_nameController.text.trim()}'),
            Text('No. HP: $normalizedPhone'),
            Text('Metode: $_paymentMethod'),
            const Divider(height: 20),
            Text(
              'Total: ${AppFormatters.formatRupiah(totalAmount)}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: AppTheme.primaryGreen,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Pastikan Nomor HP benar karena digunakan untuk memeriksa E-Ticket.',
              style: TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Ubah'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Buat Pesanan'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    await _submitBooking();
  }

  Future<void> _submitBooking() async {
    setState(() => _isSubmitting = true);

    try {
      final booking = await _bookingService.createBooking(
        ticketType: _selectedTicket,
        visitorName: _nameController.text,
        visitorPhone: _phoneController.text,
        visitDate: _visitDate,
        quantity: _quantity,
        paymentMethod: _paymentMethod,
      );

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => PaymentAndETicketScreen(
            booking: booking,
            destination: widget.destination,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membuat reservasi: ${AppFormatters.formatError(e)}'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalAmount = _selectedTicket.price * _quantity;
    final isGuest = !_authService.isLoggedIn;
    final today = _dateOnly(DateTime.now());
    final tomorrow = today.add(const Duration(days: 1));
    final saturday = _nextWeekday(DateTime.saturday);
    final sunday = _nextWeekday(DateTime.sunday);

    return Scaffold(
      appBar: AppBar(title: const Text('Formulir Reservasi Tiket')),
      body: isGuest
          ? EmptyStateView(
              icon: Icons.lock_outline_rounded,
              title: 'Login Diperlukan',
              subtitle:
                  'Silakan masuk atau daftar akun wisatawan terlebih dahulu untuk melakukan pemesanan tiket.',
              actionLabel: 'Masuk / Daftar Sekarang',
              onAction: () async {
                final ok = await ensureAuthenticatedForBooking(
                  context,
                  destination: widget.destination,
                );
                if (ok && mounted) {
                  await _prefillProfile();
                  setState(() {});
                }
              },
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
              DropdownButtonFormField<TicketType>(
                isExpanded: true,
                initialValue: _selectedTicket,
                decoration: const InputDecoration(
                  labelText: 'Jenis Tiket',
                  prefixIcon: Icon(Icons.confirmation_number_outlined),
                ),
                items: widget.tickets
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(
                          '${t.name} (${AppFormatters.formatRupiah(t.price)})',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _selectedTicket = value);
                },
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Tanggal Kunjungan',
                    prefixIcon: Icon(Icons.calendar_today_outlined),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(AppFormatters.formatDate(_visitDate)),
                      const Text(
                        'Pilih Kalender',
                        style: TextStyle(
                          color: AppTheme.primaryGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _QuickDateChip(
                    label: 'Hari Ini',
                    selected: _visitDate == today,
                    onTap: () => setState(() => _visitDate = today),
                  ),
                  _QuickDateChip(
                    label: 'Besok',
                    selected: _visitDate == tomorrow,
                    onTap: () => setState(() => _visitDate = tomorrow),
                  ),
                  _QuickDateChip(
                    label: 'Sabtu Ini',
                    selected: _visitDate == saturday,
                    onTap: () => setState(() => _visitDate = saturday),
                  ),
                  _QuickDateChip(
                    label: 'Minggu Ini',
                    selected: _visitDate == sunday,
                    onTap: () => setState(() => _visitDate = sunday),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Jumlah Tiket',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Row(
                        children: [
                          IconButton.outlined(
                            onPressed: _quantity > 1
                                ? () => setState(() => _quantity--)
                                : null,
                            icon: const Icon(Icons.remove),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Text(
                              '$_quantity',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          IconButton.outlined(
                            onPressed: _quantity < 50
                                ? () => setState(() => _quantity++)
                                : null,
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap Pemesan',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama pemesan wajib diisi'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Nomor HP / WhatsApp',
                  hintText: '081234567890',
                  helperText: 'Otomatis dinormalisasi ke format 08...',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) {
                  final digits =
                      AppFormatters.normalizePhoneForStorage(v ?? '');
                  if (digits.length < 9) {
                    return 'Masukkan nomor HP yang valid';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _paymentMethod,
                decoration: const InputDecoration(
                  labelText: 'Metode Pembayaran',
                  prefixIcon: Icon(Icons.qr_code_2_rounded),
                ),
                items: const [
                  DropdownMenuItem(value: 'QRIS', child: Text('QRIS')),
                  DropdownMenuItem(
                    value: 'E-Wallet',
                    child: Text('E-Wallet (Dana / OVO / GoPay)'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _paymentMethod = v);
                },
              ),
              const SizedBox(height: 20),
              Card(
                color: AppTheme.primaryGreen.withValues(alpha: 0.06),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Pembayaran',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        AppFormatters.formatRupiah(totalAmount),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.primaryGreen,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _isSubmitting ? null : _confirmAndSubmit,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Buat Pesanan & Lanjut Bayar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickDateChip extends StatelessWidget {
  const _QuickDateChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.primaryGreen.withValues(alpha: 0.16),
    );
  }
}
