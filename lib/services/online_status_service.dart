// services/online_status_service.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class OnlineStatusService with ChangeNotifier {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  String? _token;
  Timer? _heartbeatTimer;
  bool _isOnline = false;
  bool _isInitialized = false;

  // Debug properties
  DateTime? _lastOnlineUpdate;
  String? _lastError;
  int _updateCount = 0;

  bool get isOnline => _isOnline;
  bool get isInitialized => _isInitialized;
  DateTime? get lastOnlineUpdate => _lastOnlineUpdate;
  String? get lastError => _lastError;
  int get updateCount => _updateCount;

  void setToken(String token) {
    _token = token;
    print('🔑 OnlineStatusService: Token set');
  }

  Future<void> initialize() async {
    if (_isInitialized) return;
    
    print('🚀 OnlineStatusService: Initializing...');
    
    try {
      await _setOnline(true);
      _startHeartbeat();
      _isInitialized = true;
      print('✅ OnlineStatusService: Initialized successfully');
    } catch (e) {
      _lastError = e.toString();
      print('❌ OnlineStatusService: Initialization failed: $e');
    }
  }

  Future<void> _setOnline(bool online) async {
    if (_token == null) {
      print('⚠️ OnlineStatusService: No token available for online status update');
      return;
    }

    try {
      print('🔄 OnlineStatusService: Setting online status to: $online');
      
      final response = await http.post(
        Uri.parse('$baseUrl/user/online-status'),
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "Authorization": "Bearer $_token",
        },
        body: jsonEncode({'is_online': online}),
      );

      print('📡 OnlineStatusService: Response status: ${response.statusCode}');
      print('📡 OnlineStatusService: Response body: ${response.body}');

      if (response.statusCode == 200) {
        _isOnline = online;
        _lastOnlineUpdate = DateTime.now();
        _updateCount++;
        _lastError = null;
        
        print('✅ OnlineStatusService: Online status updated to: $online');
        print('📊 OnlineStatusService: Update count: $_updateCount');
        print('🕒 OnlineStatusService: Last update: $_lastOnlineUpdate');
        
        notifyListeners();
      } else {
        throw Exception('Failed to update online status: ${response.statusCode}');
      }
    } catch (e) {
      _lastError = e.toString();
      print('❌ OnlineStatusService: Error updating online status: $e');
      rethrow;
    }
  }

  void _startHeartbeat() {
    print('💓 OnlineStatusService: Starting heartbeat...');
    
    // Send heartbeat every 30 seconds to keep user online
    _heartbeatTimer = Timer.periodic(Duration(seconds: 30), (timer) {
      if (_isOnline) {
        print('💓 OnlineStatusService: Sending heartbeat...');
        _setOnline(true).catchError((e) {
          print('❌ OnlineStatusService: Heartbeat failed: $e');
        });
      }
    });
  }

  Future<void> setOffline() async {
    print('🛑 OnlineStatusService: Setting offline...');
    
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    
    try {
      await _setOnline(false);
      print('✅ OnlineStatusService: Offline status set successfully');
    } catch (e) {
      print('❌ OnlineStatusService: Error setting offline: $e');
    }
    
    _isInitialized = false;
  }

  Future<Map<String, dynamic>> getOnlineStatus(String userId) async {
    try {
      print('🔍 OnlineStatusService: Getting online status for user: $userId');
      
      final response = await http.get(
        Uri.parse('$baseUrl/user/$userId/online-status'),
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          if (_token != null) "Authorization": "Bearer $_token",
        },
      );

      print('📡 OnlineStatusService: Status response: ${response.statusCode}');
      print('📡 OnlineStatusService: Status body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print('✅ OnlineStatusService: Status retrieved: ${data['data']}');
        return data['data'];
      } else {
        throw Exception('Failed to get online status: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ OnlineStatusService: Error getting online status: $e');
      rethrow;
    }
  }

  @override
  void dispose() {
    print('♻️ OnlineStatusService: Disposing...');
    _heartbeatTimer?.cancel();
    super.dispose();
  }

  // Debug method to print current status
  void printDebugInfo() {
    print('''
🔍 OnlineStatusService Debug Info:
   Is Online: $_isOnline
   Is Initialized: $_isInitialized
   Last Update: $_lastOnlineUpdate
   Update Count: $_updateCount
   Last Error: $_lastError
   Has Token: ${_token != null}
   Heartbeat Running: ${_heartbeatTimer != null}
''');
  }
}