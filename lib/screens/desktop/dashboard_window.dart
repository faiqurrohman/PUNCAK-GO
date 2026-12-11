import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/status_badge.dart';
import '../../models/booking.dart';
import '../../models/destination.dart';
import '../../models/user_profile.dart';
import '../../services/auth_service.dart';
import '../../services/desktop_staff_service.dart';
import '../../services/destination_service.dart';
import 'booking_manager_window.dart';
import 'destination_cms_window.dart';
import 'login_window.dart';
import 'review_moderation_window.dart';

class DashboardWindow extends StatefulWidget {
  const DashboardWindow({super.key, required this.profile});

  final UserProfile profile;

  @override
  State<DashboardWindow> createState() => _DashboardWindowState();
}

class _DashboardWindowState extends State<DashboardWindow> {
  final _authService = AuthService();
  final _staffService = DesktopStaffService();
  final _destinationService = DestinationService();

  int _selectedIndex = 0;
  List<Booking> _bookings = [];
  Destination? _destination;
  bool _isLoading = true;
  RealtimeChannel? _bookingsChannel;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
    _bookingsChannel = _staffService.subscribeBookingsChanges(() {
      _refreshBookings();
    });
  }

  @override
  void dispose() {
    if (_bookingsChannel != null) {
      _staffService.unsubscribeChannel(_bookingsChannel!);
    }
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _staffService.fetchAllBookings(),
        _destinationService.fetchDestination(),
      ]);
      if (!mounted) return;
      setState(() {
        _bookings = results[0] as List<Booking>;
        _destination = results[1] as Destination?;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memuat data dashboard: $e')),
      );
    }
  }

  Future<void> _refreshBookings() async {
    try {
      final list = await _staffService.fetchAllBookings();
      if (!mounted) return;
      setState(() => _bookings = list);
    } catch (_) {}
  }

  Future<void> _logout() async {
    await _authService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginWindow()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isPengelola = widget.profile.isPengelola;
    final stats = _staffService.computeStats(_bookings);

    final destinations = <NavigationRailDestination>[
      const NavigationRailDestination(
        icon: Icon(Icons.dashboard_outlined),
        selectedIcon: Icon(Icons.dashboard_rounded),
        label: Text('Dashboard'),
      ),
      const NavigationRailDestination(
        icon: Icon(Icons.receipt_long_outlined),
        selectedIcon: Icon(Icons.receipt_long_rounded),
        label: Text('Reservasi'),
      ),
      if (isPengelola) ...[
        const NavigationRailDestination(
          icon: Icon(Icons.edit_location_alt_outlined),
          selectedIcon: Icon(Icons.edit_location_alt_rounded),
          label: Text('CMS Wisata'),
        ),
        const NavigationRailDestination(
          icon: Icon(Icons.reviews_outlined),
          selectedIcon: Icon(Icons.reviews_rounded),
          label: Text('Ulasan'),
        ),
      ],
    ];

    final pages = <Widget>[
      _DashboardOverviewView(
        profile: widget.profile,
        stats: stats,
        recentBookings: _bookings.take(8).toList(),
        isLoading: _isLoading,
        onRefresh: _loadInitialData,
        onOpenBookings: () => setState(() => _selectedIndex = 1),
      ),
      BookingManagerWindow(
        profile: widget.profile,
        bookings: _bookings,
        isLoading: _isLoading,
        onRefresh: _refreshBookings,
      ),
      if (isPengelola) ...[
        DestinationCMSWindow(
          profile: widget.profile,
          destination: _destination,
          onDestinationUpdated: (updated) {
            setState(() => _destination = updated);
          },
        ),
        ReviewModerationWindow(
          profile: widget.profile,
          destinationId: _destination?.id,
        ),
      ],
    ];

    final safeIndex = _selectedIndex.clamp(0, pages.length - 1);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Puncak Ratu • Desktop Management'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Chip(
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              side: BorderSide.none,
              avatar: const Icon(
                Icons.badge_outlined,
                color: Colors.white,
                size: 18,
              ),
              label: Text(
                '${widget.profile.fullName} (${isPengelola ? 'Pengelola' : 'Pokdarwis'})',
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Muat Ulang Data',
            onPressed: _loadInitialData,
            icon: const Icon(Icons.refresh_rounded),
          ),
          TextButton.icon(
            onPressed: _logout,
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Keluar'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Row(
        children: [
          NavigationRail(
            extended: MediaQuery.of(context).size.width >= 1080,
            selectedIndex: safeIndex,
            onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
            backgroundColor: Colors.white,
            indicatorColor: AppTheme.primaryGreen.withValues(alpha: 0.14),
            selectedIconTheme:
                const IconThemeData(color: AppTheme.primaryGreen),
            selectedLabelTextStyle: const TextStyle(
              color: AppTheme.primaryGreen,
              fontWeight: FontWeight.w700,
            ),
            destinations: destinations,
          ),
          const VerticalDivider(width: 1),
          Expanded(child: pages[safeIndex]),
        ],
      ),
    );
  }
}

class _DashboardOverviewView extends StatelessWidget {
  const _DashboardOverviewView({
    required this.profile,
    required this.stats,
    required this.recentBookings,
    required this.isLoading,
    required this.onRefresh,
    required this.onOpenBookings,
  });

  final UserProfile profile;
  final DesktopStats stats;
  final List<Booking> recentBookings;
  final bool isLoading;
  final VoidCallback onRefresh;
  final VoidCallback onOpenBookings;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ringkasan Operasional Wisata',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    profile.isPengelola
                        ? 'Akses penuh Pengelola: verifikasi bayar, check-in, CMS wisata, dan moderasi ulasan.'
                        : 'Akses Pokdarwis: pemantauan reservasi real-time dan check-in E-Ticket loket.',
                    style: const TextStyle(color: AppTheme.textMuted),
                  ),
                ],
              ),
              OutlinedButton.icon(
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Refresh'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              ),
            )
          else ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final cardWidth = (constraints.maxWidth - 36) / 4;
                final effectiveWidth = cardWidth < 210
                    ? (constraints.maxWidth - 12) / 2
                    : cardWidth;

                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _StatCard(
                      width: effectiveWidth,
                      title: 'Pesanan Hari Ini',
                      value: '${stats.todayBookingsCount}',
                      icon: Icons.today_rounded,
                      color: Colors.blue.shade700,
                    ),
                    _StatCard(
                      width: effectiveWidth,
                      title: 'Menunggu Verifikasi',
                      value: '${stats.waitingVerifyCount}',
                      icon: Icons.hourglass_top_rounded,
                      color: Colors.orange.shade700,
                    ),
                    _StatCard(
                      width: effectiveWidth,
                      title: 'Pengunjung Terkonfirmasi',
                      value: '${stats.confirmedVisitorsCount} org',
                      icon: Icons.groups_rounded,
                      color: AppTheme.primaryGreen,
                    ),
                    _StatCard(
                      width: effectiveWidth,
                      title: 'Estimasi Pendapatan',
                      value: AppFormatters.formatRupiah(stats.estimatedRevenue),
                      icon: Icons.payments_outlined,
                      color: Colors.teal.shade700,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Reservasi Terbaru',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                TextButton(
                  onPressed: onOpenBookings,
                  child: const Text('Kelola Semua Reservasi'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Card(
              child: recentBookings.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: Text('Belum ada reservasi masuk.')),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: recentBookings.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final b = recentBookings[index];
                        return ListTile(
                          title: Text(
                            '${b.bookingCode} • ${b.visitorName}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${b.ticketTypeName ?? 'Tiket Wisata'} • ${b.quantity} tiket • Kunjungan: ${AppFormatters.formatDate(b.visitDate)}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                AppFormatters.formatRupiah(b.totalAmount),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 12),
                              BookingStatusBadge(status: b.status),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.width,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final double width;
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppTheme.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(icon, color: color, size: 22),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
