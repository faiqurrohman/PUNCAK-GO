class Review {
  const Review({
    required this.id,
    required this.destinationId,
    this.userId,
    this.bookingCode,
    required this.visitorName,
    required this.rating,
    this.comment,
    required this.isPublished,
    required this.createdAt,
  });

  final String id;
  final String destinationId;
  final String? userId;
  final String? bookingCode;
  final String visitorName;
  final int rating;
  final String? comment;
  final bool isPublished;
  final DateTime createdAt;

  factory Review.fromMap(Map<String, dynamic> map) {
    return Review(
      id: map['id'] as String,
      destinationId: map['destination_id'] as String,
      userId: map['user_id'] as String?,
      bookingCode: map['booking_code'] as String?,
      visitorName: map['visitor_name'] as String,
      rating: (map['rating'] as num).toInt(),
      comment: map['comment'] as String?,
      isPublished: (map['is_published'] as bool?) ?? true,
      createdAt: DateTime.parse(map['created_at'].toString()),
    );
  }
}
