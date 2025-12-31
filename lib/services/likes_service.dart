// services/likes_service.dart - COMPLETE FIXED VERSION
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter/material.dart';

class LikesService extends ChangeNotifier {
  static const String baseUrl = 'https://mash.lethuhambo.co.za/api';
  String? _token;

  void setToken(String token) {
    _token = token;
    print('🔐 LikesService: Token set');
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  /// Toggle reaction on a post
  Future<Map<String, dynamic>> toggleReaction(
    String postId, 
    String reactionType,
  ) async {
    try {
      print('❤️ LikesService: Toggling reaction - postId: $postId, type: $reactionType');
      
      final response = await http.post(
        Uri.parse('$baseUrl/posts/$postId/react'),
        headers: _headers,
        body: json.encode({'reaction_type': reactionType}),
      );

      print('❤️ Response status: ${response.statusCode}');
      print('❤️ Response body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = json.decode(response.body);
        final responseData = data['data'] as Map<String, dynamic>;
        
        return {
          'success': true,
          'isLiked': _safeParseBool(responseData['is_liked']),
          'userReaction': _cleanReactionType(responseData['user_reaction']),
          'likesCount': _safeParseInt(responseData['likes_count']),
          'reactionCounts': _parseReactionCounts(responseData['reaction_counts']),
          'message': data['message'] ?? 'Success',
        };
      } else {
        final errorData = json.decode(response.body);
        return {
          'success': false,
          'message': errorData['message'] ?? 'Failed to toggle reaction',
        };
      }
    } catch (e) {
      print('❌ Error toggling reaction: $e');
      return {
        'success': false,
        'message': 'Network error: $e',
      };
    }
  }

  /// Parse reaction counts - handle both string and int values
  Map<String, int> _parseReactionCounts(dynamic reactionCountsData) {
    if (reactionCountsData == null) return {};
    
    final Map<String, int> result = {};
    
    if (reactionCountsData is Map) {
      reactionCountsData.forEach((key, value) {
        if (value != null) {
          // Clean the key (fix backend typo)
          String cleanKey = key.toString();
          if (cleanKey == 'llike') cleanKey = 'like';
          
          // Convert to int whether it's string or int
          result[cleanKey] = _safeParseInt(value);
        }
      });
    }
    
    return result;
  }

  /// Clean reaction type (remove typos from backend)
  String? _cleanReactionType(dynamic value) {
    if (value == null) return null;
    String reactionType = value.toString();
    
    // Fix backend typo: "llike" -> "like"
    if (reactionType == 'llike') {
      return 'like';
    }
    
    return reactionType;
  }

  /// Safely parse any value to int
  int _safeParseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }

  /// Safely parse any value to bool
  bool _safeParseBool(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is String) return value.toLowerCase() == 'true' || value == '1';
    if (value is int) return value == 1;
    return false;
  }

  /// Legacy method for simple like (calls toggleReaction with 'like')
  Future<Map<String, dynamic>> toggleLike(String postId) async {
    return toggleReaction(postId, 'like');
  }

  /// Get all reactions for a post
  Future<Map<String, dynamic>> getReactions(String postId, {int page = 1}) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/posts/$postId/reactions?page=$page'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        return {
          'success': true,
          'likes': data['data']['likes']['data'] ?? [],
          'reactionCounts': _parseReactionCounts(data['data']['reaction_counts']),
          'hasMore': data['data']['likes']['current_page'] < 
                     data['data']['likes']['last_page'],
          'currentPage': data['data']['likes']['current_page'],
        };
      } else {
        return {
          'success': false,
          'message': 'Failed to fetch reactions',
          'likes': [],
          'reactionCounts': {},
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Network error: $e',
        'likes': [],
        'reactionCounts': {},
      };
    }
  }

  /// Get reactions filtered by type
  Future<Map<String, dynamic>> getReactionsByType(
    String postId,
    String reactionType, {
    int page = 1,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/posts/$postId/reactions/by-type?reaction_type=$reactionType&page=$page'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'likes': data['data']['data'] ?? [],
          'hasMore': data['data']['current_page'] < data['data']['last_page'],
          'currentPage': data['data']['current_page'],
        };
      } else {
        return {
          'success': false,
          'message': 'Failed to fetch reactions',
          'likes': [],
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Network error: $e',
        'likes': [],
      };
    }
  }
}