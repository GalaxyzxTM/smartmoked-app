// The signed-in user, as the server describes them after /login.
// Kept only in memory (passed from screen to screen), never saved on the phone.
class Session {
  final String token; // sent with every later request so the server knows who asks
  final String role; // 'resident' or 'staff'
  final String? department; // staff only, e.g. 'Triage'; null for residents

  const Session({required this.token, required this.role, this.department});

  // JSON from the server -> a typed Dart object (a typo becomes a compile error).
  factory Session.fromJson(Map<String, dynamic> json) {
    return Session(
      token: json['token'] as String,
      role: json['role'] as String,
      department: json['department'] as String?,
    );
  }

  bool get isStaff => role == 'staff';
}
