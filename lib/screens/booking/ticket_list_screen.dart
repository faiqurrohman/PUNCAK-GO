import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/booking_auth_gate.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/skeleton_loading.dart';
import '../../models/destination.dart';
import '../../models/ticket_type.dart';
import '../../services/auth_service.dart';
import '../../services/destination_service.dart';
import 'booking_form_screen.dart';

class TicketListScreen extends StatefulWidget {
  const TicketListScreen({super.key, this.destination});

  final Destination? destination;

  @override
  State<TicketListScreen> createState() => _TicketListScreenState();
}

class _TicketListScreenState extends State<TicketListScreen> {
  final _destinationService = DestinationService();
  final _authService = AuthService();
  List<TicketType> _tickets = [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  Future<void> _loadTickets() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final list = await _destinationService.fetchActiveTickets(
        destinationId: widget.destination?.id,
      );
      if (!mounted) return;
      setState(() {
        _tickets = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = AppFormatters.formatError(e);
      });
    }
  }

  Future<void> _openBookingForm(TicketType selected) async {
    final allowed = await ensureAuthenticatedForBooking(
      context,
      destination: widget.destination,
    );
    if (!allowed || !mounted) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BookingFormScreen(
          tickets: _tickets,
          initialTicket: selected,
          destination: widget.destination,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pilih Tiket Wisata')),
      body: _isLoading
          ? const SkeletonCardList(itemCount: 3, cardHeight: 150)
          : _error != null
              ? EmptyStateView(
                  icon: Icons.cloud_off_rounded,
                  title: 'Gagal Memuat Tiket',
                  subtitle: _error,
                  actionLabel: 'Coba Lagi',
                  onAction: _loadTickets,
                )
              : _tickets.isEmpty
                  ? const EmptyStateView(
                      icon: Icons.confirmation_number_outlined,
                      title: 'Tiket Belum Tersedia',
                      subtitle:
                          'Saat ini belum ada kategori tiket aktif untuk dipesan.',
                    )
                  : RefreshIndicator(
                      onRefresh: _loadTickets,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.green.shade100),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.info_outline_rounded,
                                  color: AppTheme.primaryGreen,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    _authService.isLoggedIn
                                        ? 'E-Ticket berlaku pada tanggal kunjungan yang dipilih. Tunjukkan kode QR di loket masuk Wisata Desa Puncak Ratu.'
                                        : 'Anda sedang dalam Mode Tamu (hanya lihat harga). Masuk atau daftar akun wisatawan untuk memesan tiket.',
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppTheme.textMuted,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          ..._tickets.map(
                            (ticket) => Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              ticket.name,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            AppFormatters.formatRupiah(
                                              ticket.price,
                                            ),
                                            style: const TextStyle(
                                              color: AppTheme.primaryGreen,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 16,
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (ticket.description != null &&
                                          ticket.description!.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          ticket.description!,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                  color: AppTheme.textMuted),
                                        ),
                                      ],
                                      const SizedBox(height: 14),
                                      ElevatedButton.icon(
                                        onPressed: () =>
                                            _openBookingForm(ticket),
                                        icon: const Icon(
                                            Icons.shopping_bag_outlined),
                                        label: const Text('Pesan Tiket Ini'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
    );
  }
}
