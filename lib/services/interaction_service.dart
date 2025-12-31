// services/interaction_service.dart
import 'dart:async';
import 'package:http/http.dart' as http;
import 'dart:convert';

class InteractionService {
  final String baseUrl = 'https://mash.lethuhambo.co.za/api';
  String? _token;
  
  // Track view timers
  final Map<String, DateTime> _viewStartTimes = {};
  final Map<String, Timer> _viewTimers = {};
  
  void setToken(String token) {
    _token = token;
  }

  /// Start tracking a post view
  void startViewTracking(String postId, {bool isVideo = false}) {
    _viewStartTimes[postId] = DateTime.now();
    
    // Auto-track after minimum view time (3 seconds for images, 5 for videos)
    final minViewTime = isVideo ? 5 : 3;
    _viewTimers[postId]?.cancel();
    _viewTimers[postId] = Timer(Duration(seconds: minViewTime), () {
      // This ensures minimum engagement before tracking
    });
  }

  /// End tracking and send view data
  Future<void> endViewTracking(
    String postId, {
    bool completed = false,
    double scrollDepth = 1.0,
  }) async {
    if (!_viewStartTimes.containsKey(postId)) return;
    
    final startTime = _viewStartTimes[postId]!;
    final duration = DateTime.now().difference(startTime).inSeconds;
    
    // Only track if viewed for at least 1 second
    if (duration >= 1) {
      await trackView(
        postId: postId,
        viewDuration: duration,
        completed: completed,
        scrollDepth: scrollDepth,
      );
    }
    
    _viewStartTimes.remove(postId);
    _viewTimers[postId]?.cancel();
    _viewTimers.remove(postId);
  }

  /// Track a post view
  Future<Map<String, dynamic>> trackView({
    required String postId,
    required int viewDuration,
    bool completed = false,
    double? scrollDepth,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/interactions/track-view'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
        body: json.encode({
          'post_id': postId,
          'view_duration': viewDuration,
          'completed': completed,
          'scroll_depth': scrollDepth,
        }),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      return {'success': false};
    } catch (e) {
      print('Error tracking view: $e');
      return {'success': false};
    }
  }

  /// Track a skip (quick scroll past)
  Future<Map<String, dynamic>> trackSkip(String postId, {int viewDuration = 0}) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/interactions/track-skip'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
        body: json.encode({
          'post_id': postId,
          'view_duration': viewDuration,
        }),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      return {'success': false};
    } catch (e) {
      print('Error tracking skip: $e');
      return {'success': false};
    }
  }

  /// Track a save/bookmark
  Future<Map<String, dynamic>> trackSave(String postId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/interactions/track-save'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
        body: json.encode({
          'post_id': postId,
        }),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      return {'success': false};
    } catch (e) {
      print('Error tracking save: $e');
      return {'success': false};
    }
  }

  /// Track profile visit
  Future<Map<String, dynamic>> trackProfileVisit(
    String visitedUserId, {
    int? visitDuration,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/interactions/track-profile-visit'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
        body: json.encode({
          'visited_user_id': visitedUserId,
          'visit_duration': visitDuration,
        }),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      return {'success': false};
    } catch (e) {
      print('Error tracking profile visit: $e');
      return {'success': false};
    }
  }

  /// Track search query
  Future<Map<String, dynamic>> trackSearch(
    String query, {
    String category = 'all',
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/interactions/track-search'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
        body: json.encode({
          'query': query,
          'category': category,
        }),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      return {'success': false};
    } catch (e) {
      print('Error tracking search: $e');
      return {'success': false};
    }
  }

  /// Track hide/report
  Future<Map<String, dynamic>> trackHide(String postId) async {
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/interactions/track-hide'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
        body: json.encode({
          'post_id': postId,
        }),
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      return {'success': false};
    } catch (e) {
      print('Error tracking hide: $e');
      return {'success': false};
    }
  }

  /// Get user interaction statistics
  Future<Map<String, dynamic>> getInteractionStats({int days = 30}) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/interactions/stats?days=$days'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        return json.decode(response.body);
      }
      return {'success': false};
    } catch (e) {
      print('Error getting interaction stats: $e');
      return {'success': false};
    }
  }

  /// Cleanup timers
  void dispose() {
    for (var timer in _viewTimers.values) {
      timer.cancel();
    }
    _viewTimers.clear();
    _viewStartTimes.clear();
  }
}