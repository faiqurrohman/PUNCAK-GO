enum UserRole {
  wisatawan('wisatawan'),
  pengelola('pengelola'),
  pokdarwis('pokdarwis');

  const UserRole(this.value);

  final String value;

  static UserRole fromValue(String? raw) {
    return UserRole.values.firstWhere(
      (e) => e.value == raw,
      orElse: () => UserRole.wisatawan,
    );
  }
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.fullName,
    required this.email,
    this.phone,
    required this.role,
    required this.createdAt,
  });

  final String id;
  final String fullName;
  final String email;
  final String? phone;
  final UserRole role;
  final DateTime createdAt;

  bool get isDesktopStaff =>
      role == UserRole.pengelola || role == UserRole.pokdarwis;

  bool get isPengelola => role == UserRole.pengelola;

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      id: map['id'] as String,
      fullName: (map['full_name'] as String?) ?? 'Wisatawan',
      email: (map['email'] as String?) ?? '',
      phone: map['phone'] as String?,
      role: UserRole.fromValue(map['role'] as String?),
      createdAt: DateTime.parse(map['created_at'].toString()),
    );
  }
}
