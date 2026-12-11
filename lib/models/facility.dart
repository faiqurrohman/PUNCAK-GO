enum FacilityCategory {
  dayaTarik('daya_tarik', 'Daya Tarik'),
  fasilitas('fasilitas', 'Fasilitas'),
  kulinerUmkm('kuliner_umkm', 'Kuliner & UMKM');

  const FacilityCategory(this.value, this.label);

  final String value;
  final String label;

  static FacilityCategory fromValue(String? raw) {
    return FacilityCategory.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => FacilityCategory.dayaTarik,
    );
  }
}

class Facility {
  const Facility({
    required this.id,
    required this.destinationId,
    required this.title,
    required this.category,
    this.description,
    this.imageUrl,
    required this.isAvailable,
  });

  final String id;
  final String destinationId;
  final String title;
  final FacilityCategory category;
  final String? description;
  final String? imageUrl;
  final bool isAvailable;

  factory Facility.fromMap(Map<String, dynamic> map) {
    return Facility(
      id: map['id'] as String,
      destinationId: map['destination_id'] as String,
      title: map['title'] as String,
      category: FacilityCategory.fromValue(map['category'] as String?),
      description: map['description'] as String?,
      imageUrl: map['image_url'] as String?,
      isAvailable: (map['is_available'] as bool?) ?? true,
    );
  }
}
