import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/utils/formatters.dart';
import '../models/booking.dart';

class SavedGuestBooking {
  const SavedGuestBooking({
    required this.bookingCode,
    required this.visitorPhone,
    required this.visitorName,
    this.ticketName,
    required this.visitDateIso,
    required this.totalAmount,
    required this.statusValue,
  });

  final String bookingCode;
  final String visitorPhone;
  final String visitorName;
  final String? ticketName;
  final String visitDateIso;
  final double totalAmount;
  final String statusValue;

  BookingStatus get status => BookingStatus.fromValue(statusValue);

  DateTime? get visitDate => DateTime.tryParse(visitDateIso);

  bool get isExpired {
    final date = visitDate;
    if (date == null) return false;
    return AppFormatters.isBookingExpired(date, status);
  }

  Map<String, dynamic> toJson() => {
        'booking_code': bookingCode,
        'visitor_phone': visitorPhone,
        'visitor_name': visitorName,
        'ticket_name': ticketName,
        'visit_date_iso': visitDateIso,
        'total_amount': totalAmount,
        'status_value': statusValue,
      };

  factory SavedGuestBooking.fromJson(Map<String, dynamic> json) {
    return SavedGuestBooking(
      bookingCode: json['booking_code'] as String,
      visitorPhone: json['visitor_phone'] as String,
      visitorName: (json['visitor_name'] as String?) ?? 'Tamu',
      ticketName: json['ticket_name'] as String?,
      visitDateIso: json['visit_date_iso'] as String,
      totalAmount: (json['total_amount'] as num).toDouble(),
      statusValue: (json['status_value'] as String?) ?? 'pending_payment',
    );
  }
}

class GuestBookingStore {
  static const _bookingsKey = 'guest_booking_history_v1';
  static const _onboardingKey = 'seen_onboarding_v1';

  Future<bool> hasSeenOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_onboardingKey) ?? false;
  }

  Future<void> markOnboardingSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onboardingKey, true);
  }

  Future<List<SavedGuestBooking>> getSavedBookings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_bookingsKey);
    if (raw == null || raw.isEmpty) return [];

    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => SavedGuestBooking.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveBooking(Booking booking) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await getSavedBookings();
    final updated = [
      SavedGuestBooking(
        bookingCode: booking.bookingCode,
        visitorPhone: booking.visitorPhone,
        visitorName: booking.visitorName,
        ticketName: booking.ticketTypeName,
        visitDateIso: booking.visitDate.toIso8601String(),
        totalAmount: booking.totalAmount,
        statusValue: booking.status.value,
      ),
      ...current.where((b) => b.bookingCode != booking.bookingCode),
    ].take(15).toList();

    await prefs.setString(
      _bookingsKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> removeBooking(String bookingCode) async {
    final prefs = await SharedPreferences.getInstance();
    final current = await getSavedBookings();
    final updated =
        current.where((b) => b.bookingCode != bookingCode).toList();
    await prefs.setString(
      _bookingsKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> clearAllBookings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_bookingsKey);
  }
}
