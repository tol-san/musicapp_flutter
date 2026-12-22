class User {
  final int id;
  final String email;
  final String? displayName, avatarUrl;
  final String bio;
  User({
    required this.id,
    required this.email,
    this.displayName,
    this.avatarUrl,
    this.bio = '',
  });

  factory User.fromJson(Map<String, dynamic> j) => User(
    id: j['id'] as int,
    email: j['email'] as String,
    displayName: j['display_name'] as String?,
    avatarUrl: j['avatar_url'] as String?,
    bio: j['bio'] as String? ?? '',
  );
}
