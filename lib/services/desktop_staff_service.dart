import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/booking.dart';
import '../models/destination.dart';
import '../models/facility.dart';
import '../models/review.dart';
import '../models/ticket_type.dart';
import 'supabase_service.dart';

class DesktopStats {
  const DesktopStats({
    required this.todayBookingsCount,
    required this.waitingVerifyCount,
    required this.confirmedVisitorsCount,
    required this.estimatedRevenue,
  });

  final int todayBookingsCount;
  final int waitingVerifyCount;
  final int confirmedVisitorsCount;
  final double estimatedRevenue;
}

class DesktopStaffService {
  SupabaseClient get _client => SupabaseService.client;

  Future<List<Booking>> fetchAllBookings() async {
    final data = await _client
        .from('bookings')
        .select('*, ticket_types(name)')
        .order('created_at', ascending: false);

    return (data as List<dynamic>)
        .map((e) => Booking.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  DesktopStats computeStats(List<Booking> bookings) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    int todayCount = 0;
    int waitingCount = 0;
    int confirmedVisitors = 0;
    double revenue = 0;

    for (final b in bookings) {
      final createdLocal = b.createdAt.toLocal();
      final createdDay =
          DateTime(createdLocal.year, createdLocal.month, createdLocal.day);
      if (createdDay == today) {
        todayCount++;
      }

      if (b.status == BookingStatus.waitingVerify) {
        waitingCount++;
      }

      if (b.status == BookingStatus.confirmed ||
          b.status == BookingStatus.visited) {
        confirmedVisitors += b.quantity;
        revenue += b.totalAmount;
      }
    }

    return DesktopStats(
      todayBookingsCount: todayCount,
      waitingVerifyCount: waitingCount,
      confirmedVisitorsCount: confirmedVisitors,
      estimatedRevenue: revenue,
    );
  }

  RealtimeChannel subscribeBookingsChanges(void Function() onChanged) {
    return _client
        .channel('desktop-bookings-realtime')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'bookings',
          callback: (_) => onChanged(),
        )
        .subscribe();
  }

  Future<void> unsubscribeChannel(RealtimeChannel channel) async {
    await _client.removeChannel(channel);
  }

  Future<void> updateBookingStatus({
    required String bookingId,
    required BookingStatus newStatus,
    String? verifiedBy,
  }) async {
    final payload = <String, dynamic>{
      'status': newStatus.value,
      'verified_by': ?verifiedBy,
    };

    await _client.from('bookings').update(payload).eq('id', bookingId);
  }

  Future<String?> getPaymentProofSignedUrl(String? pathOrUrl) async {
    if (pathOrUrl == null || pathOrUrl.isEmpty) return null;
    if (pathOrUrl.startsWith('http')) return pathOrUrl;

    return _client.storage
        .from('payment-proofs')
        .createSignedUrl(pathOrUrl, 3600);
  }

  Future<String> uploadPublicAsset({
    required XFile file,
    required String folder,
  }) async {
    final bytes = await file.readAsBytes();
    final ext = file.name.contains('.')
        ? file.name.split('.').last.toLowerCase()
        : 'png';
    final contentType = switch (ext) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      _ => 'image/png',
    };

    final objectPath =
        '$folder/${DateTime.now().millisecondsSinceEpoch}.$ext';

    await _client.storage.from('public-assets').uploadBinary(
          objectPath,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );

    return _client.storage.from('public-assets').getPublicUrl(objectPath);
  }

  Future<Destination?> updateDestination({
    required String destinationId,
    required String name,
    required String tagline,
    required String description,
    required String address,
    required String operatingHours,
    required String mapsUrl,
    required String whatsappNumber,
    required String paymentInstructions,
    String? qrisImageUrl,
  }) async {
    final data = await _client
        .from('destinations')
        .update({
          'name': name.trim(),
          'tagline': tagline.trim(),
          'description': description.trim(),
          'address': address.trim(),
          'operating_hours': operatingHours.trim(),
          'maps_url': mapsUrl.trim(),
          'whatsapp_number': whatsappNumber.trim(),
          'payment_instructions': paymentInstructions.trim(),
          'qris_image_url': ?qrisImageUrl,
        })
        .eq('id', destinationId)
        .select()
        .single();

    return Destination.fromMap(data);
  }

  Future<List<TicketType>> fetchAllTickets(String destinationId) async {
    final data = await _client
        .from('ticket_types')
        .select()
        .eq('destination_id', destinationId)
        .order('price', ascending: true);

    return (data as List<dynamic>)
        .map((e) => TicketType.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> upsertTicketType({
    String? id,
    required String destinationId,
    required String name,
    required String description,
    required double price,
    required bool isActive,
  }) async {
    final payload = {
      'destination_id': destinationId,
      'name': name.trim(),
      'description': description.trim(),
      'price': price,
      'is_active': isActive,
    };

    if (id == null) {
      await _client.from('ticket_types').insert(payload);
    } else {
      await _client.from('ticket_types').update(payload).eq('id', id);
    }
  }

  Future<void> deleteTicketType(String id) async {
    await _client.from('ticket_types').delete().eq('id', id);
  }

  Future<List<Facility>> fetchAllFacilities(String destinationId) async {
    final data = await _client
        .from('facilities')
        .select()
        .eq('destination_id', destinationId)
        .order('title', ascending: true);

    return (data as List<dynamic>)
        .map((e) => Facility.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> upsertFacility({
    String? id,
    required String destinationId,
    required String title,
    required FacilityCategory category,
    required String description,
    String? imageUrl,
    required bool isAvailable,
  }) async {
    final payload = {
      'destination_id': destinationId,
      'title': title.trim(),
      'category': category.value,
      'description': description.trim(),
      'image_url': ?imageUrl,
      'is_available': isAvailable,
    };

    if (id == null) {
      await _client.from('facilities').insert(payload);
    } else {
      await _client.from('facilities').update(payload).eq('id', id);
    }
  }

  Future<void> deleteFacility(String id) async {
    await _client.from('facilities').delete().eq('id', id);
  }

  Future<List<Review>> fetchAllReviews(String? destinationId) async {
    var query = _client.from('reviews').select();
    if (destinationId != null) {
      query = query.eq('destination_id', destinationId);
    }
    final data = await query.order('created_at', ascending: false);

    return (data as List<dynamic>)
        .map((e) => Review.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> setReviewPublished({
    required String reviewId,
    required bool isPublished,
  }) async {
    await _client
        .from('reviews')
        .update({'is_published': isPublished})
        .eq('id', reviewId);
  }
}
