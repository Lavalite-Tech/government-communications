import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import '../models/hashtag_model.dart';
import '../models/post_model.dart';

class HashtagMentionService extends ChangeNotifier {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  String? _token;

  void setToken(String? token) {
    _token = token;
    print('🔑 HashtagMentionService token set: ${_token?.substring(0, 10)}...');
    notifyListeners();
  }

  Map<String, String> get _headers => {
        "Accept": "application/json",
        "Content-Type": "application/json",
        if (_token != null && _token!.isNotEmpty)
          "Authorization": "Bearer $_token",
      };

  /// Extract hashtags from text
  List<String> extractHashtags(String text) {
    final regex = RegExp(r'#([a-zA-Z0-9_]+)');
    final matches = regex.allMatches(text);
    return matches.map((m) => m.group(1)!).toSet().toList();
  }

  /// Extract mentions from text
  List<String> extractMentions(String text) {
    final regex = RegExp(r'@([a-zA-Z0-9._@]+)');
    final matches = regex.allMatches(text);
    return matches.map((m) => m.group(1)!).toSet().toList();
  }

  /// Get trending hashtags
  Future<List<HashtagModel>> getTrendingHashtags({int limit = 10}) async {
    try {
      print('📡 Fetching trending hashtags...');
      final url = '$baseUrl/hashtags/trending?limit=$limit';
      print('🌐 URL: $url');
      
      final response = await http.get(
        Uri.parse(url),
        headers: _headers,
      );

      print('📥 Response status: ${response.statusCode}');
      print('📥 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          final hashtags = (data['data'] as List)
              .map((h) => HashtagModel.fromJson(h))
              .toList();
          print('✅ Loaded ${hashtags.length} trending hashtags');
          return hashtags;
        }
      }
      print('⚠️ Failed to load trending hashtags');
      return [];
    } catch (e) {
      print('❌ Error getting trending hashtags: $e');
      return [];
    }
  }

  /// Search hashtags
  Future<List<HashtagModel>> searchHashtags(String query, {int limit = 20}) async {
    try {
      print('🔍 HASHTAG SEARCH START');
      print('🔍 Query: "$query"');
      print('🔍 Limit: $limit');
      
      final encodedQuery = Uri.encodeComponent(query);
      final url = '$baseUrl/hashtags/search?q=$encodedQuery&limit=$limit';
      print('🌐 Full URL: $url');
      print('🔑 Headers: $_headers');
      
      final response = await http.get(
        Uri.parse(url),
        headers: _headers,
      );

      print('📥 Response status: ${response.statusCode}');
      print('📥 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('📊 Decoded data: $data');
        
        if (data['status'] == 'success') {
          final hashtagsList = data['data'] as List;
          print('📋 Raw hashtags list: $hashtagsList');
          
          final hashtags = hashtagsList
              .map((h) {
                print('🏷️ Processing hashtag: $h');
                return HashtagModel.fromJson(h);
              })
              .toList();
          
          print('✅ Successfully parsed ${hashtags.length} hashtags');
          for (var h in hashtags) {
            print('   - #${h.name} (${h.usageCount} uses)');
          }
          return hashtags;
        } else {
          print('⚠️ API returned non-success status: ${data['status']}');
        }
      } else {
        print('❌ HTTP Error ${response.statusCode}');
        print('❌ Response: ${response.body}');
      }
      return [];
    } catch (e, stackTrace) {
      print('❌ EXCEPTION in searchHashtags: $e');
      print('❌ Stack trace: $stackTrace');
      return [];
    }
  }

  /// Get posts by hashtag
  Future<List<PostModel>> getPostsByHashtag(String hashtag, {int page = 1}) async {
    try {
      print('📡 Fetching posts for hashtag: #$hashtag (page $page)');
      final url = '$baseUrl/hashtags/$hashtag/posts?page=$page';
      print('🌐 URL: $url');
      
      final response = await http.get(
        Uri.parse(url),
        headers: _headers,
      );

      print('📥 Response status: ${response.statusCode}');
      print('📥 Response body preview: ${response.body.substring(0, response.body.length > 200 ? 200 : response.body.length)}...');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          final postsData = data['data']['data'] as List;
          final posts = postsData.map((p) => PostModel.fromJson(p)).toList();
          print('✅ Loaded ${posts.length} posts for #$hashtag');
          return posts;
        }
      }
      print('⚠️ Failed to load posts for #$hashtag');
      return [];
    } catch (e) {
      print('❌ Error getting posts by hashtag: $e');
      return [];
    }
  }

  /// Toggle follow hashtag
  Future<Map<String, dynamic>> toggleFollowHashtag(String hashtagId) async {
    try {
      print('🔄 Toggling follow for hashtag ID: $hashtagId');
      final url = '$baseUrl/hashtags/$hashtagId/follow';
      print('🌐 URL: $url');
      
      final response = await http.post(
        Uri.parse(url),
        headers: _headers,
      );

      print('📥 Response status: ${response.statusCode}');
      print('📥 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          print('✅ Successfully toggled hashtag follow');
          return {
            'success': true,
            'following': data['data']['following'],
            'message': data['data']['message'],
          };
        }
      }
      print('⚠️ Failed to toggle hashtag follow');
      return {'success': false};
    } catch (e) {
      print('❌ Error toggling hashtag follow: $e');
      return {'success': false};
    }
  }

  /// Get user's followed hashtags
  Future<List<HashtagModel>> getFollowedHashtags() async {
    try {
      print('📡 Fetching followed hashtags...');
      final url = '$baseUrl/hashtags/followed';
      print('🌐 URL: $url');
      
      final response = await http.get(
        Uri.parse(url),
        headers: _headers,
      );

      print('📥 Response status: ${response.statusCode}');
      print('📥 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          final hashtags = (data['data'] as List)
              .map((h) => HashtagModel.fromJson(h))
              .toList();
          print('✅ Loaded ${hashtags.length} followed hashtags');
          return hashtags;
        }
      }
      print('⚠️ Failed to load followed hashtags');
      return [];
    } catch (e) {
      print('❌ Error getting followed hashtags: $e');
      return [];
    }
  }
}