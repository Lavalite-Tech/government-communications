// services/user_search_service.dart
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/user_model.dart';

class UserSearchService with ChangeNotifier {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String? _token;

  List<UserModel> _searchResults = [];
  bool _isSearching = false;
  String? _error;

  List<UserModel> get searchResults => _searchResults;
  bool get isSearching => _isSearching;
  String? get error => _error;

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

  void setToken(String token) {
    _token = token;
    notifyListeners();
  }

  Future<List<UserModel>> searchUsers(String query) async {
    if (query.trim().isEmpty) {
      _searchResults = [];
      notifyListeners();
      return [];
    }

    _isSearching = true;
    _error = null;
    notifyListeners();

    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/users/search?q=${Uri.encodeComponent(query)}'),
        headers: headers,
      );

      print('🔍 Search response status: ${response.statusCode}');
      print('🔍 Search response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['status'] == 'success') {
          final List<dynamic> usersData = data['data'] ?? [];
          
          _searchResults = usersData
              .map((userData) => UserModel.fromJson(userData))
              .toList();
          
          print('✅ Found ${_searchResults.length} users');
        } else {
          _error = data['message'] ?? 'Search failed';
          _searchResults = [];
        }
      } else if (response.statusCode == 401) {
        _error = 'Session expired';
        _searchResults = [];
      } else {
        _error = 'Failed to search users';
        _searchResults = [];
      }
    } catch (e) {
      print('❌ Search error: $e');
      _error = e.toString();
      _searchResults = [];
    } finally {
      _isSearching = false;
      notifyListeners();
    }

    return _searchResults;
  }

  void clearSearch() {
    _searchResults = [];
    _error = null;
    notifyListeners();
  }
}