// models/reel_model.dart
import 'package:mash_social_media/models/user_model.dart';

class ReelModel {
  final String id;
  final UserModel user;
  final String videoUrl;
  final String content;
  final int likes;
  final int comments;
  final int shares;
  final int views;
  final bool isLiked;
  final String? userReaction;
  final Map<String, int> reactionCounts;
  final DateTime createdAt;

  ReelModel({
    required this.id,
    required this.user,
    required this.videoUrl,
    required this.content,
    required this.likes,
    required this.comments,
    required this.shares,
    required this.views,
    required this.isLiked,
    this.userReaction,
    required this.reactionCounts,
    required this.createdAt,
  });

  factory ReelModel.fromJson(Map<String, dynamic> json) {
    try {
      print('🎬 Parsing ReelModel from JSON - ID: ${json['id']}');
      
      // Parse reaction counts safely
      Map<String, int> parsedReactionCounts = {};
      final reactionCountsData = json['reaction_counts'];
      
      if (reactionCountsData != null) {
        if (reactionCountsData is Map) {
          // It's a Map - convert to Map<String, int>
          reactionCountsData.forEach((key, value) {
            parsedReactionCounts[key.toString()] = _safeParseInt(value);
          });
        } else if (reactionCountsData is List) {
          // It's a List (empty array) - use empty map
          print('⚠️ reaction_counts is a List, using empty map');
          parsedReactionCounts = {};
        }
      }
      
      return ReelModel(
        id: json['id']?.toString() ?? '0',
        user: UserModel.fromJson(json['user'] ?? {}),
        videoUrl: _buildMediaUrl(json['media_url']?.toString() ?? ''),
        content: json['content']?.toString() ?? '',
        likes: _safeParseInt(json['likes_count']),
        comments: _safeParseInt(json['comments_count']),
        shares: _safeParseInt(json['shares_count']),
        views: _safeParseInt(json['views_count']),
        isLiked: json['is_liked'] == true || json['is_liked'] == 1,
        userReaction: _cleanReactionType(json['user_reaction']),
        reactionCounts: parsedReactionCounts,
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? 
                   DateTime.now(),
      );
    } catch (e, stackTrace) {
      print('❌ Error parsing ReelModel: $e');
      print('❌ JSON data: $json');
      print('❌ Stack trace: $stackTrace');
      rethrow;
    }
  }

  // Helper method to safely parse integers
  static int _safeParseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }

  // Helper method to clean reaction type (fixes backend typo)
  static String? _cleanReactionType(dynamic value) {
    if (value == null) return null;
    String reactionType = value.toString();
    
    // Fix backend typo: "llike" -> "like"
    if (reactionType == 'llike') {
      return 'like';
    }
    
    return reactionType;
  }

  // Helper method to build full media URL
  static String _buildMediaUrl(String mediaUrl) {
    if (mediaUrl.isEmpty) return '';
    
    if (mediaUrl.startsWith('http://') || mediaUrl.startsWith('https://')) {
      return mediaUrl;
    }
    
    return 'https://mash.lethuhambo.co.za/storage/$mediaUrl';
  }

  // Copy with method for updating
  ReelModel copyWith({
    String? id,
    UserModel? user,
    String? videoUrl,
    String? content,
    int? likes,
    int? comments,
    int? shares,
    int? views,
    bool? isLiked,
    String? userReaction,
    Map<String, int>? reactionCounts,
    DateTime? createdAt,
  }) {
    return ReelModel(
      id: id ?? this.id,
      user: user ?? this.user,
      videoUrl: videoUrl ?? this.videoUrl,
      content: content ?? this.content,
      likes: likes ?? this.likes,
      comments: comments ?? this.comments,
      shares: shares ?? this.shares,
      views: views ?? this.views,
      isLiked: isLiked ?? this.isLiked,
      userReaction: userReaction ?? this.userReaction,
      reactionCounts: reactionCounts ?? this.reactionCounts,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user': user.toJson(),
      'media_url': videoUrl,
      'content': content,
      'likes_count': likes,
      'comments_count': comments,
      'shares_count': shares,
      'views_count': views,
      'is_liked': isLiked,
      'user_reaction': userReaction,
      'reaction_counts': reactionCounts,
      'created_at': createdAt.toIso8601String(),
    };
  }
}