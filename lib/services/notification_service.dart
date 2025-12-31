import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../models/notification_model.dart';

class NotificationService extends ChangeNotifier {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  
  String? _token;
  List<NotificationModel> _notifications = [];
  int _unreadCount = 0;
  bool _isLoading = false;
  bool _isInitialized = false;
  int _currentPage = 1;
  bool _hasMore = true;

  List<NotificationModel> get notifications => _notifications;
  int get unreadCount => _unreadCount;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  bool get hasMore => _hasMore;

  Future<void> initialize() async {
    if (_isInitialized) return;
    
    await _loadToken();
    await loadNotifications(refresh: true);
    await fetchUnreadCount();
    
    _isInitialized = true;
    notifyListeners();
  }

  void setToken(String? token) {
    _token = token?.isEmpty == true ? null : token;
    print('NotificationService token set: ${_token != null ? "Present" : "Missing"}');
    notifyListeners();
  }

  Future<void> _loadToken() async {
    try {
      _token = await _storage.read(key: "auth_token");
      print('NotificationService loaded token: ${_token != null ? "Present" : "Missing"}');
    } catch (e) {
      print('Error loading token in NotificationService: $e');
      _token = null;
    }
  }

  Map<String, String> get _headers => {
    "Accept": "application/json",
    "Content-Type": "application/json",
    if (_token != null && _token!.isNotEmpty)
      "Authorization": "Bearer $_token",
  };

  /// Load notifications with pagination and proper cache handling
  Future<void> loadNotifications({bool refresh = false, bool forceRefresh = false}) async {
    if (_isLoading) return;
    if (!refresh && !_hasMore) return;

    _isLoading = true;
    if (refresh) {
      _currentPage = 1;
      _hasMore = true;
      // Don't clear immediately to avoid flickering
    }
    notifyListeners();

    try {
      String url = '$baseUrl/notifications?page=$_currentPage';
      if (forceRefresh) {
        url += '&_t=${DateTime.now().millisecondsSinceEpoch}';
      }

      final response = await http.get(
        Uri.parse(url),
        headers: _headers,
      );

      print('Load notifications response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['status'] == 'success') {
          final notificationsData = data['notifications']['data'] as List;
          final newNotifications = notificationsData
              .map((json) => NotificationModel.fromJson(json))
              .toList();

          if (refresh) {
            _notifications = newNotifications;
          } else {
            // Merge with existing notifications, updating any that exist
            for (var newNotif in newNotifications) {
              final existingIndex = _notifications.indexWhere((n) => n.id == newNotif.id);
              if (existingIndex != -1) {
                _notifications[existingIndex] = newNotif;
              } else {
                _notifications.add(newNotif);
              }
            }
          }

          _unreadCount = data['unread_count'] ?? 0;
          _currentPage++;
          
          // Check if there are more pages
          final currentPage = data['notifications']['current_page'];
          final lastPage = data['notifications']['last_page'];
          _hasMore = currentPage < lastPage;

          print('✅ Loaded ${newNotifications.length} notifications, total: ${_notifications.length}, unread: $_unreadCount');
        }
      } else if (response.statusCode == 401) {
        _token = null;
        await _storage.delete(key: "auth_token");
        throw Exception("Session expired");
      }
    } catch (e) {
      print('❌ Error loading notifications: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Fetch unread count
  Future<void> fetchUnreadCount() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/notifications/unread-count'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          _unreadCount = data['unread_count'] ?? 0;
          notifyListeners();
        }
      }
    } catch (e) {
      print('❌ Error fetching unread count: $e');
    }
  }

  /// Mark notification as read - FIXED VERSION
  Future<bool> markAsRead(String notificationId) async {
    try {
      print('🔔 Marking notification $notificationId as read...');
      
      final response = await http.post(
        Uri.parse('$baseUrl/notifications/$notificationId/read'),
        headers: _headers,
      );

      print('🔔 Mark as read response: ${response.statusCode}');
      print('🔔 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('🔔 Response data: $data');
        
        if (data['status'] == 'success') {
          // Update the notification in the local list IMMEDIATELY
          final index = _notifications.indexWhere((n) => n.id == notificationId);
          if (index != -1) {
            final notification = _notifications[index];
            
            // Create a NEW instance with updated readAt
            _notifications[index] = notification.copyWith(
              readAt: DateTime.now(),
            );
            
            // Update unread count
            if (notification.readAt == null) {
              _unreadCount = (_unreadCount - 1).clamp(0, 999);
              print('✅ Unread count decreased to: $_unreadCount');
            }
            
            print('✅ Notification marked as read locally');
            notifyListeners(); // This is crucial!
            
            // Force refresh from server to ensure consistency
            await loadNotifications(refresh: true);
            return true;
          } else {
            print('⚠️ Notification not found in local list, refreshing...');
            await loadNotifications(refresh: true);
            return true;
          }
        }
      } else if (response.statusCode == 403) {
        print('❌ 403 Forbidden - Permission denied. Response: ${response.body}');
        // Mark as read locally even if API fails due to permissions
        final index = _notifications.indexWhere((n) => n.id == notificationId);
        if (index != -1) {
          final notification = _notifications[index];
          _notifications[index] = notification.copyWith(
            readAt: DateTime.now(),
          );
          
          if (notification.readAt == null) {
            _unreadCount = (_unreadCount - 1).clamp(0, 999);
          }
          
          print('⚠️ Marked as read locally despite API error');
          notifyListeners();
          return true; // Return true so UI still updates
        }
      } else {
        print('❌ Failed to mark as read: ${response.statusCode} - ${response.body}');
      }
      return false;
    } catch (e) {
      print('❌ Error marking notification as read: $e');
      return false;
    }
  }

  /// Mark all notifications as read
  Future<bool> markAllAsRead() async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/notifications/mark-all-read'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          // Update all local notifications
          _notifications = _notifications.map((notification) {
            return notification.copyWith(readAt: DateTime.now());
          }).toList();
          _unreadCount = 0;
          notifyListeners();
          
          // Refresh from server to ensure consistency
          await loadNotifications(refresh: true);
          return true;
        }
      }
      return false;
    } catch (e) {
      print('❌ Error marking all notifications as read: $e');
      return false;
    }
  }

  /// Delete a notification
  Future<bool> deleteNotification(String notificationId) async {
    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/notifications/$notificationId'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          // Find the notification before removing
          final notification = _notifications.firstWhere(
            (n) => n.id == notificationId,
            orElse: () => _notifications.first,
          );
          
          if (notification.isUnread) {
            _unreadCount = (_unreadCount - 1).clamp(0, 999);
          }
          
          _notifications.removeWhere((n) => n.id == notificationId);
          notifyListeners();
          
          // Refresh unread count
          await fetchUnreadCount();
          return true;
        }
      }
      return false;
    } catch (e) {
      print('❌ Error deleting notification: $e');
      return false;
    }
  }

  /// Clear all notifications from memory (not from server)
  void clearNotifications() {
    _notifications.clear();
    _currentPage = 1;
    _hasMore = true;
    notifyListeners();
  }

  /// Reset service
  void reset() {
    _notifications.clear();
    _unreadCount = 0;
    _currentPage = 1;
    _hasMore = true;
    _isInitialized = false;
    _token = null;
    notifyListeners();
  }

  /// Force refresh all data
  Future<void> forceRefresh() async {
    await loadNotifications(refresh: true, forceRefresh: true);
    await fetchUnreadCount();
  }

  
}