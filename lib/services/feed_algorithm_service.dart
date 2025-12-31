// services/feed_algorithm_service.dart
import 'dart:async';
import 'package:http/http.dart' as http;
import 'dart:convert';

class FeedAlgorithmService {
  final String baseUrl = 'https://mash.lethuhambo.co.za/api';
  String? _token;
  
  // Track impressions for online learning
  final List<Map<String, dynamic>> _impressionQueue = [];
  Timer? _batchTimer;
  
  void setToken(String token) {
    _token = token;
  }

  /// Get personalized feed with enhanced algorithm
  Future<Map<String, dynamic>> getPersonalizedFeed({
    int page = 1,
    int perPage = 20,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/feed/personalized?page=$page&per_page=$perPage'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'posts': data['data']['posts'],
          'current_page': data['data']['current_page'],
          'has_more': data['data']['has_more'],
          'algorithm_version': data['data']['algorithm_version'],
        };
      }
      
      return {'success': false, 'error': 'Failed to load feed'};
    } catch (e) {
      print('Error getting personalized feed: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Get personalized reels
  Future<Map<String, dynamic>> getPersonalizedReels({
    int page = 1,
    int perPage = 20,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/feed/personalized/reels?page=$page&per_page=$perPage'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
      );

      print('🎯 Request URL: $baseUrl/feed/personalized-reels?page=$page&per_page=$perPage');
print('🔐 Token: $_token');
print('📡 Status: ${response.statusCode}');
print('🧾 Body: ${response.body}');


      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'reels': data['data']['reels'],
          'current_page': data['data']['current_page'],
          'has_more': data['data']['has_more'],
        };
      }
      
      return {'success': false, 'error': 'Failed to load reels'};
    } catch (e) {
      print('Error getting personalized reels: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Record user feedback for online learning
  Future<void> recordFeedback({
    required String postId,
    required String action,
    int? duration,
    int? position,
  }) async {
    try {
      // Add to queue for batch processing
      _impressionQueue.add({
        'post_id': postId,
        'action': action,
        'duration': duration,
        'position': position,
        'timestamp': DateTime.now().toIso8601String(),
      });

      // Start batch timer if not already running
      _batchTimer ??= Timer(const Duration(seconds: 5), _sendBatchFeedback);

      // Also send immediately for important actions
      if (['like', 'comment', 'share', 'hide'].contains(action)) {
        await _sendFeedback(postId, action, duration, position);
      }
    } catch (e) {
      print('Error recording feedback: $e');
    }
  }

  /// Send individual feedback
  Future<void> _sendFeedback(
    String postId,
    String action,
    int? duration,
    int? position,
  ) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/feed/feedback'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
        body: json.encode({
          'post_id': postId,
          'action': action,
          'duration': duration,
          'position': position,
        }),
      );
    } catch (e) {
      print('Error sending feedback: $e');
    }
  }

  /// Send batch feedback
  Future<void> _sendBatchFeedback() async {
    if (_impressionQueue.isEmpty) return;

    try {
      final batch = List<Map<String, dynamic>>.from(_impressionQueue);
      _impressionQueue.clear();

      await http.post(
        Uri.parse('$baseUrl/feed/batch-feedback'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
        body: json.encode({'interactions': batch}),
      );
    } catch (e) {
      print('Error sending batch feedback: $e');
    } finally {
      _batchTimer?.cancel();
      _batchTimer = null;
    }
  }

  /// Get feed statistics
  Future<Map<String, dynamic>> getFeedStats() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/feed/stats'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'stats': data['data'],
        };
      }
      
      return {'success': false};
    } catch (e) {
      print('Error getting feed stats: $e');
      return {'success': false};
    }
  }

  /// Get algorithm insights (for transparency)
  Future<Map<String, dynamic>> getAlgorithmInsights() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/feed/insights'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'insights': data['data'],
        };
      }
      
      return {'success': false};
    } catch (e) {
      print('Error getting algorithm insights: $e');
      return {'success': false};
    }
  }

  /// Track post impression (when it appears in feed)
  void trackImpression(String postId, int position) {
    recordFeedback(
      postId: postId,
      action: 'impression',
      position: position,
    );
  }

  /// Track post view (when user actually views it)
  void trackView(String postId, int duration, {bool completed = false}) {
    recordFeedback(
      postId: postId,
      action: completed ? 'completed_view' : 'view',
      duration: duration,
    );
  }

  /// Track skip (user scrolled past quickly)
  void trackSkip(String postId, int position, int duration) {
    recordFeedback(
      postId: postId,
      action: 'skip',
      duration: duration,
      position: position,
    );
  }

  /// Track engagement actions
  void trackLike(String postId, int position) {
    recordFeedback(postId: postId, action: 'like', position: position);
  }

  void trackComment(String postId, int position) {
    recordFeedback(postId: postId, action: 'comment', position: position);
  }

  void trackShare(String postId, int position) {
    recordFeedback(postId: postId, action: 'share', position: position);
  }

  void trackSave(String postId, int position) {
    recordFeedback(postId: postId, action: 'save', position: position);
  }

  void trackHide(String postId, int position) {
    recordFeedback(postId: postId, action: 'hide', position: position);
  }

  /// Cleanup
  void dispose() {
    _batchTimer?.cancel();
    _sendBatchFeedback(); // Send any remaining feedback
  }
}




  final String baseUrl = 'https://mash.lethuhambo.co.za/api';
  String? _token;
  
  // Track impressions for online learning
  final List<Map<String, dynamic>> _impressionQueue = [];
  Timer? _batchTimer;
  
  void setToken(String token) {
    _token = token;
  }

  /// Get personalized feed with enhanced algorithm
  Future<Map<String, dynamic>> getPersonalizedFeed({
    int page = 1,
    int perPage = 20,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/feed/personalized?page=$page&per_page=$perPage'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'posts': data['data']['posts'],
          'current_page': data['data']['current_page'],
          'has_more': data['data']['has_more'],
          'algorithm_version': data['data']['algorithm_version'],
        };
      }
      
      return {'success': false, 'error': 'Failed to load feed'};
    } catch (e) {
      print('Error getting personalized feed: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Get personalized reels
  Future<Map<String, dynamic>> getPersonalizedReels({
    int page = 1,
    int perPage = 20,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/feed/personalized-reels?page=$page&per_page=$perPage'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'reels': data['data']['reels'],
          'current_page': data['data']['current_page'],
          'has_more': data['data']['has_more'],
        };
      }
      
      return {'success': false, 'error': 'Failed to load reels'};
    } catch (e) {
      print('Error getting personalized reels: $e');
      return {'success': false, 'error': e.toString()};
    }
  }

  /// Record user feedback for online learning
  Future<void> recordFeedback({
    required String postId,
    required String action,
    int? duration,
    int? position,
  }) async {
    try {
      // Add to queue for batch processing
      _impressionQueue.add({
        'post_id': postId,
        'action': action,
        'duration': duration,
        'position': position,
        'timestamp': DateTime.now().toIso8601String(),
      });

      // Start batch timer if not already running
      _batchTimer ??= Timer(const Duration(seconds: 5), _sendBatchFeedback);

      // Also send immediately for important actions
      if (['like', 'comment', 'share', 'hide'].contains(action)) {
        await _sendFeedback(postId, action, duration, position);
      }
    } catch (e) {
      print('Error recording feedback: $e');
    }
  }

  /// Send individual feedback
  Future<void> _sendFeedback(
    String postId,
    String action,
    int? duration,
    int? position,
  ) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/feed/feedback'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
        body: json.encode({
          'post_id': postId,
          'action': action,
          'duration': duration,
          'position': position,
        }),
      );
    } catch (e) {
      print('Error sending feedback: $e');
    }
  }

  /// Send batch feedback
  Future<void> _sendBatchFeedback() async {
    if (_impressionQueue.isEmpty) return;

    try {
      final batch = List<Map<String, dynamic>>.from(_impressionQueue);
      _impressionQueue.clear();

      await http.post(
        Uri.parse('$baseUrl/feed/batch-feedback'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
        body: json.encode({'interactions': batch}),
      );
    } catch (e) {
      print('Error sending batch feedback: $e');
    } finally {
      _batchTimer?.cancel();
      _batchTimer = null;
    }
  }

  /// Get feed statistics
  Future<Map<String, dynamic>> getFeedStats() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/feed/stats'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'stats': data['data'],
        };
      }
      
      return {'success': false};
    } catch (e) {
      print('Error getting feed stats: $e');
      return {'success': false};
    }
  }

  /// Get algorithm insights (for transparency)
  Future<Map<String, dynamic>> getAlgorithmInsights() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/feed/insights'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'insights': data['data'],
        };
      }
      
      return {'success': false};
    } catch (e) {
      print('Error getting algorithm insights: $e');
      return {'success': false};
    }
  }

  /// Track post impression (when it appears in feed)
  void trackImpression(String postId, int position) {
    recordFeedback(
      postId: postId,
      action: 'impression',
      position: position,
    );
  }

  /// Track post view (when user actually views it)
  void trackView(String postId, int duration, {bool completed = false}) {
    recordFeedback(
      postId: postId,
      action: completed ? 'completed_view' : 'view',
      duration: duration,
    );
  }

  /// Track skip (user scrolled past quickly)
  void trackSkip(String postId, int position, int duration) {
    recordFeedback(
      postId: postId,
      action: 'skip',
      duration: duration,
      position: position,
    );
  }

  /// Track engagement actions
  void trackLike(String postId, int position) {
    recordFeedback(postId: postId, action: 'like', position: position);
  }

  void trackComment(String postId, int position) {
    recordFeedback(postId: postId, action: 'comment', position: position);
  }

  void trackShare(String postId, int position) {
    recordFeedback(postId: postId, action: 'share', position: position);
  }

  void trackSave(String postId, int position) {
    recordFeedback(postId: postId, action: 'save', position: position);
  }

  void trackHide(String postId, int position) {
    recordFeedback(postId: postId, action: 'hide', position: position);
  }

  /// Cleanup
  void dispose() {
    _batchTimer?.cancel();
    _sendBatchFeedback(); // Send any remaining feedback
  }


/// Enhanced feed widget helper
class FeedTracker {
  final FeedAlgorithmService _feedService;
  final Map<String, DateTime> _viewStartTimes = {};
  final Map<String, bool> _impressionTracked = {};

  FeedTracker(this._feedService);

  /// Track when a post enters the viewport
  void onPostVisible(String postId, int position) {
    // Track impression (only once per session)
    if (!_impressionTracked.containsKey(postId)) {
      _feedService.trackImpression(postId, position);
      _impressionTracked[postId] = true;
    }

    // Start view timer
    _viewStartTimes[postId] = DateTime.now();
  }

  /// Track when a post leaves the viewport
  void onPostInvisible(String postId, int position) {
    if (!_viewStartTimes.containsKey(postId)) return;

    final viewDuration = DateTime.now()
        .difference(_viewStartTimes[postId]!)
        .inSeconds;

    // Classify as skip if viewed < 3 seconds
    if (viewDuration < 3) {
      _feedService.trackSkip(postId, position, viewDuration);
    } else {
      // Track as proper view
      _feedService.trackView(postId, viewDuration);
    }

    _viewStartTimes.remove(postId);
  }

  /// Track video completion
  void onVideoCompleted(String postId, int duration) {
    _feedService.trackView(postId, duration, completed: true);
  }

  /// Track engagement
  void onLike(String postId, int position) {
    _feedService.trackLike(postId, position);
  }

  void onComment(String postId, int position) {
    _feedService.trackComment(postId, position);
  }

  void onShare(String postId, int position) {
    _feedService.trackShare(postId, position);
  }

  void onSave(String postId, int position) {
    _feedService.trackSave(postId, position);
  }

  void onHide(String postId, int position) {
    _feedService.trackHide(postId, position);
  }

  /// Cleanup
  void dispose() {
    _viewStartTimes.clear();
    _impressionTracked.clear();
  }
}

/// Widget visibility detector helper
/// Use with VisibilityDetector package
class PostVisibilityHandler {
  final FeedTracker tracker;
  final String postId;
  final int position;
  
  double _lastVisibleFraction = 0.0;
  static const double _visibilityThreshold = 0.5; // 50% visible

  PostVisibilityHandler({
    required this.tracker,
    required this.postId,
    required this.position,
  });

  void onVisibilityChanged(double visibleFraction) {
    final wasVisible = _lastVisibleFraction >= _visibilityThreshold;
    final isVisible = visibleFraction >= _visibilityThreshold;

    if (!wasVisible && isVisible) {
      // Post became visible
      tracker.onPostVisible(postId, position);
    } else if (wasVisible && !isVisible) {
      // Post became invisible
      tracker.onPostInvisible(postId, position);
    }

    _lastVisibleFraction = visibleFraction;
  }
}