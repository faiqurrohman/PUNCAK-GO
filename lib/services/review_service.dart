import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/review.dart';
import 'supabase_service.dart';

class ReviewSummary {
  const ReviewSummary({
    required this.averageRating,
    required this.totalReviews,
    required this.reviews,
  });

  final double averageRating;
  final int totalReviews;
  final List<Review> reviews;
}

class ReviewService {
  SupabaseClient get _client => SupabaseService.client;

  Future<ReviewSummary> fetchPublishedReviews({String? destinationId}) async {
    var query = _client
        .from('reviews')
        .select()
        .eq('is_published', true);

    if (destinationId != null) {
      query = query.eq('destination_id', destinationId);
    }

    final data = await query.order('created_at', ascending: false);
    final reviews = (data as List<dynamic>)
        .map((e) => Review.fromMap(e as Map<String, dynamic>))
        .toList();

    final avg = reviews.isEmpty
        ? 0.0
        : reviews.fold<int>(0, (sum, r) => sum + r.rating) / reviews.length;

    return ReviewSummary(
      averageRating: avg,
      totalReviews: reviews.length,
      reviews: reviews,
    );
  }

  Future<List<Review>> fetchMyReviews() async {
    final user = _client.auth.currentUser;
    if (user == null) return [];

    final data = await _client
        .from('reviews')
        .select()
        .eq('user_id', user.id)
        .order('created_at', ascending: false);

    return (data as List<dynamic>)
        .map((e) => Review.fromMap(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> submitReview({
    required String destinationId,
    required String visitorName,
    required int rating,
    String? comment,
    String? bookingCode,
  }) async {
    final user = _client.auth.currentUser;
    await _client.from('reviews').insert({
      'destination_id': destinationId,
      if (user != null) 'user_id': user.id,
      if (bookingCode != null && bookingCode.trim().isNotEmpty)
        'booking_code': bookingCode.trim().toUpperCase(),
      'visitor_name': visitorName.trim(),
      'rating': rating,
      if (comment != null && comment.trim().isNotEmpty)
        'comment': comment.trim(),
    });
  }
}
