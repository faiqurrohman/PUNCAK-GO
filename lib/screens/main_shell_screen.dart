import 'package:flutter/material.dart';
import '../../models/destination.dart';
import '../../services/destination_service.dart';
import 'booking/ticket_list_screen.dart';
import 'explore/explore_screen.dart';
import 'home/home_screen.dart';
import 'ticket/check_ticket_screen.dart';
import 'ticket/profile_screen.dart';

class MainShellScreen extends StatefulWidget {
  const MainShellScreen({super.key, this.initialDestination});

  final Destination? initialDestination;

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  final _destinationService = DestinationService();
  int _selectedIndex = 0;
  Destination? _destination;

  @override
  void initState() {
    super.initState();
    _destination = widget.initialDestination;
    if (_destination == null) {
      _refreshDestination();
    }
  }

  Future<void> _refreshDestination() async {
    try {
      final fetched = await _destinationService.fetchDestination();
      if (mounted && fetched != null) {
        setState(() => _destination = fetched);
      }
    } catch (_) {
      // Di-handle masing-masing tab saat memuat ulang.
    }
  }

  void _goToTab(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
        destination: _destination,
        onDestinationLoaded: (dest) => setState(() => _destination = dest),
        onBookTicketPressed: () => _goToTab(2),
        onExplorePressed: () => _goToTab(1),
      ),
      ExploreScreen(destinationId: _destination?.id),
      TicketListScreen(destination: _destination),
      CheckTicketScreen(destination: _destination),
      ProfileScreen(destination: _destination),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _goToTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded),
            label: 'Jelajah',
          ),
          NavigationDestination(
            icon: Icon(Icons.confirmation_number_outlined),
            selectedIcon: Icon(Icons.confirmation_number_rounded),
            label: 'Tiket',
          ),
          NavigationDestination(
            icon: Icon(Icons.qr_code_scanner_outlined),
            selectedIcon: Icon(Icons.qr_code_scanner_rounded),
            label: 'Cek Tiket',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
