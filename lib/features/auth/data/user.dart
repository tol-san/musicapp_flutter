class User {
  final int id;
  final String email;
  final String? displayName;
  User({required this.id, required this.email, this.displayName});

  factory User.fromJson(Map<String, dynamic> j) => User(
        id: j['id'] as int,
        email: j['email'] as String,
        displayName: j['display_name'] as String?,
      );
}