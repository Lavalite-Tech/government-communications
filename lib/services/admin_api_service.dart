// services/admin_api_service.dart
import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'admin_auth_service.dart';

class AdminApiService {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final AdminAuthService _authService = AdminAuthService();

  /// Get admin statistics
  Future<Map<String, dynamic>> getDashboardStats() async {
    try {
      final token = await _authService.getAdminToken();
      if (token == null) throw Exception("No admin token");

      final response = await http.get(
        Uri.parse('$baseUrl/admin/stats'),
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      ).timeout(const Duration(seconds: 15));

      print('📊 Dashboard stats response: ${response.statusCode}');

      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to load stats: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error fetching dashboard stats: $e');
      rethrow;
    }
  }

  /// Get all users with pagination
  Future<Map<String, dynamic>> getAllUsers({
    int page = 1,
    int perPage = 20,
    String? search,
    String? role,
    String? sortBy,
    String? sortOrder,
  }) async {
    try {
      final token = await _authService.getAdminToken();
      if (token == null) throw Exception("No admin token");

      var queryParams = {
        'page': page.toString(),
        'per_page': perPage.toString(),
      };

      if (search != null && search.isNotEmpty) {
        queryParams['search'] = search;
      }
      if (role != null && role.isNotEmpty) {
        queryParams['role'] = role;
      }
      if (sortBy != null) {
        queryParams['sort_by'] = sortBy;
      }
      if (sortOrder != null) {
        queryParams['sort_order'] = sortOrder;
      }

      final uri = Uri.parse('$baseUrl/admin/users').replace(
        queryParameters: queryParams,
      );

      final response = await http.get(
        uri,
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      ).timeout(const Duration(seconds: 15));

      print('👥 Get users response: ${response.statusCode}');

      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to load users: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error fetching users: $e');
      rethrow;
    }
  }

  /// Get user details
  Future<Map<String, dynamic>> getUserDetails(String userId) async {
    try {
      final token = await _authService.getAdminToken();
      if (token == null) throw Exception("No admin token");

      final response = await http.get(
        Uri.parse('$baseUrl/admin/users/$userId'),
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to load user details');
      }
    } catch (e) {
      print('❌ Error fetching user details: $e');
      rethrow;
    }
  }

  /// Update user role
  Future<Map<String, dynamic>> updateUserRole(String userId, String role) async {
    try {
      final token = await _authService.getAdminToken();
      if (token == null) throw Exception("No admin token");

      final response = await http.put(
        Uri.parse('$baseUrl/admin/users/$userId/role'),
        headers: {
          "Accept": "application/json",
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: json.encode({'role': role}),
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to update user role');
      }
    } catch (e) {
      print('❌ Error updating user role: $e');
      rethrow;
    }
  }

  /// Suspend/Unsuspend user
  Future<Map<String, dynamic>> toggleUserSuspension(String userId) async {
    try {
      final token = await _authService.getAdminToken();
      if (token == null) throw Exception("No admin token");

      final response = await http.post(
        Uri.parse('$baseUrl/admin/users/$userId/toggle-suspension'),
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to toggle user suspension');
      }
    } catch (e) {
      print('❌ Error toggling user suspension: $e');
      rethrow;
    }
  }

  /// Enhanced suspension methods
Future<Map<String, dynamic>> suspendUser(
  String userId, {
  int? durationDays,
  String? reason,
}) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final Map<String, dynamic> body = {};
    if (durationDays != null) body['duration_days'] = durationDays;
    if (reason != null) body['reason'] = reason;

    final response = await http.post(
      Uri.parse('$baseUrl/admin/users/$userId/suspend'),
      headers: {
        "Accept": "application/json",
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: json.encode(body),
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to suspend user: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error suspending user: $e');
    rethrow;
  }
}

Future<Map<String, dynamic>> unsuspendUser(String userId) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final response = await http.post(
      Uri.parse('$baseUrl/admin/users/$userId/unsuspend'),
      headers: {
        "Accept": "application/json",
        "Authorization": "Bearer $token",
      },
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to unsuspend user: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error unsuspending user: $e');
    rethrow;
  }
}

/// Enhanced suspension with duration and reason
Future<Map<String, dynamic>> suspendUserWithDetails(
  String userId, {
  int? durationDays,
  String? reason,
}) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final Map<String, dynamic> body = {};
    if (durationDays != null) body['duration_days'] = durationDays;
    if (reason != null && reason.isNotEmpty) body['reason'] = reason;

    final response = await http.post(
      Uri.parse('$baseUrl/admin/users/$userId/suspend'),
      headers: {
        "Accept": "application/json",
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: json.encode(body),
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to suspend user: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error suspending user: $e');
    rethrow;
  }
}

/// Get user suspension details
Future<Map<String, dynamic>> getUserSuspensionDetails(String userId) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final response = await http.get(
      Uri.parse('$baseUrl/admin/users/$userId/suspension-details'),
      headers: {
        "Accept": "application/json",
        "Authorization": "Bearer $token",
      },
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to get suspension details: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error getting suspension details: $e');
    rethrow;
  }
}

  /// Delete user
  Future<Map<String, dynamic>> deleteUser(String userId) async {
    try {
      final token = await _authService.getAdminToken();
      if (token == null) throw Exception("No admin token");

      final response = await http.delete(
        Uri.parse('$baseUrl/admin/users/$userId'),
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to delete user');
      }
    } catch (e) {
      print('❌ Error deleting user: $e');
      rethrow;
    }
  }

  /// Get all posts
  Future<Map<String, dynamic>> getAllPosts({
    int page = 1,
    int perPage = 20,
    String? search,
  }) async {
    try {
      final token = await _authService.getAdminToken();
      if (token == null) throw Exception("No admin token");

      var queryParams = {
        'page': page.toString(),
        'per_page': perPage.toString(),
      };

      if (search != null && search.isNotEmpty) {
        queryParams['search'] = search;
      }

      final uri = Uri.parse('$baseUrl/admin/posts').replace(
        queryParameters: queryParams,
      );

      final response = await http.get(
        uri,
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to load posts');
      }
    } catch (e) {
      print('❌ Error fetching posts: $e');
      rethrow;
    }
  }

  /// Delete post
  Future<Map<String, dynamic>> deletePost(String postId) async {
    try {
      final token = await _authService.getAdminToken();
      if (token == null) throw Exception("No admin token");

      final response = await http.delete(
        Uri.parse('$baseUrl/admin/posts/$postId'),
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to delete post');
      }
    } catch (e) {
      print('❌ Error deleting post: $e');
      rethrow;
    }
  }

  

  /// Get analytics data
  Future<Map<String, dynamic>> getAnalytics({
    String period = 'week', // day, week, month, year
  }) async {
    try {
      final token = await _authService.getAdminToken();
      if (token == null) throw Exception("No admin token");

      final response = await http.get(
        Uri.parse('$baseUrl/admin/analytics?period=$period'),
        headers: {
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to load analytics');
      }
    } catch (e) {
      print('❌ Error fetching analytics: $e');
      rethrow;
    }
  }


  /// Soft delete user with reason
Future<Map<String, dynamic>> softDeleteUser(
  String userId, {
  required String reason,
}) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final response = await http.post(
      Uri.parse('$baseUrl/admin/users/$userId/soft-delete'),
      headers: {
        "Accept": "application/json",
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: json.encode({'reason': reason}),
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to delete user: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error soft deleting user: $e');
    rethrow;
  }
}

/// Restore soft-deleted user
Future<Map<String, dynamic>> restoreUser(String userId) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final response = await http.post(
      Uri.parse('$baseUrl/admin/users/$userId/restore'),
      headers: {
        "Accept": "application/json",
        "Authorization": "Bearer $token",
      },
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to restore user: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error restoring user: $e');
    rethrow;
  }
}

/// Permanently delete user (after 60 days)
Future<Map<String, dynamic>> permanentDeleteUser(String userId) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final response = await http.delete(
      Uri.parse('$baseUrl/admin/users/$userId/permanent'),
      headers: {
        "Accept": "application/json",
        "Authorization": "Bearer $token",
      },
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to permanently delete user: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error permanently deleting user: $e');
    rethrow;
  }
}

/// Get deleted users
Future<Map<String, dynamic>> getDeletedUsers({
  int page = 1,
  int perPage = 20,
}) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final uri = Uri.parse('$baseUrl/admin/users/deleted')
        .replace(queryParameters: {
      'page': page.toString(),
      'per_page': perPage.toString(),
    });

    final response = await http.get(
      uri,
      headers: {
        "Accept": "application/json",
        "Authorization": "Bearer $token",
      },
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to load deleted users: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error fetching deleted users: $e');
    rethrow;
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

Future<Map<String, String>> _getHeaders() async {
  final token = await _authService.getAdminToken();
  if (token == null) {
    throw Exception("No admin token");
  }

  return {
    "Accept": "application/json",
    "Content-Type": "application/json",
    "Authorization": "Bearer $token",
  };
}


  // ==================== VERIFICATION ROUTES ====================

  Future<Map<String, dynamic>> getVerificationRequests({
    int page = 1,
    int perPage = 20,
    String? status,
    String? category,
    String? search,
  }) async {
    final headers = await _getHeaders();
    final queryParams = {
      'page': page.toString(),
      'per_page': perPage.toString(),
      if (status != null) 'status': status,
      if (category != null) 'category': category,
      if (search != null) 'search': search,
    };
    
    final response = await http.get(
      Uri.parse('$baseUrl/admin/verification/requests')
          .replace(queryParameters: queryParams),
      headers: headers,
    );
    return json.decode(response.body);
  }

  Future<Map<String, dynamic>> getVerificationRequestDetails(String requestId) async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/admin/verification/requests/$requestId'),
      headers: headers,
    );
    return json.decode(response.body);
  }

  Future<Map<String, dynamic>> approveVerificationRequest(
    String requestId, {
    required String badgeType,
    String? adminNotes,
  }) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/admin/verification/requests/$requestId/approve'),
      headers: headers,
      body: json.encode({
        'badge_type': badgeType,
        if (adminNotes != null) 'admin_notes': adminNotes,
      }),
    );
    
    print('📤 Approve response status: ${response.statusCode}');
    print('📤 Approve response body: ${response.body}');
    
    return json.decode(response.body);
  }

  Future<Map<String, dynamic>> rejectVerificationRequest(
    String requestId, {
    required String reason,
    String? adminNotes,
  }) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/admin/verification/requests/$requestId/reject'),
      headers: headers,
      body: json.encode({
        'reason': reason,
        if (adminNotes != null) 'admin_notes': adminNotes,
      }),
    );
    
    print('📤 Reject response status: ${response.statusCode}');
    print('📤 Reject response body: ${response.body}');
    
    return json.decode(response.body);
  }

  Future<Map<String, dynamic>> revokeVerification(
    int userId, {
    required String reason,
  }) async {
    final headers = await _getHeaders();
    final response = await http.post(
      Uri.parse('$baseUrl/admin/verification/users/$userId/revoke'),
      headers: headers,
      body: json.encode({'reason': reason}),
    );
    return json.decode(response.body);
  }

  Future<Map<String, dynamic>> getVerificationStats() async {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/admin/verification/stats'),
      headers: headers,
    );
    return json.decode(response.body);
  }


  /// Create broadcast notification
Future<Map<String, dynamic>> createBroadcast({
  required String title,
  required String message,
  String? actionUrl,
  String? actionText,
  String? priority,
  bool? isDismissible,
  DateTime? expiresAt,
}) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final Map<String, dynamic> body = {
      'title': title,
      'message': message,
    };

    if (actionUrl != null && actionUrl.isNotEmpty) {
      body['action_url'] = actionUrl;
    }
    if (actionText != null && actionText.isNotEmpty) {
      body['action_text'] = actionText;
    }
    if (priority != null) {
      body['priority'] = priority;
    }
    if (isDismissible != null) {
      body['is_dismissible'] = isDismissible;
    }
    if (expiresAt != null) {
      body['expires_at'] = expiresAt.toIso8601String();
    }

    final response = await http.post(
      Uri.parse('$baseUrl/admin/notifications/broadcast'),
      headers: {
        "Accept": "application/json",
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: json.encode(body),
    ).timeout(const Duration(seconds: 15));

    print('📢 Create broadcast response: ${response.statusCode}');

    if (response.statusCode == 201) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to create broadcast: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error creating broadcast: $e');
    rethrow;
  }
}

/// Send direct message to user
Future<Map<String, dynamic>> sendDirectMessage({
  required String userId,
  required String message,
  String? title,
}) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final Map<String, dynamic> body = {
      'user_id': userId,
      'message': message,
    };

    if (title != null && title.isNotEmpty) {
      body['title'] = title;
    }

    final response = await http.post(
      Uri.parse('$baseUrl/admin/notifications/direct-message'),
      headers: {
        "Accept": "application/json",
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: json.encode(body),
    ).timeout(const Duration(seconds: 15));

    print('📧 Send direct message response: ${response.statusCode}');

    if (response.statusCode == 201) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to send message: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error sending direct message: $e');
    rethrow;
  }
}

/// Get all broadcasts
Future<Map<String, dynamic>> getAllBroadcasts({int page = 1}) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final response = await http.get(
      Uri.parse('$baseUrl/admin/notifications/broadcasts?page=$page'),
      headers: {
        "Accept": "application/json",
        "Authorization": "Bearer $token",
      },
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to load broadcasts: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error loading broadcasts: $e');
    rethrow;
  }
}

/// Get all direct messages
Future<Map<String, dynamic>> getAllDirectMessages({int page = 1}) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final response = await http.get(
      Uri.parse('$baseUrl/admin/notifications/direct-messages?page=$page'),
      headers: {
        "Accept": "application/json",
        "Authorization": "Bearer $token",
      },
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to load direct messages: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error loading direct messages: $e');
    rethrow;
  }
}

/// Toggle notification active status
Future<Map<String, dynamic>> toggleNotificationActive(String notificationId) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final response = await http.post(
      Uri.parse('$baseUrl/admin/notifications/$notificationId/toggle-active'),
      headers: {
        "Accept": "application/json",
        "Authorization": "Bearer $token",
      },
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to toggle status: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error toggling notification: $e');
    rethrow;
  }
}

/// Delete notification
Future<Map<String, dynamic>> deleteNotification(String notificationId) async {
  try {
    final token = await _authService.getAdminToken();
    if (token == null) throw Exception("No admin token");

    final response = await http.delete(
      Uri.parse('$baseUrl/admin/notifications/$notificationId'),
      headers: {
        "Accept": "application/json",
        "Authorization": "Bearer $token",
      },
    ).timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception('Failed to delete notification: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error deleting notification: $e');
    rethrow;
  }
}


}