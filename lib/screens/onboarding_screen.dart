import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../models/destination.dart';
import '../services/guest_booking_store.dart';
import 'auth/login_screen.dart';
import 'main_shell_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.initialDestination});

  final Destination? initialDestination;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  final _guestStore = GuestBookingStore();
  int _pageIndex = 0;

  static const _slides = [
    (
      icon: Icons.landscape_rounded,
      title: 'Jelajahi Pesona Puncak Ratu',
      subtitle:
          'Nikmati panorama bukit sejuk, gardu pandang, spot foto tematik, serta kuliner UMKM khas Desa Tebul Barat, Pamekasan.',
    ),
    (
      icon: Icons.confirmation_number_rounded,
      title: 'Pesan Tiket & Bayar QRIS Praktis',
      subtitle:
          'Pilih kategori tiket favorit, tentukan tanggal kunjungan, dan selesaikan pembayaran QRIS langsung dari ponsel Anda.',
    ),
    (
      icon: Icons.qr_code_2_rounded,
      title: 'E-Ticket Digital Siap Check-In',
      subtitle:
          'Masuk atau daftar akun wisatawan untuk memesan tiket, mengunggah bukti pembayaran, dan menyimpan QR Code E-Ticket Anda.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishToHome() async {
    await _guestStore.markOnboardingSeen();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            MainShellScreen(initialDestination: widget.initialDestination),
      ),
    );
  }

  Future<void> _finishToLogin() async {
    await _guestStore.markOnboardingSeen();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            LoginScreen(initialDestination: widget.initialDestination),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _pageIndex == _slides.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _finishToHome,
                child: const Text('Lewati'),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (idx) => setState(() => _pageIndex = idx),
                itemBuilder: (context, index) {
                  final slide = _slides[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 140,
                          height: 140,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [
                                AppTheme.primaryGreen,
                                AppTheme.secondaryGreen,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(36),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    AppTheme.primaryGreen.withValues(alpha: 0.25),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Icon(
                            slide.icon,
                            size: 72,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 32),
                        Text(
                          slide.title,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          slide.subtitle,
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: AppTheme.textMuted,
                                    height: 1.5,
                                  ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(_slides.length, (i) {
                final active = i == _pageIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: active ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: active
                        ? AppTheme.primaryGreen
                        : Colors.green.shade200,
                    borderRadius: BorderRadius.circular(8),
                  ),
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: isLast
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ElevatedButton(
                          onPressed: _finishToHome,
                          child: const Text('Mulai Jelajah Wisata'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: _finishToLogin,
                          child: const Text('Masuk / Daftar Akun'),
                        ),
                      ],
                    )
                  : ElevatedButton(
                      onPressed: () {
                        _pageController.nextPage(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOut,
                        );
                      },
                      child: const Text('Lanjut'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
