// lib/models/admin_notification_model.dart

import 'package:flutter/material.dart';

class AdminNotificationModel {
  final String id;
  final String type; // 'broadcast' or 'direct'
  final String title;
  final String message;
  final String? actionUrl;
  final String? actionText;
  final String priority; // 'low', 'normal', 'high', 'urgent'
  final bool isDismissible;
  final bool isRead;
  final DateTime createdAt;
  final DateTime? expiresAt;

  AdminNotificationModel({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    this.actionUrl,
    this.actionText,
    required this.priority,
    required this.isDismissible,
    required this.isRead,
    required this.createdAt,
    this.expiresAt,
  });

  factory AdminNotificationModel.fromJson(Map<String, dynamic> json) {
    return AdminNotificationModel(
      id: json['id'].toString(),
      type: json['type'] ?? 'broadcast',
      title: json['title'] ?? '',
      message: json['message'] ?? '',
      actionUrl: json['action_url'],
      actionText: json['action_text'],
      priority: json['priority'] ?? 'normal',
      isDismissible: json['is_dismissible'] ?? true,
      isRead: json['is_read'] ?? false,
      createdAt: DateTime.parse(json['created_at']),
      expiresAt: json['expires_at'] != null 
          ? DateTime.parse(json['expires_at']) 
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'title': title,
      'message': message,
      'action_url': actionUrl,
      'action_text': actionText,
      'priority': priority,
      'is_dismissible': isDismissible,
      'is_read': isRead,
      'created_at': createdAt.toIso8601String(),
      'expires_at': expiresAt?.toIso8601String(),
    };
  }

  // Get color based on priority
  Color getPriorityColor() {
    switch (priority) {
      case 'urgent':
        return Colors.red;
      case 'high':
        return Colors.orange;
      case 'normal':
        return Colors.blue;
      case 'low':
        return Colors.grey;
      default:
        return Colors.blue;
    }
  }

  // Get icon based on priority
  IconData getPriorityIcon() {
    switch (priority) {
      case 'urgent':
        return Icons.error;
      case 'high':
        return Icons.warning;
      case 'normal':
        return Icons.info;
      case 'low':
        return Icons.info_outline;
      default:
        return Icons.info;
    }
  }
}