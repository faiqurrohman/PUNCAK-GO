import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/skeleton_loading.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/booking.dart';
import '../../models/destination.dart';
import '../../models/review.dart';
import '../../models/user_profile.dart';
import '../../services/auth_service.dart';
import '../../services/booking_service.dart';
import '../../services/guest_booking_store.dart';
import '../../services/review_service.dart';
import '../auth/login_screen.dart';
import '../booking/payment_and_eticket_screen.dart';
import '../review/review_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.destination});

  final Destination? destination;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _authService = AuthService();
  final _bookingService = BookingService();
  final _reviewService = ReviewService();
  final _guestStore = GuestBookingStore();

  UserProfile? _profile;
  List<Booking> _bookings = [];
  List<Review> _reviews = [];
  List<SavedGuestBooking> _guestBookings = [];
  String _bookingFilter = 'all'; // 'all', 'active', 'done', 'cancelled'
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadProfileData();
  }

  Future<void> _loadProfileData() async {
    final guestSaved = await _guestStore.getSavedBookings();

    if (!_authService.isLoggedIn) {
      if (mounted) {
        setState(() {
          _profile = null;
          _bookings = [];
          _reviews = [];
          _guestBookings = guestSaved;
          _isLoading = false;
        });
      }
      return;
    }

    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _authService.getCurrentProfile(),
        _bookingService.fetchMyBookings(),
        _reviewService.fetchMyReviews(),
      ]);
      if (!mounted) return;
      setState(() {
        _profile = results[0] as UserProfile?;
        _bookings = results[1] as List<Booking>;
        _reviews = results[2] as List<Review>;
        _guestBookings = guestSaved;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _guestBookings = guestSaved;
        _isLoading = false;
      });
    }
  }

  Future<void> _editProfileDialog() async {
    final nameCtrl = TextEditingController(text: _profile?.fullName ?? '');
    final phoneCtrl = TextEditingController(text: _profile?.phone ?? '');
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Profil'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Nama lengkap wajib diisi'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Nomor HP'),
                validator: (v) {
                  final digits =
                      AppFormatters.normalizePhoneForStorage(v ?? '');
                  if (digits.length < 9) {
                    return 'Masukkan nomor HP yang valid';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );

    if (saved == true) {
      try {
        final updated = await _authService.updateProfile(
          fullName: nameCtrl.text,
          phone: AppFormatters.normalizePhoneForStorage(phoneCtrl.text),
        );
        if (!mounted) return;
        setState(() => _profile = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil berhasil diperbarui.')),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppFormatters.formatError(e))),
        );
      }
    }

    nameCtrl.dispose();
    phoneCtrl.dispose();
  }

  Future<void> _changePasswordDialog() async {
    final passCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ubah Kata Sandi'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: passCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Kata Sandi Baru'),
                validator: (v) => (v == null || v.length < 6)
                    ? 'Minimal 6 karakter'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: confirmCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Konfirmasi Kata Sandi',
                ),
                validator: (v) => (v != passCtrl.text)
                    ? 'Konfirmasi kata sandi tidak cocok'
                    : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Perbarui'),
          ),
        ],
      ),
    );

    if (saved == true) {
      try {
        await _authService.changePassword(passCtrl.text);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kata sandi berhasil diperbarui.')),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppFormatters.formatError(e))),
        );
      }
    }

    passCtrl.dispose();
    confirmCtrl.dispose();
  }

  Future<void> _logout() async {
    await _authService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => LoginScreen(initialDestination: widget.destination),
      ),
      (route) => false,
    );
  }

  void _goToLogin() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => LoginScreen(initialDestination: widget.destination),
      ),
      (route) => false,
    );
  }

  Future<void> _openSavedGuestTicket(SavedGuestBooking saved) async {
    try {
      final latest = await _bookingService.checkETicket(
        bookingCode: saved.bookingCode,
        visitorPhone: saved.visitorPhone,
      );
      if (!mounted || latest == null) return;
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => PaymentAndETicketScreen(
                booking: latest,
                destination: widget.destination,
              ),
            ),
          )
          .then((_) => _loadProfileData());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppFormatters.formatError(e))),
      );
    }
  }

  List<Booking> get _filteredBookings {
    return switch (_bookingFilter) {
      'active' => _bookings
          .where(
            (b) =>
                b.status == BookingStatus.pendingPayment ||
                b.status == BookingStatus.waitingVerify ||
                b.status == BookingStatus.confirmed,
          )
          .toList(),
      'done' =>
          _bookings.where((b) => b.status == BookingStatus.visited).toList(),
      'cancelled' =>
          _bookings.where((b) => b.status == BookingStatus.cancelled).toList(),
      _ => _bookings,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isLoggedIn = _authService.isLoggedIn;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil & Riwayat'),
        actions: [
          if (isLoggedIn)
            IconButton(
              tooltip: 'Keluar',
              onPressed: _logout,
              icon: const Icon(Icons.logout_rounded),
            ),
        ],
      ),
      body: !isLoggedIn
          ? _buildGuestView()
          : _isLoading
              ? const SkeletonCardList(itemCount: 3, cardHeight: 120)
              : RefreshIndicator(
                  onRefresh: _loadProfileData,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildUserCard(),
                      const SizedBox(height: 16),
                      _buildBookingHistory(),
                      const SizedBox(height: 16),
                      _buildReviewHistory(),
                      const SizedBox(height: 16),
                      _buildFaqAndHelpSection(),
                      const SizedBox(height: 20),
                      OutlinedButton.icon(
                        onPressed: _logout,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red.shade700,
                          side: BorderSide(color: Colors.red.shade300),
                        ),
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Keluar dari Akun'),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
    );
  }

  Widget _buildGuestView() {
    return RefreshIndicator(
      onRefresh: _loadProfileData,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(
                    child: CircleAvatar(
                      radius: 34,
                      backgroundColor: Color(0xFFE8F5E9),
                      child: Icon(
                        Icons.person_outline_rounded,
                        size: 38,
                        color: AppTheme.primaryGreen,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Anda Menggunakan Mode Tamu',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Mode Tamu hanya dapat menjelajah informasi wisata dan ulasan. Masuk atau daftar akun wisatawan untuk memesan tiket dan menyimpan riwayat E-Ticket Anda.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppTheme.textMuted),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _goToLogin,
                    icon: const Icon(Icons.login_rounded),
                    label: const Text('Masuk / Daftar Akun'),
                  ),
                  if (widget.destination != null) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ReviewScreen(destination: widget.destination!),
                          ),
                        );
                      },
                      icon: const Icon(Icons.rate_review_outlined),
                      label: const Text('Lihat & Tulis Ulasan Wisata'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_guestBookings.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Riwayat Pesanan Tamu (Perangkat Ini)',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            ..._guestBookings.map((saved) {
              final status = BookingStatus.fromValue(saved.statusValue);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    onTap: () => _openSavedGuestTicket(saved),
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
                        '${saved.ticketName ?? 'Tiket Wisata'} • ${AppFormatters.formatRupiah(saved.totalAmount)}',
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                  ),
                ),
              );
            }),
          ],
          const SizedBox(height: 16),
          _buildFaqAndHelpSection(),
        ],
      ),
    );
  }

  Widget _buildUserCard() {
    final name = _profile?.fullName ?? 'Wisatawan';
    final email = _profile?.email ?? _authService.currentUser?.email ?? '-';
    final phone = _profile?.phone ?? '-';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: AppTheme.primaryGreen,
                  child: Text(
                    AppFormatters.initialsFromName(name),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        email,
                        style: const TextStyle(color: AppTheme.textMuted),
                      ),
                      Text(
                        phone,
                        style: const TextStyle(color: AppTheme.textMuted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 22),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _editProfileDialog,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit Profil'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _changePasswordDialog,
                    icon: const Icon(Icons.lock_reset_outlined, size: 18),
                    label: const Text('Ubah Sandi'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookingHistory() {
    final items = _filteredBookings;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Riwayat Pemesanan Tiket',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Semua'),
              selected: _bookingFilter == 'all',
              onSelected: (_) => setState(() => _bookingFilter = 'all'),
            ),
            ChoiceChip(
              label: const Text('Aktif'),
              selected: _bookingFilter == 'active',
              onSelected: (_) => setState(() => _bookingFilter = 'active'),
            ),
            ChoiceChip(
              label: const Text('Selesai'),
              selected: _bookingFilter == 'done',
              onSelected: (_) => setState(() => _bookingFilter = 'done'),
            ),
            ChoiceChip(
              label: const Text('Dibatalkan'),
              selected: _bookingFilter == 'cancelled',
              onSelected: (_) => setState(() => _bookingFilter = 'cancelled'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Belum ada riwayat pemesanan pada filter ini.'),
            ),
          )
        else
          ...items.map(
            (booking) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (_) => PaymentAndETicketScreen(
                              booking: booking,
                              destination: widget.destination,
                            ),
                          ),
                        )
                        .then((_) => _loadProfileData());
                  },
                  title: SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          booking.bookingCode,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppTheme.primaryGreen,
                          ),
                        ),
                        BookingStatusBadge(status: booking.status),
                      ],
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${booking.ticketTypeName ?? 'Tiket Wisata'} • ${AppFormatters.formatDate(booking.visitDate)}\n'
                      '${booking.quantity} tiket • ${AppFormatters.formatRupiah(booking.totalAmount)}',
                    ),
                  ),
                  isThreeLine: true,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildReviewHistory() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Riwayat Ulasan Saya',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            if (widget.destination != null)
              TextButton(
                onPressed: () {
                  Navigator.of(context)
                      .push(
                        MaterialPageRoute(
                          builder: (_) =>
                              ReviewScreen(destination: widget.destination!),
                        ),
                      )
                      .then((_) => _loadProfileData());
                },
                child: const Text('Tulis Ulasan'),
              ),
          ],
        ),
        if (_reviews.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Anda belum menulis ulasan.'),
            ),
          )
        else
          ..._reviews.map(
            (review) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ListTile(
                  title: Row(
                    children: List.generate(
                      5,
                      (i) => Icon(
                        i < review.rating
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 18,
                        color: Colors.amber.shade700,
                      ),
                    ),
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(review.comment ?? '-'),
                  ),
                  trailing: Text(
                    AppFormatters.formatDate(review.createdAt),
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildFaqAndHelpSection() {
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              'Pusat Bantuan & Informasi',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          const ExpansionTile(
            title: Text('Bagaimana cara membayar via QRIS di HP yang sama?'),
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Text(
                  'Buka halaman Pembayaran & E-Ticket, tekan "Simpan / Bagikan Gambar QRIS", lalu buka aplikasi e-wallet/mobile banking dan pilih scan dari galeri. Setelah bayar, unggah screenshot bukti bayar.',
                  style: TextStyle(color: AppTheme.textMuted, height: 1.4),
                ),
              ),
            ],
          ),
          const ExpansionTile(
            title: Text('Apakah harus punya akun untuk memesan tiket?'),
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Text(
                  'Ya. Pengunjung tanpa login (Mode Tamu) dapat melihat informasi wisata, fasilitas, harga tiket, peta, dan ulasan. Untuk memesan tiket, silakan masuk atau daftar akun agar E-Ticket dan bukti pembayaran Anda tersimpan aman.',
                  style: TextStyle(color: AppTheme.textMuted, height: 1.4),
                ),
              ),
            ],
          ),
          ListTile(
            leading: const Icon(
              Icons.chat_outlined,
              color: AppTheme.primaryGreen,
            ),
            title: const Text('Hubungi WhatsApp Pengelola'),
            subtitle: const Text('Bantuan reservasi & informasi wisata'),
            onTap: () {
              AppFormatters.openWhatsApp(
                context,
                rawNumber: widget.destination?.whatsappNumber ?? '',
                message: 'Halo pengelola Wisata Desa Puncak Ratu, saya butuh bantuan.',
              );
            },
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: Text(
              'Wisata Desa Puncak Ratu • Versi 1.0.0',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }
}
