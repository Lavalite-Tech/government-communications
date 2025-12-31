// services/reels_preloader_service.dart
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';
import '../models/reel_model.dart';
import 'reels_service.dart';

class ReelsPreloaderService extends ChangeNotifier {
  final ReelService _reelsService;
  
  // Cache configuration
  static const int PRELOAD_BUFFER_SIZE = 4; // Number of reels to preload ahead
  static const int INITIAL_PRELOAD_COUNT = 4; // Initial preload before opening screen
  static const int MAX_CACHE_SIZE = 15; // Maximum cached reels
  
  // State tracking
  final List<ReelModel> _reelsBuffer = [];
  final Map<String, VideoPlayerController> _videoControllers = {};
  final Map<String, String> _cachedVideoFiles = {}; // reelId -> local file path
  final Set<String> _downloadingReels = {};
  final Set<String> _downloadedReels = {};
  
  int _currentPage = 1;
  bool _hasMoreReels = true;
  bool _isLoadingPage = false;
  bool _isInitialized = false;
  
  // Getters
  List<ReelModel> get reelsBuffer => List.unmodifiable(_reelsBuffer);
  bool get isInitialized => _isInitialized;
  bool get hasMoreReels => _hasMoreReels;
  Map<String, VideoPlayerController> get videoControllers => _videoControllers;
  
  ReelsPreloaderService(this._reelsService);

  /// Initialize preloader - call this when app starts
  Future<void> initialize() async {
    if (_isInitialized) return;
    
    print('🎬 ReelsPreloader: Initializing...');
    
    try {
      // Clear old cache on startup
      await _clearOldCache();
      
      // Load initial batch of reels
      await _loadInitialReels();
      
      _isInitialized = true;
      print('✅ ReelsPreloader: Initialized with ${_reelsBuffer.length} reels');
      notifyListeners();
    } catch (e) {
      print('❌ ReelsPreloader: Initialization error: $e');
      _isInitialized = false;
    }
  }

  /// Load initial batch of reels (before user opens reels screen)
  Future<void> _loadInitialReels() async {
    print('🎬 ReelsPreloader: Loading initial batch...');
    
    try {
      final reels = await _reelsService.getReels(page: 1);
      
      if (reels.isNotEmpty) {
        _reelsBuffer.addAll(reels as Iterable<ReelModel>);
        _currentPage = 1;
        _hasMoreReels = reels.length >= 10; // Assuming 10 reels per page
        
        // Start preloading videos in background
        _preloadReelsInBackground(0, INITIAL_PRELOAD_COUNT);
        
        print('✅ ReelsPreloader: Loaded ${reels.length} initial reels');
      }
    } catch (e) {
      print('❌ ReelsPreloader: Error loading initial reels: $e');
    }
  }

  /// Get reel at specific index (loads more if needed)
  Future<ReelModel?> getReelAt(int index) async {
    // If we're near the end of buffer, load more
    if (index >= _reelsBuffer.length - PRELOAD_BUFFER_SIZE) {
      await _loadMoreReels();
    }
    
    // Ensure we have the reel
    if (index >= _reelsBuffer.length) {
      return null;
    }
    
    final reel = _reelsBuffer[index];
    
    // Trigger preloading for upcoming reels
    _preloadReelsInBackground(index, index + PRELOAD_BUFFER_SIZE);
    
    return reel;
  }

  /// Load more reels from API
  Future<void> _loadMoreReels() async {
    if (_isLoadingPage || !_hasMoreReels) return;
    
    _isLoadingPage = true;
    print('🎬 ReelsPreloader: Loading page ${_currentPage + 1}...');
    
    try {
      final newReels = await _reelsService.getReels(page: _currentPage + 1);
      
      if (newReels.isNotEmpty) {
        _reelsBuffer.addAll(newReels as Iterable<ReelModel>);
        _currentPage++;
        _hasMoreReels = newReels.length >= 10;
        
        // Cleanup old cache if buffer is too large
        if (_reelsBuffer.length > MAX_CACHE_SIZE) {
          await _cleanupOldReels();
        }
        
        notifyListeners();
        print('✅ ReelsPreloader: Added ${newReels.length} reels. Total: ${_reelsBuffer.length}');
      } else {
        _hasMoreReels = false;
        print('🎬 ReelsPreloader: No more reels available');
      }
    } catch (e) {
      print('❌ ReelsPreloader: Error loading more reels: $e');
    } finally {
      _isLoadingPage = false;
    }
  }

  /// Preload reels in background (download videos and initialize controllers)
  void _preloadReelsInBackground(int startIndex, int endIndex) {
    final actualEndIndex = endIndex.clamp(0, _reelsBuffer.length);
    
    for (int i = startIndex; i < actualEndIndex; i++) {
      final reel = _reelsBuffer[i];
      
      // Skip if already downloaded or downloading
      if (_downloadedReels.contains(reel.id) || 
          _downloadingReels.contains(reel.id)) {
        continue;
      }
      
      // Start download in background
      _downloadAndCacheReel(reel);
    }
  }

  /// Download and cache a single reel video
  Future<void> _downloadAndCacheReel(ReelModel reel) async {
    if (_downloadingReels.contains(reel.id)) return;
    
    _downloadingReels.add(reel.id);
    
    try {
      print('📥 ReelsPreloader: Downloading reel ${reel.id}...');
      
      // Download video file
      final localPath = await _downloadVideo(reel.videoUrl, reel.id);
      
      if (localPath != null) {
        _cachedVideoFiles[reel.id] = localPath;
        _downloadedReels.add(reel.id);
        
        // Initialize video controller
        await _initializeVideoController(reel.id, localPath);
        
        print('✅ ReelsPreloader: Cached reel ${reel.id}');
      }
    } catch (e) {
      print('❌ ReelsPreloader: Error downloading reel ${reel.id}: $e');
    } finally {
      _downloadingReels.remove(reel.id);
    }
  }

  /// Download video file to local storage
  Future<String?> _downloadVideo(String videoUrl, String reelId) async {
    try {
      final response = await http.get(Uri.parse(videoUrl));
      
      if (response.statusCode == 200) {
        final directory = await getTemporaryDirectory();
        final cacheDir = Directory('${directory.path}/reels_cache');
        
        if (!await cacheDir.exists()) {
          await cacheDir.create(recursive: true);
        }
        
        final filePath = '${cacheDir.path}/$reelId.mp4';
        final file = File(filePath);
        await file.writeAsBytes(response.bodyBytes);
        
        print('📥 ReelsPreloader: Downloaded ${response.bodyBytes.length} bytes to $filePath');
        return filePath;
      }
    } catch (e) {
      print('❌ ReelsPreloader: Download error: $e');
    }
    
    return null;
  }

  /// Initialize video player controller
  Future<void> _initializeVideoController(String reelId, String localPath) async {
    try {
      // Don't create controller if it already exists
      if (_videoControllers.containsKey(reelId)) {
        return;
      }
      
      final controller = VideoPlayerController.file(File(localPath));
      await controller.initialize();
      
      // Set to loop
      controller.setLooping(true);
      
      _videoControllers[reelId] = controller;
      
      print('🎬 ReelsPreloader: Initialized controller for reel $reelId');
    } catch (e) {
      print('❌ ReelsPreloader: Error initializing controller: $e');
    }
  }

  /// Get video controller for a reel (creates if doesn't exist)
  Future<VideoPlayerController?> getVideoController(String reelId) async {
    // Return existing controller if available
    if (_videoControllers.containsKey(reelId)) {
      return _videoControllers[reelId];
    }
    
    // Check if we have cached file
    if (_cachedVideoFiles.containsKey(reelId)) {
      await _initializeVideoController(reelId, _cachedVideoFiles[reelId]!);
      return _videoControllers[reelId];
    }
    
    // If not cached, find the reel and cache it
    final reel = _reelsBuffer.firstWhere(
      (r) => r.id == reelId,
      orElse: () => _reelsBuffer.first,
    );
    
    await _downloadAndCacheReel(reel);
    return _videoControllers[reelId];
  }

  /// Get local file path for a reel (returns null if not cached)
  String? getCachedVideoPath(String reelId) {
    return _cachedVideoFiles[reelId];
  }

  /// Check if reel is cached
  bool isReelCached(String reelId) {
    return _cachedVideoFiles.containsKey(reelId);
  }

  /// Cleanup old reels to manage storage
  Future<void> _cleanupOldReels() async {
    if (_reelsBuffer.length <= MAX_CACHE_SIZE) return;
    
    print('🧹 ReelsPreloader: Cleaning up old reels...');
    
    // Remove oldest reels
    final reelsToRemove = _reelsBuffer.length - MAX_CACHE_SIZE;
    final removedReels = _reelsBuffer.sublist(0, reelsToRemove);
    
    for (final reel in removedReels) {
      await _removeReelCache(reel.id);
    }
    
    _reelsBuffer.removeRange(0, reelsToRemove);
    
    print('🧹 ReelsPreloader: Cleaned up $reelsToRemove reels');
  }

  /// Remove cache for specific reel
  Future<void> _removeReelCache(String reelId) async {
    try {
      // Dispose controller
      if (_videoControllers.containsKey(reelId)) {
        await _videoControllers[reelId]?.dispose();
        _videoControllers.remove(reelId);
      }
      
      // Delete cached file
      if (_cachedVideoFiles.containsKey(reelId)) {
        final filePath = _cachedVideoFiles[reelId]!;
        final file = File(filePath);
        if (await file.exists()) {
          await file.delete();
        }
        _cachedVideoFiles.remove(reelId);
      }
      
      _downloadedReels.remove(reelId);
    } catch (e) {
      print('❌ ReelsPreloader: Error removing cache: $e');
    }
  }

  /// Clear all old cache files
  Future<void> _clearOldCache() async {
    try {
      final directory = await getTemporaryDirectory();
      final cacheDir = Directory('${directory.path}/reels_cache');
      
      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
        print('🧹 ReelsPreloader: Cleared old cache');
      }
    } catch (e) {
      print('❌ ReelsPreloader: Error clearing cache: $e');
    }
  }

  /// Pause all video controllers
  void pauseAll() {
    for (final controller in _videoControllers.values) {
      if (controller.value.isPlaying) {
        controller.pause();
      }
    }
  }

  /// Refresh reels (pull to refresh)
  Future<void> refresh() async {
    print('🔄 ReelsPreloader: Refreshing reels...');
    
    try {
      // Clear current buffer
      for (final reel in _reelsBuffer) {
        await _removeReelCache(reel.id);
      }
      _reelsBuffer.clear();
      
      // Reset state
      _currentPage = 1;
      _hasMoreReels = true;
      
      // Load fresh reels
      await _loadInitialReels();
      
      notifyListeners();
      print('✅ ReelsPreloader: Refreshed successfully');
    } catch (e) {
      print('❌ ReelsPreloader: Refresh error: $e');
    }
  }

  /// Get cache statistics
  Map<String, dynamic> getCacheStats() {
    return {
      'total_reels': _reelsBuffer.length,
      'cached_reels': _cachedVideoFiles.length,
      'downloading': _downloadingReels.length,
      'controllers': _videoControllers.length,
      'current_page': _currentPage,
      'has_more': _hasMoreReels,
    };
  }

  @override
  void dispose() {
    // Dispose all controllers
    for (final controller in _videoControllers.values) {
      controller.dispose();
    }
    _videoControllers.clear();
    
    // Clear cache
    _clearOldCache();
    
    super.dispose();
  }
}