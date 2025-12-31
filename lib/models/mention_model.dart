class MentionModel {
  final String id;
  final String userId;
  final String username;
  final String name;
  final String? profileImage;
  final int position;

  MentionModel({
    required this.id,
    required this.userId,
    required this.username,
    required this.name,
    this.profileImage,
    this.position = 0,
  });

  factory MentionModel.fromJson(Map<String, dynamic> json) {
    return MentionModel(
      id: json['id'].toString(),
      userId: json['user_id'].toString(),
      username: json['username'] ?? json['email'] ?? '',
      name: json['name'] ?? 'Unknown',
      profileImage: json['profile_image'],
      position: int.tryParse(json['position']?.toString() ?? '0') ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'username': username,
      'name': name,
      'profile_image': profileImage,
      'position': position,
    };
  }
}