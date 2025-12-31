class HashtagModel {
  final String id;
  final String name;
  final String slug;
  final int usageCount;
  final int postsCount;
  final bool isFollowing;

  HashtagModel({
    required this.id,
    required this.name,
    required this.slug,
    required this.usageCount,
    this.postsCount = 0,
    this.isFollowing = false,
  });

  factory HashtagModel.fromJson(Map<String, dynamic> json) {
    return HashtagModel(
      id: json['id'].toString(),
      name: json['name'] ?? '',
      slug: json['slug'] ?? '',
      usageCount: int.tryParse(json['usage_count']?.toString() ?? '0') ?? 0,
      postsCount: int.tryParse(json['posts_count']?.toString() ?? '0') ?? 0,
      isFollowing: json['is_following'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'slug': slug,
      'usage_count': usageCount,
      'posts_count': postsCount,
      'is_following': isFollowing,
    };
  }
}