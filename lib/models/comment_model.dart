// models/comment_model.dart
import 'user_model.dart';

class CommentModel {
  final String id;
  final String postId;
  final UserModel user;
  final String content;
  final String? voiceNoteUrl;
  final int? voiceNoteDuration; // in seconds
  final String? parentId; // for replies
  final DateTime createdAt;
  final DateTime updatedAt;
  final int likesCount;
  final bool isLiked;
  final int repliesCount;
  final List<CommentModel>? replies;

  CommentModel({
    required this.id,
    required this.postId,
    required this.user,
    required this.content,
    this.voiceNoteUrl,
    this.voiceNoteDuration,
    this.parentId,
    required this.createdAt,
    required this.updatedAt,
    this.likesCount = 0,
    this.isLiked = false,
    this.repliesCount = 0,
    this.replies,
  });

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    List<CommentModel>? parsedReplies;
    if (json['replies'] != null && json['replies'] is List) {
      parsedReplies = (json['replies'] as List)
          .map((reply) => CommentModel.fromJson(reply))
          .toList();
    }

    return CommentModel(
      id: json['id'].toString(),
      postId: json['post_id'].toString(),
      user: UserModel.fromJson(json['user']),
      content: json['content'] ?? '',
      voiceNoteUrl: json['voice_note_url']?.toString(),
      voiceNoteDuration: json['voice_note_duration'] != null 
          ? int.tryParse(json['voice_note_duration'].toString()) 
          : null,
      parentId: json['parent_id']?.toString(),
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(json['updated_at'] ?? '') ?? DateTime.now(),
      likesCount: _safeParseInt(json['likes_count']),
      isLiked: json['is_liked'] == true || json['is_liked'] == 'true',
      repliesCount: _safeParseInt(json['replies_count']),
      replies: parsedReplies,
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
      'post_id': postId,
      'user': user.toJson(),
      'content': content,
      'voice_note_url': voiceNoteUrl,
      'voice_note_duration': voiceNoteDuration,
      'parent_id': parentId,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'likes_count': likesCount,
      'is_liked': isLiked,
      'replies_count': repliesCount,
      'replies': replies?.map((reply) => reply.toJson()).toList(),
    };
  }

  CommentModel copyWith({
    String? id,
    String? postId,
    UserModel? user,
    String? content,
    String? voiceNoteUrl,
    int? voiceNoteDuration,
    String? parentId,
    DateTime? createdAt,
    DateTime? updatedAt,
    int? likesCount,
    bool? isLiked,
    int? repliesCount,
    List<CommentModel>? replies,
  }) {
    return CommentModel(
      id: id ?? this.id,
      postId: postId ?? this.postId,
      user: user ?? this.user,
      content: content ?? this.content,
      voiceNoteUrl: voiceNoteUrl ?? this.voiceNoteUrl,
      voiceNoteDuration: voiceNoteDuration ?? this.voiceNoteDuration,
      parentId: parentId ?? this.parentId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      likesCount: likesCount ?? this.likesCount,
      isLiked: isLiked ?? this.isLiked,
      repliesCount: repliesCount ?? this.repliesCount,
      replies: replies ?? this.replies,
    );
  }

  bool get hasVoiceNote => voiceNoteUrl != null && voiceNoteUrl!.isNotEmpty;
  bool get isReply => parentId != null;
}