import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/utils/formatters.dart';
import '../models/booking.dart';
import '../models/ticket_type.dart';
import 'guest_booking_store.dart';
import 'supabase_service.dart';

class BookingService {
  SupabaseClient get _client => SupabaseService.client;
  final _guestStore = GuestBookingStore();

  Future<Booking> createBooking({
    required TicketType ticketType,
    required String visitorName,
    required String visitorPhone,
    required DateTime visitDate,
    required int quantity,
    String paymentMethod = 'QRIS',
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException(
        'Silakan masuk atau daftar akun terlebih dahulu untuk memesan tiket.',
      );
    }

    final normalizedPhone = AppFormatters.normalizePhoneForStorage(visitorPhone);
    final res = await _client
        .from('bookings')
        .insert({
          'booking_code': '',
          'user_id': user.id,
          'ticket_type_id': ticketType.id,
          'visitor_name': visitorName.trim(),
          'visitor_phone': normalizedPhone,
          'visit_date': AppFormatters.formatApiDate(visitDate),
          'quantity': quantity,
          'unit_price': ticketType.price,
          'total_amount': ticketType.price * quantity,
          'payment_method': paymentMethod,
          'status': 'pending_payment',
        })
        .select('*, ticket_types(name)')
        .single();

    final created = Booking.fromMap(res);

    try {
      await _guestStore.saveBooking(created);
    } catch (_) {}

    return created;
  }

  Future<Booking> uploadAndAttachPaymentProof({
    required Booking booking,
    required XFile imageFile,
  }) async {
    final bytes = await imageFile.readAsBytes();
    final rawName = imageFile.name;
    final ext = rawName.contains('.')
        ? rawName.split('.').last.toLowerCase()
        : 'jpg';
    final contentType = switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => 'image/jpeg',
    };

    final objectPath =
        'bookings/${booking.bookingCode}_${DateTime.now().millisecondsSinceEpoch}.$ext';

    await _client.storage.from('payment-proofs').uploadBinary(
          objectPath,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );

    final res = await _client.rpc(
      'attach_payment_proof',
      params: {
        'p_booking_code': booking.bookingCode,
        'p_visitor_phone': booking.visitorPhone,
        'p_payment_proof_url': objectPath,
      },
    );

    final updated = Booking.fromMap(Map<String, dynamic>.from(res as Map))
        .copyWith(ticketTypeName: booking.ticketTypeName);

    try {
      await _guestStore.saveBooking(updated);
    } catch (_) {}

    return updated;
  }

  Future<Booking?> checkETicket({
    required String bookingCode,
    required String visitorPhone,
  }) async {
    final code = bookingCode.trim().toUpperCase();
    final normalizedPhone = AppFormatters.normalizePhoneForStorage(visitorPhone);

    List<dynamic> list = await _client.rpc(
      'check_eticket',
      params: {
        'p_booking_code': code,
        'p_visitor_phone': normalizedPhone,
      },
    ) as List<dynamic>;

    // Fallback jika ada pesanan lama yang tersimpan dengan format nomor non-normalisasi
    if (list.isEmpty && visitorPhone.trim() != normalizedPhone) {
      list = await _client.rpc(
        'check_eticket',
        params: {
          'p_booking_code': code,
          'p_visitor_phone': visitorPhone.trim(),
        },
      ) as List<dynamic>;
    }

    if (list.isEmpty) return null;

    var booking = Booking.fromMap(Map<String, dynamic>.from(list.first as Map));
    final ticketData = await _client
        .from('ticket_types')
        .select('name')
        .eq('id', booking.ticketTypeId)
        .maybeSingle();

    if (ticketData != null) {
      booking = booking.copyWith(ticketTypeName: ticketData['name'] as String?);
    }

    try {
      await _guestStore.saveBooking(booking);
    } catch (_) {}

    return booking;
  }

  Future<List<Booking>> fetchMyBookings() async {
    final user = _client.auth.currentUser;
    if (user == null) return [];

    final data = await _client
        .from('bookings')
        .select('*, ticket_types(name)')
        .eq('user_id', user.id)
        .order('created_at', ascending: false);

    return (data as List<dynamic>)
        .map((e) => Booking.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<Booking> cancelBooking(Booking booking) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException(
        'Silakan masuk terlebih dahulu untuk membatalkan pesanan.',
      );
    }

    final res = await _client
        .from('bookings')
        .update({'status': BookingStatus.cancelled.value})
        .eq('id', booking.id)
        .eq('user_id', user.id)
        .eq('status', BookingStatus.pendingPayment.value)
        .select('*, ticket_types(name)')
        .maybeSingle();

    if (res == null) {
      throw const PostgrestException(
        message:
            'Pesanan tidak dapat dibatalkan (pastikan status masih Menunggu Pembayaran dan kebijakan RLS pembatalan aktif di Supabase).',
      );
    }

    final updated = Booking.fromMap(res);
    try {
      await _guestStore.saveBooking(updated);
    } catch (_) {}
    return updated;
  }

  Future<String?> getPaymentProofSignedUrl(String? pathOrUrl) async {
    if (pathOrUrl == null || pathOrUrl.isEmpty) return null;
    if (pathOrUrl.startsWith('http')) return pathOrUrl;
    if (_client.auth.currentUser == null) return null;

    try {
      return await _client.storage
          .from('payment-proofs')
          .createSignedUrl(pathOrUrl, 3600);
    } catch (_) {
      return null;
    }
  }
}
