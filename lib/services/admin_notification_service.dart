// lib/services/admin_notification_service.dart

import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/admin_notification_model.dart';

class AdminNotificationService {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<Map<String, String>> _getHeaders() async {
    final token = await _storage.read(key: "auth_token");
    return {
      "Accept": "application/json",
      "Content-Type": "application/json",
      if (token != null) "Authorization": "Bearer $token",
    };
  }

  /// Get active admin notifications for current user
  Future<List<AdminNotificationModel>> getActiveNotifications() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/admin-notifications/active'),
        headers: headers,
      );

      print('📢 Get active notifications response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          final List notificationsList = data['data'] ?? [];
          return notificationsList
              .map((json) => AdminNotificationModel.fromJson(json))
              .toList();
        }
      }

      return [];
    } catch (e) {
      print('❌ Error getting admin notifications: $e');
      return [];
    }
  }

  /// Dismiss a notification
  Future<bool> dismissNotification(String notificationId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$baseUrl/admin-notifications/$notificationId/dismiss'),
        headers: headers,
      );

      print('📢 Dismiss notification response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['status'] == 'success';
      }

      return false;
    } catch (e) {
      print('❌ Error dismissing notification: $e');
      return false;
    }
  }
}