// models/story_reaction_model.dart
import 'user_model.dart';

class StoryReactionModel {
  final String id;
  final String userId;
  final String storyId;
  final String reactionType;
  final DateTime createdAt;
  final UserModel? user;

  StoryReactionModel({
    required this.id,
    required this.userId,
    required this.storyId,
    required this.reactionType,
    required this.createdAt,
    this.user,
  });

  factory StoryReactionModel.fromJson(Map<String, dynamic> json) {
    return StoryReactionModel(
      id: json['id'].toString(),
      userId: json['user_id']?.toString() ?? '',
      storyId: json['story_id']?.toString() ?? '',
      reactionType: json['reaction_type'] ?? 'like',
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
      user: json['user'] != null ? UserModel.fromJson(json['user']) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'story_id': storyId,
      'reaction_type': reactionType,
      'created_at': createdAt.toIso8601String(),
      'user': user?.toJson(),
    };
  }
}