// ============================================================================
// FILE 1: models/notification_model.dart
// ============================================================================
import 'user_model.dart';

class NotificationModel {
  final String id;
  final String title;
  final String message;
  final String type; // comment, reply, like, mention, follow, message, etc.
  final Map<String, dynamic>? data;
  final DateTime sentAt;
  final DateTime? readAt;
  final String? userId;
  final String userType;
  final bool isActive;
  final UserModel? user; // The user who triggered the notification

  NotificationModel({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    this.data,
    required this.sentAt,
    this.readAt,
    this.userId,
    required this.userType,
    required this.isActive,
    this.user,
  });

  bool get isRead => readAt != null;
  bool get isUnread => readAt == null;

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'].toString(),
      title: json['title'] ?? '',
      message: json['message'] ?? '',
      type: json['type'] ?? 'info',
      data: json['data'] != null 
          ? (json['data'] is String 
              ? {} 
              : Map<String, dynamic>.from(json['data']))
          : null,
      sentAt: DateTime.tryParse(json['sent_at'] ?? '') ?? DateTime.now(),
      readAt: json['read_at'] != null 
          ? DateTime.tryParse(json['read_at']) 
          : null,
      userId: json['user_id']?.toString(),
      userType: json['user_type'] ?? 'all',
      isActive: json['is_active'] == true || json['is_active'] == 1,
      user: json['user'] != null ? UserModel.fromJson(json['user']) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'message': message,
      'type': type,
      'data': data,
      'sent_at': sentAt.toIso8601String(),
      'read_at': readAt?.toIso8601String(),
      'user_id': userId,
      'user_type': userType,
      'is_active': isActive,
      'user': user?.toJson(),
    };
  }

  NotificationModel copyWith({
    String? id,
    String? title,
    String? message,
    String? type,
    Map<String, dynamic>? data,
    DateTime? sentAt,
    DateTime? readAt,
    String? userId,
    String? userType,
    bool? isActive,
    UserModel? user,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      type: type ?? this.type,
      data: data ?? this.data,
      sentAt: sentAt ?? this.sentAt,
      readAt: readAt ?? this.readAt,
      userId: userId ?? this.userId,
      userType: userType ?? this.userType,
      isActive: isActive ?? this.isActive,
      user: user ?? this.user,
    );
  }

  // Helper to get post ID from notification data
  String? get postId => data?['post_id']?.toString();
  
  // Helper to get comment ID from notification data
  String? get commentId => data?['comment_id']?.toString();
  
  // Helper to get conversation ID from notification data
  String? get conversationId => data?['conversation_id']?.toString();
}