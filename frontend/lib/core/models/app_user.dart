/// Typed representation of a row in the local `users` table.
class AppUser {
  final int id;
  final String fullName;
  final String phone;
  final String email;
  final String role;
  final String username;
  final bool isActive;
  final bool isBlocked;
  final String? profilePhoto;
  final String? sessionToken;

  const AppUser({
    required this.id,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.role,
    required this.username,
    this.isActive = true,
    this.isBlocked = false,
    this.profilePhoto,
    this.sessionToken,
  });

  bool get isAdmin => role == 'admin';
  bool get isProvider => role == 'provider';
  bool get isCustomer => role == 'customer';

  factory AppUser.fromMap(Map<String, Object?> map) {
    return AppUser(
      id: (map['id'] as num).toInt(),
      fullName: '${map['full_name'] ?? ''}',
      phone: '${map['phone'] ?? ''}',
      email: '${map['email'] ?? ''}',
      role: '${map['role'] ?? ''}',
      username: '${map['username'] ?? ''}',
      isActive: (map['is_active'] as num?)?.toInt() != 0,
      isBlocked: (map['is_blocked'] as num?)?.toInt() == 1,
      profilePhoto: map['profile_photo']?.toString(),
      sessionToken: map['session_token']?.toString(),
    );
  }

  Map<String, Object?> toMap() => {
        'id': id,
        'full_name': fullName,
        'phone': phone,
        'email': email,
        'role': role,
        'username': username,
        'is_active': isActive ? 1 : 0,
        'is_blocked': isBlocked ? 1 : 0,
        'profile_photo': profilePhoto,
        if (sessionToken != null) 'session_token': sessionToken,
      };
}
