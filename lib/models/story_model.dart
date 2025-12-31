import 'user_model.dart';

class StoryModel {
  final String id;
  final String userId;
  final String mediaUrl;
  final String mediaType;
  final String? caption;
  final DateTime createdAt;
  final DateTime expiresAt;
  final int viewCount;
  final bool isViewed;
  final int duration;
  final bool isReacted;
  final String? userReaction;
  final int totalReactions;
  final Map<String, int>? reactionCounts;

  StoryModel({
    required this.id,
    required this.userId,
    required this.mediaUrl,
    required this.mediaType,
    this.caption,
    required this.createdAt,
    required this.expiresAt,
    this.viewCount = 0,
    this.isViewed = false,
    this.duration = 5,
    this.isReacted = false,
    this.userReaction,
    this.totalReactions = 0,
    this.reactionCounts,
  });

  factory StoryModel.fromJson(Map<String, dynamic> json) {
    String mediaUrl = json['media_url'] ?? '';
    
    // Debug logging
    print('DEBUG StoryModel: Raw media_url from API: $mediaUrl');
    
    // Convert relative paths to full URLs
    if (mediaUrl.isNotEmpty && !mediaUrl.startsWith('http')) {
      // Remove leading slash if present
      if (mediaUrl.startsWith('/')) {
        mediaUrl = mediaUrl.substring(1);
      }
      
      // Build full URL
      mediaUrl = 'https://mash.lethuhambo.co.za/$mediaUrl';
      print('DEBUG StoryModel: Converted to full URL: $mediaUrl');
    }
    
    // Parse reaction counts
    Map<String, int>? parsedReactionCounts;
    if (json['reaction_counts'] != null) {
      parsedReactionCounts = {};
      final reactionCountsData = json['reaction_counts'];
      if (reactionCountsData is Map) {
        reactionCountsData.forEach((key, value) {
          if (value != null) {
            parsedReactionCounts![key.toString()] = _safeParseInt(value);
          }
        });
      }
    }

    return StoryModel(
      id: json['id'].toString(),
      userId: json['user_id']?.toString() ?? '',
      mediaUrl: mediaUrl,
      mediaType: json['media_type'] ?? 'image',
      caption: json['caption'],
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
      expiresAt: DateTime.tryParse(json['expires_at'] ?? '') ?? DateTime.now().add(const Duration(hours: 24)),
      viewCount: _safeParseInt(json['view_count'] ?? 0),
      isViewed: json['is_viewed'] ?? false,
      duration: json['duration'] ?? 5,
      isReacted: json['is_reacted'] ?? false,
      userReaction: json['user_reaction']?.toString(),
      totalReactions: _safeParseInt(json['total_reactions'] ?? 0),
      reactionCounts: parsedReactionCounts,
    );
  }

  static int _safeParseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }

  bool get isExpired => expiresAt.isBefore(DateTime.now());
  bool get isImage => mediaType == 'image';
  bool get isVideo => mediaType == 'video';
}

class UserStories {
  final UserModel user;
  final List<StoryModel> stories;
  final bool isViewed;

  UserStories({
    required this.user,
    required this.stories,
    this.isViewed = false,
  });

  factory UserStories.fromJson(Map<String, dynamic> json) {
    return UserStories(
      user: UserModel.fromJson(json['user']),
      stories: (json['stories'] as List<dynamic>?)
          ?.map((story) => StoryModel.fromJson(story))
          .toList() ?? [],
      isViewed: json['is_viewed'] ?? false,
    );
  }
}