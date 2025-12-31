import 'package:flutter/material.dart';
import '../../../models/report_admin_model.dart';
import 'package:timeago/timeago.dart' as timeago;

class ReportDetailsDialog extends StatelessWidget {
  final ReportAdminModel report;

  const ReportDetailsDialog({
    Key? key,
    required this.report,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      backgroundColor: const Color(0xFF1A1A1A),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: report.statusColor.withOpacity(0.1),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                border: Border(
                  bottom: BorderSide(
                    color: report.statusColor.withOpacity(0.3),
                    width: 2,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: report.statusColor.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.flag,
                      color: report.statusColor,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Report Details',
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'ID: ${report.id}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: report.statusColor.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: report.statusColor.withOpacity(0.5),
                      ),
                    ),
                    child: Text(
                      report.statusFormatted,
                      style: TextStyle(
                        color: report.statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Content
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Reporter Info
                    _buildSection(
                      'Reporter Information',
                      Icons.person_outline,
                      [
                        _buildInfoRow('Name', report.reporterName),
                        _buildInfoRow('User ID', report.reporterId),
                        _buildInfoRow(
                          'Reported',
                          timeago.format(report.createdAt),
                        ),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Report Details
                    _buildSection(
                      'Report Details',
                      Icons.description_outlined,
                      [
                        _buildInfoRow('Reason', report.reasonFormatted),
                        _buildInfoRow('Content Type', _formatContentType(report.reportableType)),
                        _buildInfoRow('Content ID', report.reportableId),
                        if (report.additionalInfo != null)
                          _buildInfoRow('Additional Details', report.additionalInfo!),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Reported Content Preview
                    if (report.reportedContent != null)
                      _buildSection(
                        'Reported Content Preview',
                        Icons.preview_outlined,
                        [
                          _buildContentPreview(report.reportedContent!),
                        ],
                      ),

                    const SizedBox(height: 24),

                    // Review Information (if reviewed)
                    if (report.reviewedBy != null)
                      _buildSection(
                        'Review Information',
                        Icons.check_circle_outline,
                        [
                          _buildInfoRow('Reviewed By', report.reviewedBy!),
                          if (report.reviewedAt != null)
                            _buildInfoRow(
                              'Reviewed At',
                              timeago.format(report.reviewedAt!),
                            ),
                          if (report.adminNotes != null)
                            _buildInfoRow('Admin Notes', report.adminNotes!),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, IconData icon, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF0D0D0D),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white70, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContentPreview(Map<String, dynamic> content) {
    final contentText = content['content']?.toString() ?? 'No content available';
    final mediaUrl = content['media_url']?.toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (contentText.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A1A),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: Text(
              contentText,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.white70,
              ),
              maxLines: 5,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        if (mediaUrl != null) ...[
          const SizedBox(height: 12),
          Container(
            height: 200,
            decoration: BoxDecoration(
              color: const Color(0xFF1A1A1A),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white.withOpacity(0.1)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                mediaUrl,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Center(
                  child: Icon(
                    Icons.broken_image,
                    color: Colors.grey.shade600,
                    size: 48,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  String _formatContentType(String type) {
    if (type.contains('Post')) return 'Post';
    if (type.contains('Comment')) return 'Comment';
    if (type.contains('User')) return 'User';
    return type;
  }
}