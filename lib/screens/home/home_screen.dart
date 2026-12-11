import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/booking_auth_gate.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/skeleton_loading.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/booking.dart';
import '../../models/destination.dart';
import '../../models/ticket_type.dart';
import '../../services/auth_service.dart';
import '../../services/booking_service.dart';
import '../../services/destination_service.dart';
import '../../services/guest_booking_store.dart';
import '../../services/review_service.dart';
import '../auth/login_screen.dart';
import '../booking/booking_form_screen.dart';
import '../booking/payment_and_eticket_screen.dart';
import '../review/review_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.destination,
    required this.onDestinationLoaded,
    required this.onBookTicketPressed,
    required this.onExplorePressed,
  });

  final Destination? destination;
  final ValueChanged<Destination> onDestinationLoaded;
  final VoidCallback onBookTicketPressed;
  final VoidCallback onExplorePressed;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _authService = AuthService();
  final _destinationService = DestinationService();
  final _reviewService = ReviewService();
  final _bookingService = BookingService();
  final _guestStore = GuestBookingStore();

  Destination? _destination;
  List<TicketType> _tickets = [];
  ReviewSummary? _reviewSummary;
  Booking? _activeBooking;
  SavedGuestBooking? _savedGuestBooking;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _destination = widget.destination;
    _loadData();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.destination != null && widget.destination != _destination) {
      _destination = widget.destination;
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final dest = _destination ?? await _destinationService.fetchDestination();
      if (dest != null) {
        widget.onDestinationLoaded(dest);
      }

      final results = await Future.wait([
        _destinationService.fetchActiveTickets(destinationId: dest?.id),
        _reviewService.fetchPublishedReviews(destinationId: dest?.id),
        _loadLatestActiveBooking(),
        _guestStore.getSavedBookings(),
      ]);

      final guestList = results[3] as List<SavedGuestBooking>;
      final activeGuest = guestList.where((b) {
        if (b.isExpired) return false;
        final s = b.status;
        return s == BookingStatus.pendingPayment ||
            s == BookingStatus.waitingVerify ||
            s == BookingStatus.confirmed;
      }).firstOrNull;

      if (!mounted) return;
      setState(() {
        _destination = dest;
        _tickets = results[0] as List<TicketType>;
        _reviewSummary = results[1] as ReviewSummary;
        _activeBooking = results[2] as Booking?;
        _savedGuestBooking = activeGuest;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = AppFormatters.formatError(e);
      });
    }
  }

  Future<Booking?> _loadLatestActiveBooking() async {
    if (!_authService.isLoggedIn) return null;
    try {
      final list = await _bookingService.fetchMyBookings();
      return list.where((b) {
        if (b.isExpired) return false;
        return b.status == BookingStatus.pendingPayment ||
            b.status == BookingStatus.waitingVerify ||
            b.status == BookingStatus.confirmed;
      }).firstOrNull;
    } catch (_) {
      return null;
    }
  }

  Future<void> _openMaps() async {
    final url = _destination?.mapsUrl;
    if (url == null || url.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tautan Google Maps belum tersedia.')),
      );
      return;
    }
    await AppFormatters.openExternalUrl(
      context,
      url,
      fallbackMessage: 'Gagal membuka Google Maps.',
    );
  }

  Future<void> _openWhatsApp() async {
    final number = _destination?.whatsappNumber ?? '';
    final name = _destination?.name ?? 'Wisata Desa Puncak Ratu';
    await AppFormatters.openWhatsApp(
      context,
      rawNumber: number,
      message:
          'Halo pengelola $name, saya ingin menanyakan informasi kunjungan wisata.',
    );
  }

  void _openReviews() {
    final dest = _destination;
    if (dest == null) return;
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => ReviewScreen(destination: dest),
          ),
        )
        .then((_) => _loadData());
  }

  Future<void> _openSavedGuestBooking(SavedGuestBooking saved) async {
    try {
      final latest = await _bookingService.checkETicket(
        bookingCode: saved.bookingCode,
        visitorPhone: saved.visitorPhone,
      );
      if (!mounted) return;
      if (latest == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data tiket tidak ditemukan di server.')),
        );
        return;
      }
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (_) => PaymentAndETicketScreen(
                booking: latest,
                destination: _destination,
              ),
            ),
          )
          .then((_) => _loadData());
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppFormatters.formatError(e))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final dest = _destination;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Wisata Desa Puncak Ratu'),
        actions: [
          if (!_authService.isLoggedIn)
            TextButton.icon(
              onPressed: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => LoginScreen(initialDestination: dest),
                  ),
                );
              },
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              icon: const Icon(Icons.login_rounded, size: 18),
              label: const Text('Masuk'),
            ),
          IconButton(
            tooltip: 'Ulasan Pengunjung',
            onPressed: dest == null ? null : _openReviews,
            icon: const Icon(Icons.rate_review_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        child: _isLoading && dest == null
            ? const SkeletonCardList(itemCount: 4, cardHeight: 150)
            : _errorMessage != null && dest == null
                ? ListView(
                    children: [
                      const SizedBox(height: 80),
                      EmptyStateView(
                        icon: Icons.cloud_off_rounded,
                        title: 'Gagal Memuat Data Wisata',
                        subtitle: _errorMessage,
                        actionLabel: 'Coba Lagi',
                        onAction: _loadData,
                      ),
                    ],
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildHeroBanner(dest),
                      const SizedBox(height: 14),
                      if (_activeBooking != null) ...[
                        _buildActiveAuthBookingCard(_activeBooking!),
                        const SizedBox(height: 14),
                      ] else if (_savedGuestBooking != null) ...[
                        _buildActiveGuestBookingCard(_savedGuestBooking!),
                        const SizedBox(height: 14),
                      ],
                      _buildQuickActions(),
                      const SizedBox(height: 16),
                      _buildInfoCard(dest),
                      const SizedBox(height: 16),
                      _buildRatingCard(),
                      const SizedBox(height: 16),
                      _buildTicketPreview(dest),
                      const SizedBox(height: 16),
                      _buildRecentReviewsPreview(),
                      const SizedBox(height: 24),
                    ],
                  ),
      ),
    );
  }

  Widget _buildHeroBanner(Destination? dest) {
    final isOpen = AppFormatters.isWithinOperatingHours();

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F3D14), AppTheme.primaryGreen, AppTheme.secondaryGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -28,
            top: -28,
            child: Container(
              width: 140,
              height: 140,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Positioned(
            right: 24,
            bottom: -36,
            child: Icon(
              Icons.terrain_rounded,
              size: 130,
              color: Colors.white.withValues(alpha: 0.08),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Desa Tebul Barat • Pamekasan',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isOpen
                            ? Colors.lightGreenAccent.withValues(alpha: 0.25)
                            : Colors.orange.withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.circle,
                            size: 8,
                            color: isOpen
                                ? Colors.lightGreenAccent
                                : Colors.orange.shade200,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            isOpen ? 'Buka Sekarang' : 'Tutup (Buka 07.00 WIB)',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  dest?.name ?? 'Wisata Desa Puncak Ratu',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (dest?.tagline != null && dest!.tagline!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    dest.tagline!,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontSize: 14,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: widget.onBookTicketPressed,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: AppTheme.primaryGreen,
                        ),
                        icon: const Icon(Icons.confirmation_number_outlined),
                        label: const Text('Pesan Tiket'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.filledTonal(
                      onPressed: widget.onExplorePressed,
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white.withValues(alpha: 0.22),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(48, 48),
                      ),
                      tooltip: 'Jelajah Fasilitas',
                      icon: const Icon(Icons.explore_outlined),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveAuthBookingCard(Booking booking) {
    return Card(
      color: const Color(0xFFECFDF5),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const CircleAvatar(
          backgroundColor: AppTheme.primaryGreen,
          foregroundColor: Colors.white,
          child: Icon(Icons.qr_code_2_rounded),
        ),
        title: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Pesanan Aktif • ${booking.bookingCode}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            BookingStatusBadge(status: booking.status),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            'Kunjungan ${AppFormatters.formatDate(booking.visitDate)} • Ketuk untuk buka E-Ticket',
          ),
        ),
        onTap: () {
          Navigator.of(context)
              .push(
                MaterialPageRoute(
                  builder: (_) => PaymentAndETicketScreen(
                    booking: booking,
                    destination: _destination,
                  ),
                ),
              )
              .then((_) => _loadData());
        },
      ),
    );
  }

  Widget _buildActiveGuestBookingCard(SavedGuestBooking saved) {
    final status = BookingStatus.fromValue(saved.statusValue);
    return Card(
      color: const Color(0xFFECFDF5),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: const CircleAvatar(
          backgroundColor: AppTheme.primaryGreen,
          foregroundColor: Colors.white,
          child: Icon(Icons.confirmation_number_rounded),
        ),
        title: Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Tiket Terakhir • ${saved.bookingCode}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            BookingStatusBadge(status: status),
          ],
        ),
        subtitle: const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text('Ketuk untuk melihat status terbaru atau unggah bukti bayar.'),
        ),
        onTap: () => _openSavedGuestBooking(saved),
      ),
    );
  }

  Widget _buildQuickActions() {
    return Row(
      children: [
        Expanded(
          child: _ActionTile(
            icon: Icons.map_outlined,
            label: 'Google Maps',
            color: Colors.blue.shade700,
            onTap: _openMaps,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ActionTile(
            icon: Icons.chat_outlined,
            label: 'WhatsApp',
            color: Colors.green.shade700,
            onTap: _openWhatsApp,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ActionTile(
            icon: Icons.star_outline_rounded,
            label: 'Ulasan',
            color: Colors.amber.shade800,
            onTap: _openReviews,
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard(Destination? dest) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tentang Destinasi',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              dest?.description ??
                  'Destinasi alam perbukitan dengan gardu pandang, spot foto, dan sentra kuliner UMKM lokal.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    height: 1.45,
                    color: AppTheme.textMuted,
                  ),
            ),
            const Divider(height: 24),
            _InfoRow(
              icon: Icons.schedule_rounded,
              label: 'Jam Operasional',
              value: dest?.operatingHours ?? 'Setiap Hari, 07.00 - 17.00 WIB',
            ),
            const SizedBox(height: 10),
            _InfoRow(
              icon: Icons.location_on_outlined,
              label: 'Alamat',
              value: dest?.address ??
                  'Desa Tebul Barat, Kec. Pegantenan, Kab. Pamekasan',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRatingCard() {
    final summary = _reviewSummary;
    final avgText =
        summary == null ? '-' : summary.averageRating.toStringAsFixed(1);
    final totalText = summary == null ? '0' : '${summary.totalReviews}';

    return Card(
      child: InkWell(
        onTap: _openReviews,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.star_rounded,
                  size: 30,
                  color: Colors.amber.shade700,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Rating & Ulasan Wisatawan',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$avgText / 5.0 • $totalText ulasan terpublikasi',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: AppTheme.textMuted,
                          ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTicketPreview(Destination? dest) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Harga Tiket Masuk',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            TextButton(
              onPressed: widget.onBookTicketPressed,
              child: const Text('Lihat Semua'),
            ),
          ],
        ),
        if (_tickets.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Belum ada kategori tiket aktif.'),
            ),
          )
        else
          ..._tickets.take(3).map(
                (ticket) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      title: Text(
                        ticket.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: ticket.description != null
                          ? Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                ticket.description!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            )
                          : null,
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            AppFormatters.formatRupiah(ticket.price),
                            style: const TextStyle(
                              color: AppTheme.primaryGreen,
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          const Text(
                            '/ orang',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ),
                      onTap: () async {
                        final allowed = await ensureAuthenticatedForBooking(
                          context,
                          destination: dest,
                        );
                        if (!allowed || !mounted) return;
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => BookingFormScreen(
                              tickets: _tickets,
                              initialTicket: ticket,
                              destination: dest,
                            ),
                          ),
                        );
                        if (mounted) _loadData();
                      },
                    ),
                  ),
                ),
              ),
      ],
    );
  }

  Widget _buildRecentReviewsPreview() {
    final reviews = _reviewSummary?.reviews.take(2).toList() ?? [];
    if (reviews.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Kata Pengunjung',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            TextButton(
              onPressed: _openReviews,
              child: const Text('Semua Ulasan'),
            ),
          ],
        ),
        ...reviews.map(
          (review) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          review.visitorName,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Row(
                          children: List.generate(
                            5,
                            (i) => Icon(
                              i < review.rating
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              size: 15,
                              color: Colors.amber.shade700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (review.comment != null &&
                        review.comment!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        review.comment!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.textMuted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          child: Column(
            children: [
              Icon(icon, color: color, size: 26),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppTheme.primaryGreen),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(value),
            ],
          ),
        ),
      ],
    );
  }
}
