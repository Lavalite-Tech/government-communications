// providers/reels_provider.dart
import 'package:flutter/foundation.dart';
import '../models/reel_model.dart';
import '../services/feed_algorithm_service.dart';
import '../services/reels_service.dart';

class ReelsProvider with ChangeNotifier {
  final ReelService _reelsService = ReelService();
  final FeedAlgorithmService _feedService = FeedAlgorithmService();
  
  List<ReelModel> _reels = [];
  
  bool _isLoading = false;
  String? _error;
  int _currentPage = 1;
  bool _hasMore = true;
  String? _algorithmVersion;

  List<ReelModel> get reels => _reels;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get hasMore => _hasMore;
  String? get algorithmVersion => _algorithmVersion;

  /// Sync token from AuthProvider
  void syncToken(String token) {
    _reelsService.setToken(token);
    _feedService.setToken(token);
    print('🔐 ReelsProvider: Token synced from AuthProvider');
  }

  /// Load reels with personalized ranking from backend
  Future<void> loadReels({bool refresh = false}) async {
    if (_isLoading && !refresh) return;

    try {
      _isLoading = true;
      _error = null;
      
      if (refresh) {
        _currentPage = 1;
        _hasMore = true;
        _reels.clear();
      }

      notifyListeners();

      print('📱 ReelsProvider: Loading personalized reels (page: $_currentPage)');

      // Fetch personalized reels from enhanced algorithm
      final result = await _feedService.getPersonalizedReels(
        page: _currentPage,
        perPage: 20,
      );
      
      if (result['success'] == true) {
        final reelsData = result['reels'] as List;
        final newReels = reelsData.map((json) => ReelModel.fromJson(json)).toList();
        
        print('📱 ReelsProvider: Fetched ${newReels.length} personalized reels');
        print('📱 Algorithm version: ${result['algorithm_version']}');

        if (newReels.isEmpty) {
          _hasMore = false;
        } else {
          if (refresh) {
            _reels = newReels;
          } else {
            _reels.addAll(newReels);
          }
          
          _currentPage++;
          _hasMore = result['has_more'] ?? false;
          _algorithmVersion = result['algorithm_version'];
          
          // Track impressions for the first page
          if (_currentPage == 2) { // Just loaded page 1
            _trackInitialImpressions(newReels);
          }
        }

        _isLoading = false;
        _error = null;
        notifyListeners();
      } else {
        throw Exception(result['error'] ?? 'Failed to load reels');
      }
      
    } catch (e, stackTrace) {
      print('❌ ReelsProvider: Error loading reels: $e');
      print('❌ Stack trace: $stackTrace');
      
      _error = e.toString();
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Track impressions for initial batch of reels
  void _trackInitialImpressions(List<ReelModel> reels) {
    for (int i = 0; i < reels.length && i < 10; i++) {
      _feedService.trackImpression(reels[i].id, i);
    }
  }

  /// Load more reels (pagination)
  Future<void> loadMoreReels() async {
    if (!_hasMore || _isLoading) return;
    await loadReels();
  }

  /// Toggle reaction on a reel with specific reaction type
  Future<void> toggleReaction(String reelId, String reactionType) async {
    try {
      print('❤️ ReelsProvider: Toggling reaction - reelId: $reelId, type: $reactionType');
      
      final result = await _reelsService.toggleReaction(reelId, reactionType);
      
      if (result['success'] == true) {
        // Find and update the reel in the list
        final reelIndex = _reels.indexWhere((r) => r.id == reelId);
        if (reelIndex != -1) {
          // FIXED: Safely parse reactionCounts
          Map<String, int>? parsedReactionCounts;
          if (result['reactionCounts'] != null) {
            final reactionCountsData = result['reactionCounts'];
            if (reactionCountsData is Map) {
              parsedReactionCounts = {};
              reactionCountsData.forEach((key, value) {
                parsedReactionCounts![key.toString()] = _safeParseInt(value);
              });
            }
          }
          
          _reels[reelIndex] = _reels[reelIndex].copyWith(
            isLiked: result['isLiked'] ?? false,
            likes: result['likesCount'] ?? _reels[reelIndex].likes,
            userReaction: result['userReaction'],
            reactionCounts: parsedReactionCounts ?? _reels[reelIndex].reactionCounts,
          );
          
          // Track like action for algorithm learning
          _feedService.trackLike(reelId, reelIndex);
          
          print('✅ Updated reel - userReaction: ${result['userReaction']}');
        }
        
        notifyListeners();
        print('✅ Reel reaction updated successfully');
      } else {
        print('❌ Failed to toggle reaction: ${result['message']}');
        throw Exception(result['message'] ?? 'Failed to toggle reaction');
      }
    } catch (e) {
      print('❌ Error in toggleReaction: $e');
      rethrow;
    }
  }

  /// Helper to safely parse int values
  int _safeParseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }

  /// Toggle like on a reel (legacy method - uses 'like' reaction)
  Future<void> toggleLike(String reelId) async {
    return toggleReaction(reelId, 'like');
  }

  /// Get all reactions for a reel with pagination
  Future<Map<String, dynamic>> getReactions(String reelId, {int page = 1}) async {
    try {
      print('📊 ReelsProvider: Getting reactions for reel: $reelId, page: $page');
      return await _reelsService.getReactions(reelId, page: page);
    } catch (e) {
      print('❌ Error getting reactions: $e');
      return {
        'success': false,
        'message': e.toString(),
        'likes': [],
        'reactionCounts': {},
      };
    }
  }

  /// Get reactions filtered by type
  Future<Map<String, dynamic>> getReactionsByType(
    String reelId,
    String reactionType, {
    int page = 1,
  }) async {
    try {
      print('📊 ReelsProvider: Getting $reactionType reactions for reel: $reelId, page: $page');
      return await _reelsService.getReactionsByType(reelId, reactionType, page: page);
    } catch (e) {
      print('❌ Error getting reactions by type: $e');
      return {
        'success': false,
        'message': e.toString(),
        'likes': [],
      };
    }
  }

  /// Record view for a reel
  Future<void> recordView(String reelId, int duration, {bool completed = false}) async {
    try {
      await _reelsService.recordView(reelId);
      
      // Track view for algorithm
      final index = _reels.indexWhere((r) => r.id == reelId);
      _feedService.trackView(reelId, duration, completed: completed);
      
      // Update view count locally
      if (index != -1) {
        _reels[index] = _reels[index].copyWith(
          views: _reels[index].views + 1,
        );
        notifyListeners();
      }
    } catch (e) {
      print('❌ Error recording view: $e');
      // Don't rethrow - views are not critical
    }
  }

  /// Track skip (user scrolled past quickly)
  void trackSkip(String reelId, int duration) {
    final index = _reels.indexWhere((r) => r.id == reelId);
    if (index != -1) {
      _feedService.trackSkip(reelId, index, duration);
    }
  }

  /// Track comment action
  void trackComment(String reelId) {
    final index = _reels.indexWhere((r) => r.id == reelId);
    if (index != -1) {
      _feedService.trackComment(reelId, index);
    }
  }

  /// Track share action
  void trackShare(String reelId) {
    final index = _reels.indexWhere((r) => r.id == reelId);
    if (index != -1) {
      _feedService.trackShare(reelId, index);
    }
  }

  /// Track hide action
  void trackHide(String reelId) {
    final index = _reels.indexWhere((r) => r.id == reelId);
    if (index != -1) {
      _feedService.trackHide(reelId, index);
      
      // Remove from local feed
      _reels.removeAt(index);
      notifyListeners();
    }
  }

  /// Update a specific reel in the feed
  void updateReel(ReelModel updatedReel) {
    final index = _reels.indexWhere((r) => r.id == updatedReel.id);
    if (index != -1) {
      _reels[index] = updatedReel;
      notifyListeners();
    }
  }

  /// Get comments for a reel
  Future<Map<String, dynamic>> getComments(String reelId, {int page = 1}) async {
    try {
      return await _reelsService.getComments(reelId, page: page);
    } catch (e) {
      print('❌ Error getting comments: $e');
      rethrow;
    }
  }

  /// Get comment count for a reel
  Future<int> getCommentCount(String reelId) async {
    try {
      return await _reelsService.getCommentCount(reelId);
    } catch (e) {
      print('❌ Error getting comment count: $e');
      return 0;
    }
  }

  /// Add comment to a reel
  Future<void> addComment(String reelId, String content, {String? parentId}) async {
    try {
      await _reelsService.addComment(reelId, content, parentId: parentId);
      
      // Track comment action
      trackComment(reelId);
      
      // Update comment count locally
      final index = _reels.indexWhere((r) => r.id == reelId);
      if (index != -1) {
        _reels[index] = _reels[index].copyWith(
          comments: _reels[index].comments + 1,
        );
        notifyListeners();
      }
    } catch (e) {
      print('❌ Error adding comment: $e');
      rethrow;
    }
  }

  /// Add comment with voice note
  Future<Map<String, dynamic>> addCommentWithVoiceNote(
    String reelId,
    String filePath,
    int duration, {
    String? parentId,
  }) async {
    try {
      final result = await _reelsService.addCommentWithVoiceNote(
        reelId,
        filePath,
        duration,
        parentId: parentId,
      );
      
      // Track comment action
      trackComment(reelId);
      
      // Update comment count locally
      final index = _reels.indexWhere((r) => r.id == reelId);
      if (index != -1) {
        _reels[index] = _reels[index].copyWith(
          comments: _reels[index].comments + 1,
        );
        notifyListeners();
      }
      
      return result;
    } catch (e) {
      print('❌ Error adding voice note comment: $e');
      rethrow;
    }
  }

  /// Delete a comment
  Future<Map<String, dynamic>> deleteComment(String commentId) async {
    try {
      print('🗑️ ReelsProvider: Deleting comment: $commentId');
      
      final result = await _reelsService.deleteComment(commentId);
      
      if (result['success']) {
        print('✅ ReelsProvider: Comment deleted successfully');
      } else {
        print('❌ ReelsProvider: Failed to delete comment: ${result['message']}');
      }
      
      return result;
    } catch (e) {
      print('❌ ReelsProvider: Error in deleteComment: $e');
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }

  /// Get feed statistics
  Future<Map<String, dynamic>> getFeedStats() async {
    try {
      return await _feedService.getFeedStats();
    } catch (e) {
      print('❌ Error getting feed stats: $e');
      return {'success': false};
    }
  }

  /// Get algorithm insights
  Future<Map<String, dynamic>> getAlgorithmInsights() async {
    try {
      return await _feedService.getAlgorithmInsights();
    } catch (e) {
      print('❌ Error getting algorithm insights: $e');
      return {'success': false};
    }
  }

  /// Clear all data
  void clear() {
    _reels.clear();
    _currentPage = 1;
    _hasMore = true;
    _error = null;
    _algorithmVersion = null;
    notifyListeners();
  }

  /// Dispose
  @override
  void dispose() {
    _feedService.dispose();
    super.dispose();
  }
}