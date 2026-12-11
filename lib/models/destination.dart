class Destination {
  const Destination({
    required this.id,
    required this.name,
    this.tagline,
    this.description,
    this.address,
    this.mapsUrl,
    this.whatsappNumber,
    this.qrisImageUrl,
    this.paymentInstructions,
    this.operatingHours,
  });

  final String id;
  final String name;
  final String? tagline;
  final String? description;
  final String? address;
  final String? mapsUrl;
  final String? whatsappNumber;
  final String? qrisImageUrl;
  final String? paymentInstructions;
  final String? operatingHours;

  factory Destination.fromMap(Map<String, dynamic> map) {
    return Destination(
      id: map['id'] as String,
      name: (map['name'] as String?) ?? 'Wisata Desa Puncak Ratu',
      tagline: map['tagline'] as String?,
      description: map['description'] as String?,
      address: map['address'] as String?,
      mapsUrl: map['maps_url'] as String?,
      whatsappNumber: map['whatsapp_number'] as String?,
      qrisImageUrl: map['qris_image_url'] as String?,
      paymentInstructions: map['payment_instructions'] as String?,
      operatingHours: map['operating_hours'] as String?,
    );
  }
}
