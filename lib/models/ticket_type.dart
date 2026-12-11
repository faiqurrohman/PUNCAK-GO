class TicketType {
  const TicketType({
    required this.id,
    required this.destinationId,
    required this.name,
    this.description,
    required this.price,
    required this.isActive,
  });

  final String id;
  final String destinationId;
  final String name;
  final String? description;
  final double price;
  final bool isActive;

  factory TicketType.fromMap(Map<String, dynamic> map) {
    return TicketType(
      id: map['id'] as String,
      destinationId: map['destination_id'] as String,
      name: map['name'] as String,
      description: map['description'] as String?,
      price: (map['price'] as num).toDouble(),
      isActive: (map['is_active'] as bool?) ?? true,
    );
  }
}
