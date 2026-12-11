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

  String? get resolvedAssetPath {
    final trimmed = imageUrl?.trim();
    if (trimmed != null && trimmed.startsWith('assets/')) {
      return trimmed;
    }
    if (trimmed != null && trimmed.isNotEmpty) {
      return null;
    }
    final lowerTitle = title.toLowerCase();
    if (id == '33333333-3333-4333-8333-333333333301' ||
        lowerTitle.contains('gardu pandang')) {
      return 'assets/images/gardu_pandang.jpg';
    }
    if (id == '33333333-3333-4333-8333-333333333302' ||
        lowerTitle.contains('spot foto')) {
      return 'assets/images/spot_foto.jpg';
    }
    return null;
  }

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
