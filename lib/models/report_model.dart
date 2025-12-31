// models/report_model.dart
class ReportModel {
  final String id;
  final String reporterId;
  final String reportableId;
  final String reportableType;
  final String reason;
  final String status;
  final String? additionalInfo;
  final DateTime createdAt;

  ReportModel({
    required this.id,
    required this.reporterId,
    required this.reportableId,
    required this.reportableType,
    required this.reason,
    required this.status,
    this.additionalInfo,
    required this.createdAt,
  });

  factory ReportModel.fromJson(Map<String, dynamic> json) {
    return ReportModel(
      id: json['id'].toString(),
      reporterId: json['reporter_id'].toString(),
      reportableId: json['reportable_id'].toString(),
      reportableType: json['reportable_type'].toString(),
      reason: json['reason'].toString(),
      status: json['status'].toString(),
      additionalInfo: json['additional_info']?.toString(),
      createdAt: DateTime.parse(json['created_at']),
    );
  }
}