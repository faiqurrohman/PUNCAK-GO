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
    if (id == '33333333-3333-4333-8333-333333333303' ||
        lowerTitle.contains('gazebo kubah') ||
        lowerTitle.contains('gazebo keluarga')) {
      return 'assets/images/gazebo_kubah.jpg';
    }
    if (id == '33333333-3333-4333-8333-333333333304' ||
        lowerTitle.contains('villa segitiga') ||
        lowerTitle.contains('musholla')) {
      return 'assets/images/villa_segitiga.jpg';
    }
    return null;
  }

  factory Facility.fromMap(Map<String, dynamic> map) {
    final id = map['id'] as String;
    final rawTitle = map['title'] as String;
    final rawDescription = map['description'] as String?;

    String resolvedTitle = rawTitle;
    String? resolvedDescription = rawDescription;

    if (id == '33333333-3333-4333-8333-333333333303' &&
        rawTitle == 'Gazebo Keluarga & Area Parkir') {
      resolvedTitle = 'Gazebo Kubah Taman';
      resolvedDescription =
          'Deretan gazebo kubah estetik dengan tirai putih, alas rumput sintetis, dan taman bunga asri untuk bersantai bersama keluarga.';
    } else if (id == '33333333-3333-4333-8333-333333333304' &&
        rawTitle == 'Musholla & Toilet Umum') {
      resolvedTitle = 'Villa Segitiga Puncak Ratu';
      resolvedDescription =
          'Kabin penginapan segitiga bergaya modern lengkap dengan teras dan balkon putih menghadap panorama perbukitan.';
    }

    return Facility(
      id: id,
      destinationId: map['destination_id'] as String,
      title: resolvedTitle,
      category: FacilityCategory.fromValue(map['category'] as String?),
      description: resolvedDescription,
      imageUrl: map['image_url'] as String?,
      isAvailable: (map['is_available'] as bool?) ?? true,
    );
  }
}
