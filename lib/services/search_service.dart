import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/user_model.dart';
import '../models/post_model.dart';
import '../models/hashtag_model.dart';

class SearchService with ChangeNotifier {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String? _token;

  // Search results
  List<UserModel> _userResults = [];
  List<PostModel> _postResults = [];
  List<HashtagModel> _hashtagResults = [];
  
  // Loading states
  bool _isSearchingUsers = false;
  bool _isSearchingPosts = false;
  bool _isSearchingHashtags = false;
  
  String? _error;
  String _lastQuery = '';
  
  // Individual errors for each category
  String? _userError;
  String? _postError;
  String? _hashtagError;

  // Getters
  List<UserModel> get userResults => _userResults;
  List<PostModel> get postResults => _postResults;
  List<HashtagModel> get hashtagResults => _hashtagResults;
  
  bool get isSearchingUsers => _isSearchingUsers;
  bool get isSearchingPosts => _isSearchingPosts;
  bool get isSearchingHashtags => _isSearchingHashtags;
  bool get isSearching => _isSearchingUsers || _isSearchingPosts || _isSearchingHashtags;
  
  String? get error => _error;
  String? get userError => _userError;
  String? get postError => _postError;
  String? get hashtagError => _hashtagError;
  String get lastQuery => _lastQuery;

  Future<Map<String, String>> _getHeaders() async {
    if (_token == null) {
      _token = await _storage.read(key: "auth_token");
      print('🔐 SearchService: Token loaded from storage');
    }
    
    return {
      "Accept": "application/json",
      "Content-Type": "application/json",
      if (_token != null) "Authorization": "Bearer $_token",
    };
  }

  void setToken(String token) {
    _token = token;
    print('🔐 SearchService: Token set');
    notifyListeners();
  }

  /// Search all categories at once
  Future<void> searchAll(String query) async {
    if (query.trim().isEmpty) {
      clearSearch();
      return;
    }

    _lastQuery = query;
    _error = null;
    _userError = null;
    _postError = null;
    _hashtagError = null;
    
    print('\n🔍 ========== STARTING SEARCH ==========');
    print('🔍 Query: "$query"');
    print('🔍 Timestamp: ${DateTime.now()}');

    // Search all categories in parallel
    await Future.wait([
      searchUsers(query),
      searchPosts(query),
      searchHashtags(query),
    ]);

    // Set general error if all searches failed
    if (_userError != null && _postError != null && _hashtagError != null) {
      _error = 'All searches failed';
    }

    print('🔍 ========== SEARCH COMPLETED ==========');
    print('🔍 Users found: ${_userResults.length}');
    print('🔍 Posts found: ${_postResults.length}');
    print('🔍 Hashtags found: ${_hashtagResults.length}\n');
    
    notifyListeners(); // CRITICAL: Notify UI to update
  }

  /// Search users
  Future<void> searchUsers(String query) async {
    if (query.trim().isEmpty) return;

    _isSearchingUsers = true;
    _userError = null;
    notifyListeners();

    try {
      print('👥 Searching users for: "$query"');
      final headers = await _getHeaders();
      
      final uri = Uri.parse('$baseUrl/users/search?q=${Uri.encodeComponent(query)}');
      print('👥 Request URL: $uri');
      
      final response = await http.get(uri, headers: headers);
      
      print('👥 Response status: ${response.statusCode}');
      print('👥 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['status'] == 'success') {
          final List<dynamic> usersData = data['data'] ?? [];
          _userResults = usersData.map((userData) => UserModel.fromJson(userData)).toList();
          print('✅ Found ${_userResults.length} users');
        } else {
          _userError = data['message'] ?? 'User search failed';
          _userResults = [];
          print('❌ User search failed: $_userError');
        }
      } else if (response.statusCode == 401) {
        _userError = 'Session expired';
        _userResults = [];
        print('🔐 Session expired during user search');
      } else {
        _userError = 'Failed to search users (${response.statusCode})';
        _userResults = [];
        print('❌ User search error: ${response.statusCode}');
      }
    } catch (e, stackTrace) {
      print('❌ User search exception: $e');
      print('📚 Stack trace: $stackTrace');
      _userError = 'Error: $e';
      _userResults = [];
    } finally {
      _isSearchingUsers = false;
      notifyListeners();
    }
  }

  /// Search posts
  Future<void> searchPosts(String query) async {
    if (query.trim().isEmpty) return;

    _isSearchingPosts = true;
    _postError = null;
    notifyListeners();

    try {
      print('📝 Searching posts for: "$query"');
      final headers = await _getHeaders();
      
      final uri = Uri.parse('$baseUrl/posts/search?q=${Uri.encodeComponent(query)}');
      print('📝 Request URL: $uri');
      
      final response = await http.get(uri, headers: headers);
      
      print('📝 Response status: ${response.statusCode}');
      print('📝 Response body length: ${response.body.length} chars');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['status'] == 'success') {
          final List<dynamic> postsData = data['data'] ?? [];
          _postResults = postsData.map((postData) => PostModel.fromJson(postData)).toList();
          print('✅ Found ${_postResults.length} posts');
        } else {
          _postError = data['message'] ?? 'Post search failed';
          _postResults = [];
          print('❌ Post search failed: $_postError');
        }
      } else if (response.statusCode == 401) {
        _postError = 'Session expired';
        _postResults = [];
        print('🔐 Session expired during post search');
      } else if (response.statusCode == 404) {
        _postError = 'Post search not available (route not found)';
        _postResults = [];
        print('⚠️ Post search endpoint not found (404) - Add route to api.php');
      } else {
        _postError = 'Failed to search posts (${response.statusCode})';
        _postResults = [];
        print('❌ Post search error: ${response.statusCode}');
      }
    } catch (e, stackTrace) {
      print('❌ Post search exception: $e');
      print('📚 Stack trace: $stackTrace');
      _postError = 'Error: $e';
      _postResults = [];
    } finally {
      _isSearchingPosts = false;
      notifyListeners();
    }
  }

  /// Search hashtags
  Future<void> searchHashtags(String query) async {
    if (query.trim().isEmpty) return;

    _isSearchingHashtags = true;
    _hashtagError = null;
    notifyListeners();

    try {
      print('#️⃣ Searching hashtags for: "$query"');
      final headers = await _getHeaders();
      
      final uri = Uri.parse('$baseUrl/hashtags/search?q=${Uri.encodeComponent(query)}');
      print('#️⃣ Request URL: $uri');
      
      final response = await http.get(uri, headers: headers);
      
      print('#️⃣ Response status: ${response.statusCode}');
      print('#️⃣ Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['status'] == 'success') {
          final List<dynamic> hashtagsData = data['data'] ?? [];
          _hashtagResults = hashtagsData.map((hashtagData) => HashtagModel.fromJson(hashtagData)).toList();
          print('✅ Found ${_hashtagResults.length} hashtags');
        } else {
          _hashtagError = data['message'] ?? 'Hashtag search failed';
          _hashtagResults = [];
          print('❌ Hashtag search failed: $_hashtagError');
        }
      } else if (response.statusCode == 401) {
        _hashtagError = 'Session expired';
        _hashtagResults = [];
        print('🔐 Session expired during hashtag search');
      } else {
        _hashtagError = 'Failed to search hashtags (${response.statusCode})';
        _hashtagResults = [];
        print('❌ Hashtag search error: ${response.statusCode}');
      }
    } catch (e, stackTrace) {
      print('❌ Hashtag search exception: $e');
      print('📚 Stack trace: $stackTrace');
      _hashtagError = 'Error: $e';
      _hashtagResults = [];
    } finally {
      _isSearchingHashtags = false;
      notifyListeners();
    }
  }

  void clearSearch() {
    print('🧹 Clearing search results');
    _userResults = [];
    _postResults = [];
    _hashtagResults = [];
    _error = null;
    _userError = null;
    _postError = null;
    _hashtagError = null;
    _lastQuery = '';
    notifyListeners();
  }
}