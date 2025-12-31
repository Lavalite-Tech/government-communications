import 'package:flutter/material.dart';

class ReportAdminModel {
  final String id;
  final String reporterId;
  final String reporterName;
  final String? reporterProfileImage;
  final String reportableId;
  final String reportableType;
  final String reason;
  final String? additionalInfo;
  final String status;
  final DateTime createdAt;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? adminNotes;
  final Map<String, dynamic>? reportedContent;

  ReportAdminModel({
    required this.id,
    required this.reporterId,
    required this.reporterName,
    this.reporterProfileImage,
    required this.reportableId,
    required this.reportableType,
    required this.reason,
    this.additionalInfo,
    required this.status,
    required this.createdAt,
    this.reviewedBy,
    this.reviewedAt,
    this.adminNotes,
    this.reportedContent,
  });

  factory ReportAdminModel.fromJson(Map<String, dynamic> json) {
    return ReportAdminModel(
      id: json['id'].toString(),
      reporterId: json['reporter_id'].toString(),
      reporterName: json['reporter']['name']?.toString() ?? 'Unknown',
      reporterProfileImage: json['reporter']['profile_image']?.toString(),
      reportableId: json['reportable_id'].toString(),
      reportableType: json['reportable_type'].toString(),
      reason: json['reason'].toString(),
      additionalInfo: json['additional_info']?.toString(),
      status: json['status'].toString(),
      createdAt: DateTime.parse(json['created_at']),
      reviewedBy: json['reviewed_by']?.toString(),
      reviewedAt: json['reviewed_at'] != null 
          ? DateTime.parse(json['reviewed_at'])
          : null,
      adminNotes: json['admin_notes']?.toString(),
      reportedContent: json['reportable'] as Map<String, dynamic>?,
    );
  }

  String get reasonFormatted {
    switch (reason) {
      case 'spam':
        return 'Spam or Misleading';
      case 'harassment':
        return 'Harassment or Bullying';
      case 'hate_speech':
        return 'Hate Speech';
      case 'violence':
        return 'Violence or Dangerous Content';
      case 'sexual_content':
        return 'Sexual or Inappropriate Content';
      case 'child_abuse':
        return 'Child Abuse or Exploitation';
      case 'self_harm':
        return 'Self-Harm or Suicide';
      case 'illegal_activities':
        return 'Illegal Activities';
      case 'false_information':
        return 'False Information';
      case 'copyright':
        return 'Copyright Violation';
      case 'other':
        return 'Other';
      default:
        return reason;
    }
  }

  String get statusFormatted {
    switch (status) {
      case 'pending':
        return 'Pending Review';
      case 'resolved':
        return 'Resolved';
      case 'dismissed':
        return 'Dismissed';
      default:
        return status;
    }
  }

  Color get statusColor {
    switch (status) {
      case 'pending':
        return const Color(0xFFFF9800);
      case 'resolved':
        return const Color(0xFF4CAF50);
      case 'dismissed':
        return const Color(0xFF9E9E9E);
      default:
        return Colors.grey;
    }
  }
}