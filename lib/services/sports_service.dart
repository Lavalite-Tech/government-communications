// services/sports_service.dart
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/fixture_model.dart';
import '../models/sports_comment_model.dart';

class SportsService extends ChangeNotifier {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String? _token;
  bool _isInitialized = false;

  bool get isAuthenticated => _token != null && _token!.isNotEmpty;
  bool get isInitialized => _isInitialized;

  SportsService() {
    _initializeService();
  }

  Future<void> _initializeService() async {
    await _loadToken();
    _isInitialized = true;
    notifyListeners();
  }

  void setToken(String? token) {
    _token = token?.isEmpty == true ? null : token;
    print('SportsService token set: ${_token != null ? "Present" : "Missing"}');
    notifyListeners();
  }

  Map<String, String> get _headers => {
        "Accept": "application/json",
        "Content-Type": "application/json",
        if (_token != null && _token!.isNotEmpty)
          "Authorization": "Bearer $_token",
      };

  Future<void> _loadToken() async {
    try {
      _token = await _storage.read(key: "auth_token");
      print('SportsService loaded token: ${_token != null ? "Present" : "Missing"}');
    } catch (e) {
      print('Error loading token in SportsService: $e');
      _token = null;
    }
  }

  Future<void> syncToken() async {
    await _loadToken();
  }

  // Get fixtures for a specific league and date range
Future<Map<String, dynamic>> getFixtures({
  String? leagueId,  // Make this optional
  String? date,
  String? status, // 'upcoming', 'live', 'finished'
  int page = 1,
}) async {
  if (!_isInitialized) {
    await _initializeService();
  }

  if (!isAuthenticated) {
    throw Exception("User not authenticated");
  }

  try {
    final queryParams = <String, String>{
      if (leagueId != null && leagueId.isNotEmpty) 'league_id': leagueId,
      if (date != null) 'date': date,
      if (status != null) 'status': status,
      'page': page.toString(),
    };

    final uri = Uri.parse('$baseUrl/sports/fixtures')
        .replace(queryParameters: queryParams);

    print('Fetching fixtures: $uri'); // Debug log

    final response = await http.get(uri, headers: _headers);

    print('Response status: ${response.statusCode}'); // Debug log
    print('Response body: ${response.body}'); // Debug log

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    }

    throw Exception("Failed to load fixtures: ${response.statusCode}");
  } catch (e) {
    print('GetFixtures error: $e');
    rethrow;
  }
}

  // Get live fixtures across all leagues
  Future<Map<String, dynamic>> getLiveFixtures({int page = 1}) async {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/sports/fixtures/live?page=$page'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        _token = null;
        await _storage.delete(key: "auth_token");
        throw Exception("Session expired");
      }

      throw Exception("Failed to load live fixtures: ${response.statusCode}");
    } catch (e) {
      print('GetLiveFixtures error: $e');
      rethrow;
    }
  }

  // Get fixture details with statistics
  Future<Map<String, dynamic>> getFixtureDetails(String fixtureId) async {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/sports/fixtures/$fixtureId'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        _token = null;
        await _storage.delete(key: "auth_token");
        throw Exception("Session expired");
      }

      throw Exception("Failed to load fixture details: ${response.statusCode}");
    } catch (e) {
      print('GetFixtureDetails error: $e');
      rethrow;
    }
  }

  // Get available leagues
  Future<Map<String, dynamic>> getLeagues() async {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/sports/leagues'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        _token = null;
        await _storage.delete(key: "auth_token");
        throw Exception("Session expired");
      }

      throw Exception("Failed to load leagues: ${response.statusCode}");
    } catch (e) {
      print('GetLeagues error: $e');
      rethrow;
    }
  }

  // Get team standings for a league
  Future<Map<String, dynamic>> getStandings(String leagueId) async {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/sports/standings/$leagueId'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        _token = null;
        await _storage.delete(key: "auth_token");
        throw Exception("Session expired");
      }

      throw Exception("Failed to load standings: ${response.statusCode}");
    } catch (e) {
      print('GetStandings error: $e');
      rethrow;
    }
  }

  // COMMENTS ON FIXTURES
  
  // Get comments for a fixture
  Future<Map<String, dynamic>> getFixtureComments(
    String fixtureId, {
    int page = 1,
  }) async {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/sports/fixtures/$fixtureId/comments?page=$page'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        _token = null;
        await _storage.delete(key: "auth_token");
        throw Exception("Session expired");
      }

      throw Exception("Failed to load comments: ${response.statusCode}");
    } catch (e) {
      print('GetFixtureComments error: $e');
      rethrow;
    }
  }

  // Add comment to a fixture
  Future<Map<String, dynamic>> addFixtureComment(
    String fixtureId,
    String content, {
    String? parentId,
  }) async {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/sports/fixtures/$fixtureId/comments'),
        headers: _headers,
        body: jsonEncode({
          'content': content,
          if (parentId != null) 'parent_id': parentId,
        }),
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        _token = null;
        await _storage.delete(key: "auth_token");
        throw Exception("Session expired");
      }

      throw Exception("Failed to add comment: ${response.statusCode}");
    } catch (e) {
      print('AddFixtureComment error: $e');
      rethrow;
    }
  }

  // Toggle like on a fixture comment
  Future<Map<String, dynamic>> toggleFixtureCommentLike(
    String commentId,
  ) async {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    try {
      final response = await http.post(
        Uri.parse('$baseUrl/sports/comments/$commentId/like'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        _token = null;
        await _storage.delete(key: "auth_token");
        throw Exception("Session expired");
      }

      throw Exception("Failed to toggle like: ${response.statusCode}");
    } catch (e) {
      print('ToggleFixtureCommentLike error: $e');
      rethrow;
    }
  }

  // Delete a fixture comment
  Future<Map<String, dynamic>> deleteFixtureComment(String commentId) async {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/sports/comments/$commentId'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        _token = null;
        await _storage.delete(key: "auth_token");
        throw Exception("Session expired");
      }

      throw Exception("Failed to delete comment: ${response.statusCode}");
    } catch (e) {
      print('DeleteFixtureComment error: $e');
      rethrow;
    }
  }

  // Search fixtures by team name
  Future<Map<String, dynamic>> searchFixtures(String teamName) async {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/sports/fixtures/search?team=${Uri.encodeComponent(teamName)}'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else if (response.statusCode == 401) {
        _token = null;
        await _storage.delete(key: "auth_token");
        throw Exception("Session expired");
      }

      throw Exception("Failed to search fixtures: ${response.statusCode}");
    } catch (e) {
      print('SearchFixtures error: $e');
      rethrow;
    }
  }

  Future<void> clearToken() async {
    _token = null;
    await _storage.delete(key: "auth_token");
    notifyListeners();
  }

  
}