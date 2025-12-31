// services/story_reactions_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart';

class StoryReactionsService extends ChangeNotifier {
  static const String baseUrl = 'https://mash.lethuhambo.co.za/api';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  bool _isLoading = false;

  bool get isLoading => _isLoading;

  Future<Map<String, String>> _getHeaders({bool isJson = false}) async {
    final token = await _storage.read(key: "auth_token");
    final headers = {
      "Accept": "application/json",
      if (token != null) "Authorization": "Bearer $token",
    };
    if (isJson) headers["Content-Type"] = "application/json";
    return headers;
  }

  Future<Map<String, dynamic>> toggleReaction(String storyId, String reactionType) async {
    try {
      print('❤️ StoryReactionsService: Toggling reaction - storyId: $storyId, type: $reactionType');
      
      _setLoading(true);

      final headers = await _getHeaders(isJson: true);
      
      // Check if we have a token
      if (!headers.containsKey('Authorization')) {
        throw Exception('No authentication token found. Please log in again.');
      }

      final response = await http.post(
        Uri.parse('$baseUrl/stories/$storyId/react'),
        headers: headers,
        body: json.encode({
          'reaction_type': reactionType,
        }),
      );

      print('❤️ Response status: ${response.statusCode}');
      print('❤️ Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        // FIXED: Handle the response format correctly
        final responseData = data['data'] ?? {};
        
        // Handle both "total_reactions" and "total__reactions" (with double underscore)
        final totalReactions = _safeParseInt(
          responseData['total_reactions'] ?? 
          responseData['total__reactions'] ?? // Handle the typo in API response
          0
        );
        
        // Handle reaction counts - ensure it's always a Map<String, int>
        final rawReactionCounts = responseData['reaction_counts'];
        Map<String, int> reactionCounts = {};
        
        if (rawReactionCounts is Map) {
          reactionCounts = _convertToIntMap(rawReactionCounts);
        } else if (rawReactionCounts is List) {
          // If it's an empty array, convert to empty map
          reactionCounts = {};
        }
        
        _setLoading(false);
        notifyListeners();
        
        return {
          'success': true,
          'isReacted': responseData['is_reacted'] ?? false,
          'userReaction': responseData['user_reaction'],
          'totalReactions': totalReactions,
          'reactionCounts': reactionCounts,
        };
      } else if (response.statusCode == 401) {
        throw Exception('Authentication failed. Please log in again.');
      } else {
        final errorData = json.decode(response.body);
        throw Exception(errorData['message'] ?? 'Failed to toggle reaction');
      }
    } catch (e) {
      _setLoading(false);
      notifyListeners();
      print('❌ Story reaction error: $e');
      rethrow;
    }
  }

  // Helper method to safely parse integers from various types
  int _safeParseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }

  // Helper method to convert any map to Map<String, int>
  Map<String, int> _convertToIntMap(dynamic map) {
    final Map<String, int> result = {};
    
    if (map is Map) {
      map.forEach((key, value) {
        final String stringKey = key.toString();
        result[stringKey] = _safeParseInt(value);
      });
    }
    
    return result;
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  Future<Map<String, dynamic>> getStoryReactions(String storyId) async {
    try {
      _setLoading(true);

      final headers = await _getHeaders();
      
      // Check if we have a token
      if (!headers.containsKey('Authorization')) {
        throw Exception('No authentication token found. Please log in again.');
      }

      final response = await http.get(
        Uri.parse('$baseUrl/stories/$storyId/reactions'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final responseData = data['data'] ?? {};
        
        // FIXED: Handle the response format for get reactions too
        final totalReactions = _safeParseInt(
          responseData['total_reactions'] ?? 
          responseData['total__reactions'] ?? 
          0
        );
        
        final rawReactionCounts = responseData['reaction_counts'];
        Map<String, int> reactionCounts = {};
        
        if (rawReactionCounts is Map) {
          reactionCounts = _convertToIntMap(rawReactionCounts);
        } else if (rawReactionCounts is List) {
          reactionCounts = {};
        }
        
        _setLoading(false);
        notifyListeners();
        
        return {
          'success': true,
          'reactions': responseData['reactions'] ?? [],
          'reactionCounts': reactionCounts,
          'totalReactions': totalReactions,
        };
      } else if (response.statusCode == 401) {
        throw Exception('Authentication failed. Please log in again.');
      } else {
        throw Exception('Failed to fetch story reactions');
      }
    } catch (e) {
      _setLoading(false);
      notifyListeners();
      print('❌ Get story reactions error: $e');
      rethrow;
    }
  }
}