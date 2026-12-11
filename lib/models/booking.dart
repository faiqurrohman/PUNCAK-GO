import '../core/utils/formatters.dart';

enum BookingStatus {
  pendingPayment('pending_payment'),
  waitingVerify('waiting_verify'),
  confirmed('confirmed'),
  visited('visited'),
  cancelled('cancelled');

  const BookingStatus(this.value);

  final String value;

  static BookingStatus fromValue(String? raw) {
    return BookingStatus.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => BookingStatus.pendingPayment,
    );
  }
}

class Booking {
  const Booking({
    required this.id,
    required this.bookingCode,
    this.userId,
    required this.ticketTypeId,
    this.ticketTypeName,
    required this.visitorName,
    required this.visitorPhone,
    required this.visitDate,
    required this.quantity,
    required this.unitPrice,
    required this.totalAmount,
    required this.paymentMethod,
    this.paymentProofUrl,
    required this.status,
    this.verifiedBy,
    required this.createdAt,
  });

  final String id;
  final String bookingCode;
  final String? userId;
  final String ticketTypeId;
  final String? ticketTypeName;
  final String visitorName;
  final String visitorPhone;
  final DateTime visitDate;
  final int quantity;
  final double unitPrice;
  final double totalAmount;
  final String paymentMethod;
  final String? paymentProofUrl;
  final BookingStatus status;
  final String? verifiedBy;
  final DateTime createdAt;

  bool get isExpired => AppFormatters.isBookingExpired(visitDate, status);

  Booking copyWith({
    String? ticketTypeName,
    String? paymentProofUrl,
    BookingStatus? status,
  }) {
    return Booking(
      id: id,
      bookingCode: bookingCode,
      userId: userId,
      ticketTypeId: ticketTypeId,
      ticketTypeName: ticketTypeName ?? this.ticketTypeName,
      visitorName: visitorName,
      visitorPhone: visitorPhone,
      visitDate: visitDate,
      quantity: quantity,
      unitPrice: unitPrice,
      totalAmount: totalAmount,
      paymentMethod: paymentMethod,
      paymentProofUrl: paymentProofUrl ?? this.paymentProofUrl,
      status: status ?? this.status,
      verifiedBy: verifiedBy,
      createdAt: createdAt,
    );
  }

  factory Booking.fromMap(Map<String, dynamic> map) {
    final nestedTicket = map['ticket_types'];
    String? ticketName;
    if (nestedTicket is Map<String, dynamic>) {
      ticketName = nestedTicket['name'] as String?;
    }

    return Booking(
      id: map['id'] as String,
      bookingCode: map['booking_code'] as String,
      userId: map['user_id'] as String?,
      ticketTypeId: map['ticket_type_id'] as String,
      ticketTypeName: ticketName,
      visitorName: map['visitor_name'] as String,
      visitorPhone: map['visitor_phone'] as String,
      visitDate: DateTime.parse(map['visit_date'].toString()),
      quantity: (map['quantity'] as num).toInt(),
      unitPrice: (map['unit_price'] as num).toDouble(),
      totalAmount: (map['total_amount'] as num).toDouble(),
      paymentMethod: (map['payment_method'] as String?) ?? 'QRIS',
      paymentProofUrl: map['payment_proof_url'] as String?,
      status: BookingStatus.fromValue(map['status'] as String?),
      verifiedBy: map['verified_by'] as String?,
      createdAt: DateTime.parse(map['created_at'].toString()),
    );
  }
}
