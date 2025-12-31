// models/sports_comment_model.dart

import 'user_model.dart';

class SportsCommentModel {
  final String id;
  final String fixtureId;
  final String userId;
  final String? parentId;
  final String content;
  final UserModel user;
  final int likesCount;
  final int repliesCount;
  final bool isLiked;
  final List<SportsCommentModel>? replies;
  final DateTime createdAt;
  final DateTime updatedAt;

  SportsCommentModel({
    required this.id,
    required this.fixtureId,
    required this.userId,
    this.parentId,
    required this.content,
    required this.user,
    this.likesCount = 0,
    this.repliesCount = 0,
    this.isLiked = false,
    this.replies,
    required this.createdAt,
    required this.updatedAt,
  });

  factory SportsCommentModel.fromJson(Map<String, dynamic> json) {
    return SportsCommentModel(
      id: json['id'].toString(),
      fixtureId: json['fixture_id'].toString(),
      userId: json['user_id'].toString(),
      parentId: json['parent_id']?.toString(),
      content: json['content'] ?? '',
      user: UserModel.fromJson(json['user'] ?? {}),
      likesCount: _safeParseInt(json['likes_count']),
      repliesCount: _safeParseInt(json['replies_count']),
      isLiked: json['is_liked'] == true || json['is_liked'] == 1,
      replies: json['replies'] != null
          ? (json['replies'] as List)
              .map((reply) => SportsCommentModel.fromJson(reply))
              .toList()
          : null,
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(json['updated_at'] ?? '') ?? DateTime.now(),
    );
  }

  static int _safeParseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.round();
    return 0;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'fixture_id': fixtureId,
      'user_id': userId,
      'parent_id': parentId,
      'content': content,
      'user': user.toJson(),
      'likes_count': likesCount,
      'replies_count': repliesCount,
      'is_liked': isLiked,
      'replies': replies?.map((r) => r.toJson()).toList(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  SportsCommentModel copyWith({
    String? id,
    String? fixtureId,
    String? userId,
    String? parentId,
    String? content,
    UserModel? user,
    int? likesCount,
    int? repliesCount,
    bool? isLiked,
    List<SportsCommentModel>? replies,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SportsCommentModel(
      id: id ?? this.id,
      fixtureId: fixtureId ?? this.fixtureId,
      userId: userId ?? this.userId,
      parentId: parentId ?? this.parentId,
      content: content ?? this.content,
      user: user ?? this.user,
      likesCount: likesCount ?? this.likesCount,
      repliesCount: repliesCount ?? this.repliesCount,
      isLiked: isLiked ?? this.isLiked,
      replies: replies ?? this.replies,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}