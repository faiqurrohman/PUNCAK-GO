import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:puncak_ratu/core/utils/formatters.dart';
import 'package:puncak_ratu/main.dart';
import 'package:puncak_ratu/models/booking.dart';
import 'package:puncak_ratu/models/facility.dart';
import 'package:puncak_ratu/models/user_profile.dart';
import 'package:puncak_ratu/screens/auth/login_screen.dart';
import 'package:puncak_ratu/screens/desktop/booking_manager_window.dart';
import 'package:puncak_ratu/screens/ticket/check_ticket_screen.dart';
import 'package:puncak_ratu/services/guest_booking_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('AppFormatters formats Rupiah, phone normalization, and initials', () {
    expect(AppFormatters.formatRupiah(15000), 'Rp 15.000');
    expect(AppFormatters.formatRupiah(200000), 'Rp 200.000');
    expect(
      AppFormatters.normalizeWhatsappNumber('0812-3456-7890'),
      '6281234567890',
    );
    expect(
      AppFormatters.normalizePhoneForStorage('+62 812-3456-7890'),
      '081234567890',
    );
    expect(
      AppFormatters.normalizePhoneForStorage('81234567890'),
      '081234567890',
    );
    expect(AppFormatters.initialsFromName('Abdullah Rahman'), 'AR');
    expect(AppFormatters.initialsFromName('Rina'), 'RI');
  });

  test('AppFormatters formats errors cleanly for AuthException and SocketException', () {
    const authErr = AuthException('Invalid login credentials', statusCode: '400');
    const socketErr = SocketException('Failed host lookup: example.supabase.co');
    const postgrestErr = PostgrestException(message: 'permission denied', code: '42501');

    expect(AppFormatters.formatError(authErr), contains('Invalid login credentials'));
    expect(AppFormatters.formatError(socketErr), contains('SocketException'));
    expect(AppFormatters.formatError(socketErr), contains('Failed host lookup'));
    expect(AppFormatters.formatError(postgrestErr), contains('42501'));
  });

  test('GuestBookingStore persists and retrieves recent guest bookings', () async {
    SharedPreferences.setMockInitialValues({});
    final store = GuestBookingStore();
    final now = DateTime(2026, 12, 7);

    await store.saveBooking(
      Booking(
        id: 'id-1',
        bookingCode: 'PR-20261207-AB12',
        ticketTypeId: 't-1',
        ticketTypeName: 'Tiket Masuk Reguler',
        visitorName: 'Tamu Uji',
        visitorPhone: '081234567890',
        visitDate: now,
        quantity: 2,
        unitPrice: 10000,
        totalAmount: 20000,
        paymentMethod: 'QRIS',
        status: BookingStatus.pendingPayment,
        createdAt: now,
      ),
    );

    final list = await store.getSavedBookings();
    expect(list.length, 1);
    expect(list.first.bookingCode, 'PR-20261207-AB12');
    expect(list.first.visitorPhone, '081234567890');

    await store.removeBooking('PR-20261207-AB12');
    expect(await store.getSavedBookings(), isEmpty);

    await store.saveBooking(
      Booking(
        id: 'id-2',
        bookingCode: 'PR-20261207-CD34',
        ticketTypeId: 't-1',
        visitorName: 'Tamu 2',
        visitorPhone: '081234567890',
        visitDate: now,
        quantity: 1,
        unitPrice: 10000,
        totalAmount: 10000,
        paymentMethod: 'QRIS',
        status: BookingStatus.confirmed,
        createdAt: now,
      ),
    );
    await store.clearAllBookings();
    expect(await store.getSavedBookings(), isEmpty);
  });

  test('AppFormatters.isBookingExpired detects past-due unpaid bookings', () {
    final today = DateTime(2026, 12, 12);
    expect(
      AppFormatters.isBookingExpired(
        DateTime(2026, 12, 7),
        BookingStatus.pendingPayment,
        today: today,
      ),
      isTrue,
    );
    expect(
      AppFormatters.isBookingExpired(
        DateTime(2026, 12, 12),
        BookingStatus.pendingPayment,
        today: today,
      ),
      isFalse,
    );
    expect(
      AppFormatters.isBookingExpired(
        DateTime(2026, 12, 7),
        BookingStatus.confirmed,
        today: today,
      ),
      isFalse,
    );
  });

  testWidgets('Bundled .env asset loads SUPABASE_URL and SUPABASE_ANON_KEY',
      (WidgetTester tester) async {
    await dotenv.load(fileName: '.env');
    expect(dotenv.env['SUPABASE_URL']?.trim(), isNotEmpty);
    expect(dotenv.env['SUPABASE_ANON_KEY']?.trim(), isNotEmpty);
  });

  test('BookingStatus parses database enum strings', () {
    expect(
      BookingStatus.fromValue('pending_payment'),
      BookingStatus.pendingPayment,
    );
    expect(
      BookingStatus.fromValue('waiting_verify'),
      BookingStatus.waitingVerify,
    );
    expect(BookingStatus.fromValue('confirmed'), BookingStatus.confirmed);
    expect(BookingStatus.fromValue('visited'), BookingStatus.visited);
  });

  test('UserProfile enforces desktop staff role permissions', () {
    final now = DateTime(2026, 12, 6);
    final wisatawan = UserProfile(
      id: '1',
      fullName: 'Tamu',
      email: 'tamu@example.com',
      role: UserRole.wisatawan,
      createdAt: now,
    );
    final pokdarwis = UserProfile(
      id: '2',
      fullName: 'Pokdarwis',
      email: 'pokdarwis@puncakratu.id',
      role: UserRole.pokdarwis,
      createdAt: now,
    );
    final pengelola = UserProfile(
      id: '3',
      fullName: 'Pengelola',
      email: 'pengelola@puncakratu.id',
      role: UserRole.pengelola,
      createdAt: now,
    );

    expect(wisatawan.isDesktopStaff, isFalse);
    expect(wisatawan.isPengelola, isFalse);

    expect(pokdarwis.isDesktopStaff, isTrue);
    expect(pokdarwis.isPengelola, isFalse);

    expect(pengelola.isDesktopStaff, isTrue);
    expect(pengelola.isPengelola, isTrue);
  });

  testWidgets('BookingManagerWindow hides payment verification for pokdarwis',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime(2026, 12, 6);
    final bookings = [
      Booking(
        id: 'b1',
        bookingCode: 'PR-20261206-AA11',
        ticketTypeId: 't1',
        ticketTypeName: 'Tiket Masuk Reguler',
        visitorName: 'Budi',
        visitorPhone: '08123456789',
        visitDate: now,
        quantity: 2,
        unitPrice: 10000,
        totalAmount: 20000,
        paymentMethod: 'QRIS',
        status: BookingStatus.waitingVerify,
        createdAt: now,
      ),
      Booking(
        id: 'b2',
        bookingCode: 'PR-20261206-BB22',
        ticketTypeId: 't1',
        ticketTypeName: 'Tiket Masuk Reguler',
        visitorName: 'Siti',
        visitorPhone: '08129876543',
        visitDate: now,
        quantity: 1,
        unitPrice: 10000,
        totalAmount: 10000,
        paymentMethod: 'QRIS',
        status: BookingStatus.confirmed,
        createdAt: now,
      ),
    ];

    final pokdarwis = UserProfile(
      id: '2',
      fullName: 'Petugas Pokdarwis',
      email: 'pokdarwis@puncakratu.id',
      role: UserRole.pokdarwis,
      createdAt: now,
    );

    await tester.pumpWidget(
      PuncakRatuApp(
        home: Scaffold(
          body: BookingManagerWindow(
            profile: pokdarwis,
            bookings: bookings,
            isLoading: false,
            onRefresh: () async {},
          ),
        ),
      ),
    );

    expect(find.text('Verifikasi'), findsNothing);
    expect(find.text('Tolak'), findsNothing);
    expect(find.text('Check-In'), findsOneWidget);
  });

  testWidgets('BookingManagerWindow shows payment verification for pengelola',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final now = DateTime(2026, 12, 6);
    final bookings = [
      Booking(
        id: 'b1',
        bookingCode: 'PR-20261206-AA11',
        ticketTypeId: 't1',
        ticketTypeName: 'Tiket Masuk Reguler',
        visitorName: 'Budi',
        visitorPhone: '08123456789',
        visitDate: now,
        quantity: 2,
        unitPrice: 10000,
        totalAmount: 20000,
        paymentMethod: 'QRIS',
        status: BookingStatus.waitingVerify,
        createdAt: now,
      ),
    ];

    final pengelola = UserProfile(
      id: '3',
      fullName: 'Admin Pengelola',
      email: 'pengelola@puncakratu.id',
      role: UserRole.pengelola,
      createdAt: now,
    );

    await tester.pumpWidget(
      PuncakRatuApp(
        home: Scaffold(
          body: BookingManagerWindow(
            profile: pengelola,
            bookings: bookings,
            isLoading: false,
            onRefresh: () async {},
          ),
        ),
      ),
    );

    expect(find.text('Verifikasi'), findsOneWidget);
    expect(find.text('Tolak'), findsOneWidget);
  });

  testWidgets('LoginScreen shows guest browse button only in standalone mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const PuncakRatuApp(
        home: LoginScreen(),
      ),
    );
    expect(find.text('Jelajahi sebagai Tamu'), findsOneWidget);

    await tester.pumpWidget(
      const PuncakRatuApp(
        home: LoginScreen(returnResultOnAuth: true),
      ),
    );
    expect(find.text('Jelajahi sebagai Tamu'), findsNothing);
    expect(find.text('Masuk untuk Memesan'), findsOneWidget);
  });

  testWidgets('CheckTicketScreen renders saved bookings without overflow on narrow screens',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final store = GuestBookingStore();
    final today = DateTime.now();
    final past = DateTime(2026, 12, 7);
    await store.saveBooking(
      Booking(
        id: 'id-overflow-test',
        bookingCode: 'PR-20261207-09E1',
        ticketTypeId: 't-1',
        ticketTypeName: 'Tiket Masuk Anak',
        visitorName: 'Tamu',
        visitorPhone: '081234567890',
        visitDate: today,
        quantity: 1,
        unitPrice: 5000,
        totalAmount: 5000,
        paymentMethod: 'QRIS',
        status: BookingStatus.pendingPayment,
        createdAt: today,
      ),
    );
    await store.saveBooking(
      Booking(
        id: 'id-expired-test',
        bookingCode: 'PR-20261207-8C20',
        ticketTypeId: 't-2',
        ticketTypeName: 'Paket Tiket + Spot Foto',
        visitorName: 'Pokdarwis',
        visitorPhone: '081234567890',
        visitDate: past,
        quantity: 1,
        unitPrice: 20000,
        totalAmount: 20000,
        paymentMethod: 'QRIS',
        status: BookingStatus.pendingPayment,
        createdAt: past,
      ),
    );

    await tester.pumpWidget(
      const PuncakRatuApp(
        home: CheckTicketScreen(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PR-20261207-09E1'), findsOneWidget);
    expect(find.text('Menunggu Pembayaran'), findsOneWidget);
    expect(find.text('PR-20261207-8C20'), findsOneWidget);
    expect(find.text('Kedaluwarsa'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('PR-20261207-8C20'), findsNothing);
  });

  testWidgets('Facility resolves and loads bundled Gardu Pandang and Spot Foto assets',
      (WidgetTester tester) async {
    const gardu = Facility(
      id: '33333333-3333-4333-8333-333333333301',
      destinationId: 'd1',
      title: 'Gardu Pandang Puncak Ratu',
      category: FacilityCategory.dayaTarik,
      imageUrl: null,
      isAvailable: true,
    );
    const spotFoto = Facility(
      id: '33333333-3333-4333-8333-333333333302',
      destinationId: 'd1',
      title: 'Spot Foto Tematik Bukit',
      category: FacilityCategory.dayaTarik,
      imageUrl: null,
      isAvailable: true,
    );

    expect(gardu.resolvedAssetPath, 'assets/images/gardu_pandang.jpg');
    expect(spotFoto.resolvedAssetPath, 'assets/images/spot_foto.jpg');

    final garduBytes = await rootBundle.load('assets/images/gardu_pandang.jpg');
    final spotBytes = await rootBundle.load('assets/images/spot_foto.jpg');
    final gazeboBytes = await rootBundle.load('assets/images/gazebo_kubah.jpg');
    final villaBytes = await rootBundle.load('assets/images/villa_segitiga.jpg');
    expect(garduBytes.lengthInBytes, greaterThan(0));
    expect(spotBytes.lengthInBytes, greaterThan(0));
    expect(gazeboBytes.lengthInBytes, greaterThan(0));
    expect(villaBytes.lengthInBytes, greaterThan(0));

    final mappedGazebo = Facility.fromMap({
      'id': '33333333-3333-4333-8333-333333333303',
      'destination_id': 'd1',
      'title': 'Gazebo Keluarga & Area Parkir',
      'category': 'fasilitas',
      'description': 'lama',
      'image_url': null,
      'is_available': true,
    });
    final mappedVilla = Facility.fromMap({
      'id': '33333333-3333-4333-8333-333333333304',
      'destination_id': 'd1',
      'title': 'Musholla & Toilet Umum',
      'category': 'fasilitas',
      'description': 'lama',
      'image_url': null,
      'is_available': true,
    });
    expect(mappedGazebo.title, 'Gazebo Kubah Taman');
    expect(mappedGazebo.resolvedAssetPath, 'assets/images/gazebo_kubah.jpg');
    expect(mappedVilla.title, 'Villa Segitiga Puncak Ratu');
    expect(mappedVilla.resolvedAssetPath, 'assets/images/villa_segitiga.jpg');
  });
}
