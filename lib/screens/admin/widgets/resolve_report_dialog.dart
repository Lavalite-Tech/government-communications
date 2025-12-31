import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../../models/report_admin_model.dart';
import '../../../services/admin_api_service.dart';
import '../../../services/feed_algorithm_service.dart';
import '../../../services/admin_auth_service.dart';

final AdminAuthService _authService = AdminAuthService();


class ResolveReportDialog extends StatefulWidget {
  final ReportAdminModel report;
  final VoidCallback onResolved;

  const ResolveReportDialog({
    Key? key,
    required this.report,
    required this.onResolved,
  }) : super(key: key);

  @override
  State<ResolveReportDialog> createState() => _ResolveReportDialogState();
}

class _ResolveReportDialogState extends State<ResolveReportDialog> {
  final AdminApiService _apiService = AdminApiService();
  final TextEditingController _notesController = TextEditingController();
  
  String? _selectedAction;
  bool _isSubmitting = false;

  final List<Map<String, dynamic>> _actions = [
    {
      'value': 'delete_post',
      'label': 'Delete Post',
      'icon': Icons.delete_outline,
      'description': 'Permanently delete the reported content',
      'color': const Color(0xFFF44336),
    },
    {
      'value': 'suspend_user',
      'label': 'Suspend User',
      'icon': Icons.block,
      'description': 'Temporarily suspend the content creator',
      'color': const Color(0xFFFF9800),
    },
    {
      'value': 'warning',
      'label': 'Send Warning',
      'icon': Icons.warning_amber_outlined,
      'description': 'Send a warning to the user',
      'color': const Color(0xFFFF9800),
    },
    {
      'value': 'none',
      'label': 'No Action',
      'icon': Icons.check,
      'description': 'Mark as resolved without taking action',
      'color': const Color(0xFF4CAF50),
    },
  ];

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _resolveReport() async {
    if (_selectedAction == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an action'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      await _apiService.updateReportStatus(
        widget.report.id,
        status: 'resolved',
        adminNotes: _notesController.text.trim(),
        actionTaken: _selectedAction,
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Report resolved successfully'),
            backgroundColor: Colors.green,
          ),
        );
        widget.onResolved();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to resolve report: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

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
                color: const Color(0xFF4CAF50).withOpacity(0.1),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                border: const Border(
                  bottom: BorderSide(
                    color: Color(0xFF4CAF50),
                    width: 2,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4CAF50).withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle,
                      color: Color(0xFF4CAF50),
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Expanded(
                    child: Text(
                      'Resolve Report',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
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
                    const Text(
                      'Select Action',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Action Options
                    ..._actions.map((action) {
                      final isSelected = _selectedAction == action['value'];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: _isSubmitting
                                ? null
                                : () {
                                    setState(() {
                                      _selectedAction = action['value'] as String;
                                    });
                                  },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? (action['color'] as Color).withOpacity(0.1)
                                    : const Color(0xFF0D0D0D),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? action['color'] as Color
                                      : Colors.white.withOpacity(0.1),
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? (action['color'] as Color).withOpacity(0.2)
                                          : Colors.white.withOpacity(0.05),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      action['icon'] as IconData,
                                      color: isSelected
                                          ? action['color'] as Color
                                          : Colors.white70,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          action['label'] as String,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            color: isSelected
                                                ? action['color'] as Color
                                                : Colors.white,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          action['description'] as String,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade400,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isSelected)
                                    Icon(
                                      Icons.check_circle,
                                      color: action['color'] as Color,
                                      size: 24,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),

                    const SizedBox(height: 24),

                    // Admin Notes
                    const Text(
                      'Admin Notes (Optional)',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _notesController,
                      maxLines: 4,
                      maxLength: 500,
                      enabled: !_isSubmitting,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Add any notes about this resolution...',
                        hintStyle: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Colors.white.withOpacity(0.1),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(
                            color: Colors.white.withOpacity(0.1),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFF4CAF50),
                            width: 2,
                          ),
                        ),
                        filled: true,
                        fillColor: const Color(0xFF0D0D0D),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Action Buttons
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF0D0D0D),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        side: BorderSide(color: Colors.grey.shade700),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _resolveReport,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4CAF50),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Resolve Report',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// Get reports with filtering
Future<Map<String, dynamic>> getReports({
  int page = 1,
  String? status,
  int perPage = 20,
}) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    var queryParams = {
      'page': page.toString(),
      'per_page': perPage.toString(),
    };
    
    if (status != null && status.isNotEmpty) {
      queryParams['status'] = status;
    }

    final uri = Uri.parse('$baseUrl/admin/reports').replace(
      queryParameters: queryParams,
    );

    final response = await http.get(
      uri,
      headers: {
        "Accept": "application/json",
        "Authorization": "Bearer $token",
      },
    ).timeout(const Duration(seconds: 15));

    print('📢 Get reports response: ${response.statusCode}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to load reports: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error fetching reports: $e');
    rethrow;
  }
}

/// Get report details
Future<Map<String, dynamic>> getReportDetails(String reportId) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final response = await http.get(
      Uri.parse('$baseUrl/admin/reports/$reportId'),
      headers: {
        "Accept": "application/json",
        "Authorization": "Bearer $token",
      },
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to load report details: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error fetching report details: $e');
    rethrow;
  }
}

/// Update report status
Future<Map<String, dynamic>> updateReportStatus(
  String reportId, {
  required String status,
  String? adminNotes,
  String? actionTaken,
}) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final Map<String, dynamic> body = {
      'status': status,
    };

    if (adminNotes != null && adminNotes.isNotEmpty) {
      body['admin_notes'] = adminNotes;
    }

    if (actionTaken != null && actionTaken.isNotEmpty) {
      body['action_taken'] = actionTaken;
    }

    final response = await http.put(
      Uri.parse('$baseUrl/admin/reports/$reportId/status'),
      headers: {
        "Accept": "application/json",
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: json.encode(body),
    ).timeout(const Duration(seconds: 15));

    print('📢 Update report status response: ${response.statusCode}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to update report status: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error updating report status: $e');
    rethrow;
  }
}