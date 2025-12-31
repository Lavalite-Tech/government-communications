// services/following_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class FollowingService {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String? _token;
  
  // Cache following IDs to avoid repeated API calls
  Set<String>? _cachedFollowingIds;
  DateTime? _lastFetchTime;
  static const Duration CACHE_DURATION = Duration(minutes: 5);

  Future<Map<String, String>> _getHeaders() async {
    if (_token == null) {
      _token = await _storage.read(key: "auth_token");
    }
    
    return {
      "Accept": "application/json",
      "Content-Type": "application/json",
      if (_token != null) "Authorization": "Bearer $_token",
    };
  }

  /// Get user's following IDs with caching
  Future<Set<String>> getFollowingIds({bool forceRefresh = false}) async {
    try {
      // Return cached data if available and fresh
      if (!forceRefresh && 
          _cachedFollowingIds != null && 
          _lastFetchTime != null &&
          DateTime.now().difference(_lastFetchTime!) < CACHE_DURATION) {
        print('📱 FollowingService: Using cached following IDs (${_cachedFollowingIds!.length})');
        return _cachedFollowingIds!;
      }

      print('📱 FollowingService: Fetching following IDs from API...');
      
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/feed/following-ids'),
        headers: headers,
      );

      print('📱 FollowingService: Response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['status'] == 'success') {
          final followingIds = (data['data']['following_ids'] as List)
              .map((id) => id.toString())
              .toSet();
          
          // Update cache
          _cachedFollowingIds = followingIds;
          _lastFetchTime = DateTime.now();
          
          print('✅ FollowingService: Fetched ${followingIds.length} following IDs');
          return followingIds;
        }
      } else if (response.statusCode == 401) {
        throw Exception("Session expired");
      }

      throw Exception("Failed to load following IDs");
    } catch (e) {
      print('❌ FollowingService: Error fetching following IDs: $e');
      
      // Return cached data if available, even if expired
      if (_cachedFollowingIds != null) {
        print('⚠️ FollowingService: Returning stale cache due to error');
        return _cachedFollowingIds!;
      }
      
      return {};
    }
  }

  /// Add user to following list (optimistic update)
  void addFollowing(String userId) {
    if (_cachedFollowingIds != null) {
      _cachedFollowingIds!.add(userId);
      print('➕ FollowingService: Added $userId to following (optimistic)');
    }
  }

  /// Remove user from following list (optimistic update)
  void removeFollowing(String userId) {
    if (_cachedFollowingIds != null) {
      _cachedFollowingIds!.remove(userId);
      print('➖ FollowingService: Removed $userId from following (optimistic)');
    }
  }

  /// Clear cache (useful for logout or refresh)
  void clearCache() {
    _cachedFollowingIds = null;
    _lastFetchTime = null;
    print('🗑️ FollowingService: Cache cleared');
  }

  /// Check if user is being followed
  bool isFollowing(String userId) {
    return _cachedFollowingIds?.contains(userId) ?? false;
  }

  /// Get feed statistics
  Future<Map<String, dynamic>> getFeedStats() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/feed/stats'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['status'] == 'success') {
          return data['data'];
        }
      }

      throw Exception("Failed to load feed stats");
    } catch (e) {
      print('❌ Error fetching feed stats: $e');
      return {};
    }
  }

  /// Sync token
  void syncToken(String token) {
    _token = token;
    print('🔐 FollowingService: Token synced');
  }
}