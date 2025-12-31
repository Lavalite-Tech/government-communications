// screens/reels_screen.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:video_player/video_player.dart';
import 'package:provider/provider.dart';
import '../models/reel_model.dart';
import '../providers/reels_provider.dart';
import '../services/feed_algorithm_service.dart';
import '../services/reels_preloader_service.dart';
import '../services/reels_service.dart';
import '../services/video_processing_service.dart';
import '../providers/auth_provider.dart';
import '../services/voice_recording_service.dart';
import '../utils/image_helper.dart';
import '../utils/permission_helper.dart';
import '../screens/profile_screen.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../widgets/voice_note_player.dart';
import 'create_reel_screen.dart';
import '../widgets/download_progress_overlay.dart';

class ReelsScreen extends StatefulWidget {
  const ReelsScreen({Key? key}) : super(key: key);
  @override
  State<ReelsScreen> createState() => _ReelsScreenState();
}

// Replace your _ReelsScreenState with this fixed version

class _ReelsScreenState extends State<ReelsScreen> {
  final PageController _pageController = PageController();
  late final ReelsProvider _reelsProvider;
  late final FeedAlgorithmService _feedService;
  ReelsPreloaderService? _preloaderService;
  
  // Track view times
  final Map<String, DateTime> _viewStartTimes = {};
  int _currentIndex = 0;
  bool _isInitializing = true;

  @override
  void initState() {
    super.initState();
    _reelsProvider = Provider.of<ReelsProvider>(context, listen: false);
    _feedService = FeedAlgorithmService();
    
    // Sync token
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final token = authProvider.getToken();
    if (token != null) {
      _reelsProvider.syncToken(token);
      _feedService.setToken(token);
    }

    // Initialize everything
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _initializeReelsScreen();
    });
    
    _pageController.addListener(_onPageChanged);
  }

  Future<void> _initializeReelsScreen() async {
    try {
      print('🎬 ReelsScreen: Starting initialization...');
      
      // Try to get preloader service
      try {
        _preloaderService = Provider.of<ReelsPreloaderService>(context, listen: false);
        
        // Initialize preloader if not already initialized
        if (_preloaderService != null && !_preloaderService!.isInitialized) {
          print('🎬 Initializing preloader...');
          await _preloaderService!.initialize();
          print('✅ Preloader initialized with ${_preloaderService!.reelsBuffer.length} reels');
        }
      } catch (e) {
        print('⚠️ Preloader not available: $e');
        _preloaderService = null;
      }
      
      // Load reels normally
      print('📡 Loading reels from provider...');
      await _reelsProvider.loadReels();
      
      print('✅ Reels loaded: ${_reelsProvider.reels.length} reels available');
      
      // Set isInitializing to false and start tracking
      if (mounted) {
        setState(() {
          _isInitializing = false;
        });
        
        // Start tracking first view immediately
        if (_reelsProvider.reels.isNotEmpty) {
          _startCurrentView();
        }
      }
      
    } catch (e) {
      print('❌ ReelsScreen initialization error: $e');
      setState(() {
        _isInitializing = false;
      });
    }
  }

  @override
  void dispose() {
    _endCurrentView();
    _feedService.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged() {
  final currentPage = _pageController.page?.round() ?? 0;
  
  print('📄 Page changed to: $currentPage, previous: $_currentIndex');
  
  // Load more reels when approaching the end
  if (currentPage >= _reelsProvider.reels.length - 2 && 
      !_reelsProvider.isLoading && 
      _reelsProvider.hasMore) {
    _reelsProvider.loadMoreReels();
    
    // Trigger preloader if available
    if (_preloaderService != null) {
      _preloaderService!.getReelAt(currentPage + 3);
    }
  }
  
  // Track view change - CRITICAL FIX: Use setState to ensure rebuild
  if (_currentIndex != currentPage) {
    print('🔄 View change: $_currentIndex -> $currentPage');
    _endCurrentView();
    
    setState(() {
      _currentIndex = currentPage;
    });
    
    _startCurrentView();
    
    // Force rebuild of previous and current items
    if (mounted) {
      setState(() {});
    }
  }
}

  void _startCurrentView() {
    if (_currentIndex < _reelsProvider.reels.length) {
      final reel = _reelsProvider.reels[_currentIndex];
      _viewStartTimes[reel.id] = DateTime.now();
      _feedService.trackImpression(reel.id, _currentIndex);
      
      print('👁️ Starting view for reel: ${reel.id} at index: $_currentIndex');
      
      // Preload next reels if preloader available
      if (_preloaderService != null) {
        print('📥 Preloading upcoming reels...');
        for (int i = _currentIndex; i < _currentIndex + 4; i++) {
          _preloaderService!.getReelAt(i);
        }
      }
    }
  }

  void _endCurrentView() {
    if (_currentIndex < _reelsProvider.reels.length) {
      final reel = _reelsProvider.reels[_currentIndex];
      final startTime = _viewStartTimes[reel.id];
      
      if (startTime != null) {
        final duration = DateTime.now().difference(startTime).inSeconds;
        
        if (duration < 2) {
          _feedService.trackSkip(reel.id, _currentIndex, duration);
        } else {
          _feedService.trackView(reel.id, duration, completed: duration >= 10);
        }
        
        _viewStartTimes.remove(reel.id);
      }
    }
  }

  Future<void> _refresh() async {
    if (_preloaderService != null) {
      await _preloaderService!.refresh();
    }
    await _reelsProvider.loadReels(refresh: true);
    
    // Reset to first reel
    if (_reelsProvider.reels.isNotEmpty) {
      _currentIndex = 0;
      _pageController.jumpToPage(0);
      _startCurrentView();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Consumer<ReelsProvider>(
        builder: (context, provider, child) {
          // Show loading for initial load
          if (_isInitializing || (provider.isLoading && provider.reels.isEmpty)) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.white),
                  SizedBox(height: 16),
                  Text('Loading scrolls...', style: TextStyle(color: Colors.white)),
                ],
              ),
            );
          }

          if (provider.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, size: 60, color: Colors.red),
                  const SizedBox(height: 16),
                  const Text('Error loading scrolls', 
                    style: TextStyle(color: Colors.white, fontSize: 18)),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(provider.error!, 
                      style: TextStyle(color: Colors.grey.shade400), 
                      textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () async {
                      await _initializeReelsScreen();
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            );
          }

          if (provider.reels.isEmpty) {
            return _buildEmptyState();
          }

          print('🏗️ Building PageView with ${provider.reels.length} reels, currentIndex: $_currentIndex');

          return RefreshIndicator(
            onRefresh: _refresh,
            child: PageView.builder(
              controller: _pageController,
              scrollDirection: Axis.vertical,
              itemCount: provider.reels.length,
              onPageChanged: (index) {
                // Additional tracking if needed
                print('📄 Page changed to: $index');
              },
              itemBuilder: (context, index) {
                final reel = provider.reels[index];
                // CRITICAL FIX: Ensure isActive is calculated correctly
                final isActive = index == _currentIndex && !_isInitializing;
                
                print('🎬 Building ReelItem for index: $index, isActive: $isActive, currentIndex: $_currentIndex, reelId: ${reel.id}');
                
                return ReelItem(
                  key: ValueKey('reel_${reel.id}_$index'), // Add index to key for better rebuilds
                  reel: reel,
                  isActive: isActive,
                  position: index,
                  feedService: _feedService,
                  onLikeChanged: (isLiked, newLikeCount) {
                    final updated = reel.copyWith(
                      isLiked: isLiked, 
                      likes: newLikeCount
                    );
                    provider.updateReel(updated);
                  },
                  onCommentCountChanged: (count) {
                    final updated = reel.copyWith(comments: count);
                    provider.updateReel(updated);
                  },
                  onHide: () {
                    _feedService.trackHide(reel.id, index);
                  },
                  onRefresh: _refresh,
                );
                
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.video_library_outlined, size: 80, 
            color: Colors.grey.shade600),
          const SizedBox(height: 16),
          Text('No scrolls available', 
            style: TextStyle(fontSize: 18, color: Colors.grey.shade400)),
          const SizedBox(height: 8),
          Text('Check back later', 
            style: TextStyle(color: Colors.grey.shade600)),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () async {
              await _initializeReelsScreen();
            },
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh'),
          ),
        ],
      ),
    );
  }
}


// UPDATED ReelItem to include tracking
class ReelItem extends StatefulWidget {
  final ReelModel reel;
  final bool isActive;
  final int position;
  final FeedAlgorithmService feedService;
  final Function(bool, int) onLikeChanged;
  final Function(int) onCommentCountChanged;
  final VoidCallback onHide;
  final VoidCallback onRefresh;

  const ReelItem({
    Key? key,
    required this.reel,
    required this.isActive,
    required this.position,
    required this.feedService,
    required this.onLikeChanged,
    required this.onCommentCountChanged,
    required this.onHide,
    required this.onRefresh,
  }) : super(key: key);

  @override
  State<ReelItem> createState() => _ReelItemState();
}

class _ReelItemState extends State<ReelItem> {
  bool _showReactionPicker = false;
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _isLiking = false;
  bool _showHeart = false;
  bool _isDownloading = false;
  
  ReelsPreloaderService? _preloaderService;

  @override
  void initState() {
    super.initState();
    
    // Try to get preloader service (may not be available)
    try {
      _preloaderService = Provider.of<ReelsPreloaderService>(context, listen: false);
    } catch (e) {
      print('⚠️ Preloader not available for reel ${widget.reel.id}');
      _preloaderService = null;
    }
    
    _initializeVideo();
  }

  @override
void didUpdateWidget(ReelItem old) {
  super.didUpdateWidget(old);
  
  // CRITICAL FIX: Handle active state changes properly with better logging
  if (widget.isActive != old.isActive) {
    print('🔄 Reel ${widget.reel.id} active state changed: ${old.isActive} -> ${widget.isActive}');
    
    if (widget.isActive) {
      print('🎬 Reel ${widget.reel.id} became active - playing video');
      _playVideo();
    } else {
      print('⏸️ Reel ${widget.reel.id} became inactive - pausing video');
      _pauseVideo();
    }
  }
  
  // Handle reel changes
  if (widget.reel.id != old.reel.id) {
    print('🔄 Reel changed from ${old.reel.id} to ${widget.reel.id}');
    _initializeVideo();
  }
}

  @override
void dispose() {
  // Only dispose if not using preloader's controller
  final isPreloadedController = _preloaderService?.videoControllers[widget.reel.id] == _controller;
  if (!isPreloadedController) {
    _controller?.dispose();
  }
  super.dispose();
}

  // FIXED: Separate play method with better state checking
void _playVideo() {
  if (_controller != null && _isInitialized && mounted) {
    if (!_controller!.value.isPlaying) {
      print('▶️ Playing video for reel: ${widget.reel.id}');
      _controller!.play().then((_) {
        print('✅ Video started playing for reel: ${widget.reel.id}');
      }).catchError((e) {
        print('❌ Error playing video for reel ${widget.reel.id}: $e');
      });
    } else {
      print('ℹ️ Video already playing for reel: ${widget.reel.id}');
    }
  } else {
    print('⏳ Video not ready to play for reel: ${widget.reel.id}, initialized: $_isInitialized, controller: ${_controller != null}, mounted: $mounted');
  }
}

  // FIXED: Separate pause method with better state checking
void _pauseVideo() {
  if (_controller != null && _controller!.value.isPlaying && mounted) {
    print('⏸️ Pausing video for reel: ${widget.reel.id}');
    _controller!.pause().then((_) {
      print('✅ Video paused for reel: ${widget.reel.id}');
    }).catchError((e) {
      print('❌ Error pausing video for reel ${widget.reel.id}: $e');
    });
  }
}

  Future<void> _initializeVideo() async {
  try {
    print('🎬 Initializing video for reel: ${widget.reel.id}, isActive: ${widget.isActive}');
    
    // Clear any existing controller that's not from preloader
    if (_preloaderService?.videoControllers[widget.reel.id] != _controller) {
      _controller?.dispose();
    }

    // Try to get preloaded controller first
    if (_preloaderService != null) {
      try {
        final preloadedController = await _preloaderService!.getVideoController(widget.reel.id);
        
        if (preloadedController != null) {
          print('✅ Using preloaded controller for reel: ${widget.reel.id}');
          _controller = preloadedController;
          
          if (mounted) {
            setState(() => _isInitialized = true);
            
            // CRITICAL: Use post-frame callback to ensure widget is fully built
            if (widget.isActive) {
              print('🎯 Auto-playing preloaded video for reel: ${widget.reel.id}');
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && widget.isActive && _controller != null && _isInitialized) {
                  _playVideo();
                }
              });
            }
          }
          return;
        }
      } catch (e) {
        print('⚠️ Preloaded controller failed: $e');
      }
    }
    
    // Fallback: Load from network
    print('📡 Loading from network for reel: ${widget.reel.id}');
    _controller = VideoPlayerController.networkUrl(
      Uri.parse(widget.reel.videoUrl)
    );
    
    await _controller!.initialize();
    _controller!.setLooping(true);
    
    if (mounted) {
      setState(() => _isInitialized = true);
      
      // CRITICAL: Use post-frame callback for network videos too
      if (widget.isActive) {
        print('🎯 Auto-playing newly initialized network video for reel: ${widget.reel.id}');
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && widget.isActive && _controller != null && _isInitialized) {
            _playVideo();
          }
        });
      } else {
        print('✅ Video initialized (not active) for reel: ${widget.reel.id}');
      }
    }
  } catch (e) {
    print('❌ Video init error for reel ${widget.reel.id}: $e');
    if (mounted) {
      setState(() => _isInitialized = false);
    }
  }
}

  void _togglePlayPause() {
    if (!_isInitialized || _controller == null) return;
    
    if (_controller!.value.isPlaying) {
      _pauseVideo();
    } else {
      _playVideo();
    }
    setState(() {}); // Refresh UI
  }

  Future<void> _handleReaction(String reactionType) async {
    if (_isLiking) return;
    
    setState(() {
      _isLiking = true;
      _showHeart = true;
      Future.delayed(const Duration(milliseconds: 800), () {
        if (mounted) setState(() => _showHeart = false);
      });
    });

    try {
      final reelsProvider = Provider.of<ReelsProvider>(context, listen: false);
      await reelsProvider.toggleReaction(widget.reel.id, reactionType);
    } catch (e) {
      print('Reaction error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to react: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLiking = false);
      }
    }
  }

  void _debugVideoState() {
  if (_controller != null) {
    print('🎬 Video State for ${widget.reel.id}:');
    print('   - Initialized: $_isInitialized');
    print('   - Is Playing: ${_controller!.value.isPlaying}');
    print('   - Is Active: ${widget.isActive}');
    print('   - Has Error: ${_controller!.value.hasError}');
    print('   - Duration: ${_controller!.value.duration}');
  } else {
    print('🎬 No controller for ${widget.reel.id}');
  }
}

  Future<void> _toggleLike() async {
    await _handleReaction('like');
  }

  

  

  Widget _buildActionButton({
  required IconData icon,
  required String label,
  Color color = Colors.white,
  required VoidCallback onTap,
  bool showReactionPicker = false,
}) {
  if (showReactionPicker) {
    // Use Stack to overlay reaction picker without affecting layout
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        // The actual button (always in same position)
        GestureDetector(
          onTap: onTap,
          onLongPress: () {
            print('🎯 Long press detected - showing reactions');
            if (mounted) {
              setState(() => _showReactionPicker = true);
            }
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color, size: 32),
              if (label.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  widget.reel.userReaction != null 
                      ? _getReactionEmoji(widget.reel.userReaction!) 
                      : label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        
        // Reaction picker positioned absolutely to the left
        if (_showReactionPicker)
          Positioned(
            right: 60, // Position to the left of the button
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.95),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: Colors.white.withOpacity(0.3), 
                  width: 1.5
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildReactionIcon('❤️', 'like'),
                  const SizedBox(width: 4),
                  _buildReactionIcon('😂', 'haha'),
                  const SizedBox(width: 4),
                  _buildReactionIcon('😮', 'wow'),
                  const SizedBox(width: 4),
                  _buildReactionIcon('😢', 'sad'),
                  const SizedBox(width: 4),
                  _buildReactionIcon('😡', 'angry'),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // Standard action button (unchanged)
  return GestureDetector(
    onTap: onTap,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: 32),
        if (label.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    ),
  );
}

// Add this helper method to build reaction icons (like in stories)
Widget _buildReactionIcon(String emoji, String reactionType) {
  return GestureDetector(
    onTap: () async {
      print('🎯 Reaction tapped: $reactionType');
      // Close the picker first
      setState(() => _showReactionPicker = false);
      // Then handle the reaction
      await _handleReaction(reactionType);
    },
    child: Container(
      padding: const EdgeInsets.all(8),
      child: Text(
        emoji,
        style: const TextStyle(fontSize: 28),
      ),
    ),
  );
}

// Add this helper to get emoji from reaction type (like in stories)
String _getReactionEmoji(String reactionType) {
  switch (reactionType.toLowerCase()) {
    case 'like':
      return '❤️';
    case 'haha':
      return '😂';
    case 'wow':
      return '😮';
    case 'sad':
      return '😢';
    case 'angry':
      return '😡';
    default:
      return '❤️';
  }
}

// CRITICAL FIX: Update your build method's gesture detector to handle dismissal
@override
Widget build(BuildContext context) {
  final authProvider = Provider.of<AuthProvider>(context, listen: false);
  final currentUserId = authProvider.user?['id']?.toString();
  final isOwnReel = currentUserId == widget.reel.user.id.toString();

  return GestureDetector(
    // This top-level detector handles dismissal when tapping the video area
    onTap: () {
      if (_showReactionPicker) {
        print('🎯 Dismissing reactions via video tap');
        setState(() => _showReactionPicker = false);
      } else {
        _togglePlayPause();
      }
    },
    onDoubleTap: _toggleLike,
    child: Stack(
      fit: StackFit.expand,
      children: [
        // Video player
        if (_isInitialized && _controller != null)
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: _controller!.value.size.width,
              height: _controller!.value.size.height,
              child: VideoPlayer(_controller!),
            ),
          )
        else
          Container(
            color: Colors.black,
            child: const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          ),
        
        // Play/Pause icon
        if (_isInitialized && _controller != null && !_controller!.value.isPlaying)
          Center(
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.5),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 50,
              ),
            ),
          ),
        
        // Bottom gradient
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: Container(
            height: 200,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.transparent,
                  Colors.black.withOpacity(0.8),
                ],
              ),
            ),
          ),
        ),
        
        // Heart animation
        if (_showHeart)
          const Center(
            child: Icon(
              Icons.favorite,
              color: Colors.red,
              size: 120,
            ),
          ),
        
        // UI overlays (header, user info, action buttons)
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Header
                Row(
  mainAxisAlignment: MainAxisAlignment.spaceBetween,
  children: [
    Row(
      children: const [
        FaIcon(
          FontAwesomeIcons.scroll,
          color: Colors.white,
          size: 24,
        ),
        SizedBox(width: 8),
        Text(
          'Scrolls',
          style: TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),

    IconButton(
      icon: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.camera_alt,
          color: Colors.white,
          size: 24,
        ),
      ),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const CreateReelScreen(),
          ),
        ).then((value) {
          if (value == true) {
            widget.onRefresh();
          }
        });
      },
      tooltip: 'Create Scroll',
    ),
  ],
),

                
                // Bottom section with user info and actions
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // User info section (left side)
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ProfileScreen(
                                  userId: widget.reel.user.id.toString(),
                                ),
                              ),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 20,
                                  backgroundImage: NetworkImage(
                                    ImageHelper.getProfileImageUrl(
                                      widget.reel.user.profileImage,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  widget.reel.user.name,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                if (!isOwnReel) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      border: Border.all(color: Colors.white),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: const Text(
                                      'Follow',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (widget.reel.content.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              widget.reel.content,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                Icons.remove_red_eye,
                                color: Colors.white.withOpacity(0.8),
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${_formatCount(widget.reel.views)} views',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.8),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    
                    // Action buttons (right side) - Wrapped to prevent tap dismissal
                    GestureDetector(
                      // This prevents taps on action buttons from bubbling up to video tap handler
                      onTap: () {},
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Like button with reaction support
                          _buildActionButton(
                            icon: widget.reel.userReaction != null
                                ? Icons.favorite
                                : (widget.reel.isLiked
                                    ? Icons.favorite
                                    : Icons.favorite_border),
                            label: _formatCount(widget.reel.likes),
                            color: widget.reel.isLiked || widget.reel.userReaction != null
                                ? Colors.red
                                : Colors.white,
                            onTap: _toggleLike,
                            showReactionPicker: true,
                          ),
                          const SizedBox(height: 20),
                          _buildActionButton(
                            icon: Icons.comment,
                            label: _formatCount(widget.reel.comments),
                            onTap: _showComments,
                          ),
                          const SizedBox(height: 20),
                          _buildActionButton(
                            icon: Icons.share,
                            label: _formatCount(widget.reel.shares),
                            onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Share feature coming soon')),
                            ),
                          ),
                          const SizedBox(height: 20),
                          _buildActionButton(
                            icon: Icons.more_vert,
                            label: '',
                            onTap: _showMoreOptions,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

  String _formatCount(int count) {
    if (count < 1000) return count.toString();
    if (count < 1000000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '${(count / 1000000).toStringAsFixed(1)}M';
  }


  // In reels_screen.dart, replace _downloadReel method:

Future<void> _downloadReel() async {
  if (_isDownloading) return;
  
  final hasPermission = await PermissionHelper.requestStoragePermission(context);
  if (!hasPermission) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Storage permission is required'),
          backgroundColor: Colors.red,
          action: SnackBarAction(
            label: 'Settings',
            textColor: Colors.white,
            onPressed: () => openAppSettings(),
          ),
        ),
      );
    }
    return;
  }

  setState(() => _isDownloading = true);
  
  final downloadManager = DownloadManager();
  downloadManager.showDownloadProgress(context);

  try {
    final fileName = 'Mash_Reel_${DateTime.now().millisecondsSinceEpoch}.mp4';
    
    // ✅ Use the updated VideoProcessingService (now MediaStore compliant)
    await VideoProcessingService.downloadVideoOnly(
      videoUrl: widget.reel.videoUrl,
      fileName: fileName,
      onProgress: (progress) {
        downloadManager.updateProgress(progress);
      },
    );

    downloadManager.completeDownload();
    
  } catch (e) {
    print('Download error: $e');
    downloadManager.showError();
  } finally {
    setState(() => _isDownloading = false);
  }
}

void _showComments() {
  print('🎯 DEBUG: _showComments called for reel: ${widget.reel.id}');
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => ReelCommentsSheet(
      reelId: widget.reel.id,
      onCommentCountChanged: widget.onCommentCountChanged,
    ),
  );
}

void _showMoreOptions() {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.black87,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20))
    ),
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12), 
            width: 40, 
            height: 4, 
            decoration: BoxDecoration(
              color: Colors.grey.shade600, 
              borderRadius: BorderRadius.circular(2)
            )
          ),
          _buildOptionTile(
            icon: Icons.download, 
            title: 'Download Reel', 
            subtitle: 'Save to your device', 
            onTap: () { 
              Navigator.pop(context); 
              _downloadReel(); 
            }
          ),
          _buildOptionTile(
            icon: Icons.share, 
            title: 'Share', 
            onTap: () { 
              Navigator.pop(context); 
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Share feature coming soon'))
              ); 
            }
          ),
          _buildOptionTile(
            icon: Icons.flag_outlined, 
            title: 'Report', 
            onTap: () { 
              Navigator.pop(context); 
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Report feature coming soon'))
              ); 
            }
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

Widget _buildOptionTile({
  required IconData icon, 
  required String title, 
  String? subtitle, 
  required VoidCallback onTap
}) {
  return ListTile(
    leading: Icon(icon, color: Colors.white),
    title: Text(title, style: const TextStyle(color: Colors.white)),
    subtitle: subtitle != null 
        ? Text(subtitle, style: TextStyle(color: Colors.grey.shade400, fontSize: 12)) 
        : null,
    onTap: onTap,
  );
}
}





// ==================== COMMENTS SHEET (FULLY FIXED) ====================

class ReelCommentsSheet extends StatefulWidget {
  final String reelId;
  final Function(int) onCommentCountChanged;

  const ReelCommentsSheet({Key? key, required this.reelId, required this.onCommentCountChanged}) : super(key: key);

  @override
  State<ReelCommentsSheet> createState() => _ReelCommentsSheetState();
}

class _ReelCommentsSheetState extends State<ReelCommentsSheet> {
  late final ReelsProvider _reelsProvider;
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final VoiceRecordingService _voiceService = VoiceRecordingService();

  List<Map<String, dynamic>> _comments = [];
  bool _isLoading = true;
  bool _isSending = false;
  bool _showVoiceRecorder = false;
  bool _isRecording = false;
  bool _isSendingVoiceNote = false;
  String? _replyingToCommentId;
  String? _replyingToUsername;

  int _currentPage = 1;
  bool _hasMore = true;
  bool _isLoadingMore = false;
  int _totalComments = 0;

  @override
  void initState() {
    super.initState();
    print('🚀 DEBUG: ReelCommentsSheet initState called for reel: ${widget.reelId}');
    
    _reelsProvider = Provider.of<ReelsProvider>(context, listen: false);
    
    // Set up voice service listener
    _voiceService.addListener(_onVoiceStateChanged);
    
    // Set context for voice service and load comments
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _voiceService.setContext(context);
      _initializeComments();
    });
  }

  Future<void> _initializeComments() async {
    print('🚀 DEBUG: _initializeComments called');
    try {
      // Load comment count first
      print('📊 DEBUG: Loading comment count for reel: ${widget.reelId}');
      await _loadCommentCount();
      
      // Then load comments
      print('📊 DEBUG: Loading comments for reel: ${widget.reelId}');
      await _loadComments(refresh: true);
      
      print('✅ DEBUG: Comments initialization complete');
    } catch (e) {
      print('❌ DEBUG: Error initializing comments: $e');
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    _focusNode.dispose();
    _voiceService.removeListener(_onVoiceStateChanged);
    _voiceService.dispose();
    super.dispose();
  }

  void _onVoiceStateChanged() => setState(() => _isRecording = _voiceService.isRecording);

  Future<void> _loadCommentCount() async {
    try {
      _totalComments = await _reelsProvider.getCommentCount(widget.reelId);
      print('📊 DEBUG: Comment count loaded: $_totalComments');
      if (mounted) setState(() {});
    } catch (e) {
      print('❌ DEBUG: Error loading comment count: $e');
    }
  }

  Future<void> _loadComments({bool refresh = false}) async {
    if (_isLoading && !refresh) return;
    
    print('🚀 DEBUG: _loadComments STARTED - refresh: $refresh, currentPage: $_currentPage');
    
    setState(() {
      if (refresh) { 
        _currentPage = 1; 
        _hasMore = true; 
        _comments.clear();
      }
      _isLoading = true;
    });

    try {
      print('📡 DEBUG: Calling getComments for reel: ${widget.reelId}, page: $_currentPage');
      
      final result = await _reelsProvider.getComments(widget.reelId, page: _currentPage);
      
      print('✅ DEBUG: getComments returned - keys: ${result.keys}');
      print('📊 DEBUG: result type: ${result.runtimeType}');
      print('📊 DEBUG: comments type: ${result['comments']?.runtimeType}');
      print('📊 DEBUG: hasMore: ${result['hasMore']}, total: ${result['total']}');
      
      // Process the comments data
      List<Map<String, dynamic>> newComments = [];
      
      if (result['comments'] != null) {
        final commentsList = result['comments'];
        print('📊 DEBUG: Comments list length: ${(commentsList as List).length}');
        print('📊 DEBUG: First comment type: ${commentsList.isNotEmpty ? commentsList.first.runtimeType : "empty"}');
        
        for (final comment in (commentsList as List)) {
          print('🔍 DEBUG: Processing comment - type: ${comment.runtimeType}');
          
          if (comment is Map<String, dynamic>) {
            final processedComment = _ensureCommentStructure(comment);
            newComments.add(processedComment);
            print('✅ DEBUG: Added comment as Map: ${processedComment['id']}');
          } else if (comment is Map) {
            final converted = Map<String, dynamic>.from(comment);
            final processedComment = _ensureCommentStructure(converted);
            newComments.add(processedComment);
            print('✅ DEBUG: Added comment after conversion: ${processedComment['id']}');
          } else {
            print('⚠️ DEBUG: Skipping comment - unexpected type: ${comment.runtimeType}');
          }
        }
      } else {
        print('❌ DEBUG: Comments is null');
      }
      
      print('✅ DEBUG: Processed ${newComments.length} comments for display');
      
      if (newComments.isNotEmpty) {
        print('📝 DEBUG: First comment keys: ${newComments.first.keys}');
        print('📝 DEBUG: First comment user: ${newComments.first['user']}');
      }
      
      setState(() {
        if (refresh) {
          _comments = newComments;
          _currentPage = 1;
        } else {
          _comments.addAll(newComments);
        }
        _hasMore = result['hasMore'] as bool? ?? false;
        _totalComments = result['total'] as int? ?? _comments.length;
        _isLoading = false;
        
        if (newComments.isNotEmpty) {
          _currentPage++;
        }
      });
      
      print('🎯 DEBUG: Final state - comments: ${_comments.length}, isLoading: $_isLoading, hasMore: $_hasMore, page: $_currentPage');
      
    } catch (e, stackTrace) {
      print('❌ DEBUG: ERROR in _loadComments: $e');
      print('❌ DEBUG: Stack trace: $stackTrace');
      
      setState(() => _isLoading = false);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load comments: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 4),
          ),
        );
      }
    }
  }

  // Helper method to ensure comment structure
  Map<String, dynamic> _ensureCommentStructure(Map<String, dynamic> comment) {
    final processed = Map<String, dynamic>.from(comment);
    
    // Ensure basic fields exist
    processed['id'] = processed['id']?.toString() ?? '0';
    processed['content'] = processed['content']?.toString() ?? '';
    processed['created_at'] = processed['created_at']?.toString() ?? DateTime.now().toIso8601String();
    
    // Ensure user structure
    if (processed['user'] is! Map) {
      processed['user'] = {
        'id': '0',
        'name': 'Unknown User',
        'username': 'unknown',
        'profile_image': '',
      };
    } else {
      final user = Map<String, dynamic>.from(processed['user']);
      user['id'] = user['id']?.toString() ?? '0';
      user['name'] = user['name']?.toString() ?? 'Unknown User';
      user['username'] = user['username']?.toString() ?? 'unknown';
      user['profile_image'] = user['profile_image']?.toString() ?? '';
      processed['user'] = user;
    }
    
    // Ensure counts
    processed['likes_count'] = _ensureInt(processed['likes_count']);
    processed['replies_count'] = _ensureInt(processed['replies_count']);
    
    // Ensure replies is a list
    if (processed['replies'] is! List) {
      processed['replies'] = [];
    }
    
    // Ensure voice note data
    if (processed['voice_note_url'] != null) {
      processed['voice_note_url'] = processed['voice_note_url'].toString();
      processed['voice_note_duration'] = _ensureInt(processed['voice_note_duration']);
    }
    
    return processed;
  }

  int _ensureInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }

  Future<void> _loadMoreComments() async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() => _isLoadingMore = true);
    await _loadComments();
    setState(() => _isLoadingMore = false);
  }

  Future<void> _sendComment() async {
  // Handle voice note separately
  if (_isRecording) { 
    await _stopRecordingAndSend(); 
    return; 
  }
  
  // Get trimmed content
  final content = _commentController.text.trim();
  
  // Check if content is empty
  if (content.isEmpty || _isSending) {
    print('⚠️ Cannot send comment - content is empty or already sending');
    return;
  }

  setState(() => _isSending = true);
  
  try {
    print('📤 Sending comment:');
    print('   - Reel ID: ${widget.reelId}');
    print('   - Content: "$content"');
    print('   - Parent ID: $_replyingToCommentId');
    
    // Send the comment
    await _reelsProvider.addComment(
      widget.reelId, 
      content, 
      parentId: _replyingToCommentId
    );
    
    print('✅ Comment sent successfully');
    
    // Clear the input and state
    _commentController.clear();
    _focusNode.unfocus();
    _cancelReply();
    
    // Reload comments
    await _loadComments(refresh: true);
    await _loadCommentCount();
    
    // Update parent widget
    widget.onCommentCountChanged(_totalComments);
    
    // Show success message
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Comment added'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ),
      );
    }
  } catch (e) {
    print('❌ Error sending comment: $e');
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to post comment: $e'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 3),
        ),
      );
    }
  } finally {
    if (mounted) {
      setState(() => _isSending = false);
    }
  }
}

  Future<void> _startRecording() async {
    final canRecord = await _voiceService.canRecord(context);
    if (!canRecord && !await _voiceService.requestRecordingPermissions(context)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Permissions required'), backgroundColor: Colors.red));
      return;
    }
    if (await _voiceService.startRecording(context) && mounted) {
      setState(() { _showVoiceRecorder = true; _isRecording = true; });
    }
  }

  Future<void> _stopRecordingAndSend() async {
    if (!_isRecording) return;
    setState(() => _isSendingVoiceNote = true);
    final filePath = await _voiceService.stopRecording();
    if (filePath == null) throw Exception('No file');
    await _sendVoiceNote(filePath, _voiceService.recordingDuration);
  }

  Future<void> _sendVoiceNote(String filePath, int duration) async {
    try {
      final result = await _reelsProvider.addCommentWithVoiceNote(widget.reelId, filePath, duration, parentId: _replyingToCommentId);
      if (!result['success']) throw Exception(result['message']);
      File(filePath).delete().ignore();
      _cancelReply();
      await _loadComments(refresh: true);
      await _loadCommentCount();
      widget.onCommentCountChanged(_totalComments);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result['message'] ?? 'Sent'), backgroundColor: Colors.green));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() { _showVoiceRecorder = false; _isRecording = false; _isSendingVoiceNote = false; });
    }
  }

  void _startReply(String commentId, String username) {
    setState(() {
      _replyingToCommentId = commentId;
      _replyingToUsername = username;
      _commentController.text = '@$username ';
      _commentController.selection = TextSelection.fromPosition(TextPosition(offset: _commentController.text.length));
    });
    _focusNode.requestFocus();
  }

  void _cancelReply() {
    setState(() { _replyingToCommentId = null; _replyingToUsername = null; _commentController.clear(); });
  }

  
  bool _hasVoiceNote(Map<String, dynamic> c) => c['voice_note_url']?.toString().isNotEmpty == true;


  // Replace your _buildCommentsList method with this debug version temporarily:
Widget _buildCommentsList(ThemeData theme, bool isDark) {
  print('🔄 DEBUG: Building comments list with ${_comments.length} comments');
  
  if (_comments.isEmpty && !_isLoading) {
    return _buildEmptyState(theme, isDark);
  }
  
  return RefreshIndicator(
    onRefresh: () => _loadComments(refresh: true),
    child: ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _comments.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == _comments.length) {
          return _buildLoadMoreButton();
        }
        
        final comment = _comments[i];
        return _buildCommentItem(comment, theme, isDark);
      },
    ),
  );
}

  @override
Widget build(BuildContext context) {
  print('🎯 DEBUG: ReelCommentsSheet build - _isLoading: $_isLoading, _comments.length: ${_comments.length}');
  
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;

  return Container(
    height: MediaQuery.of(context).size.height * 0.7,
    decoration: BoxDecoration(color: isDark ? Colors.black : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(20))),
    child: Column(children: [
        Container(margin: const EdgeInsets.symmetric(vertical: 12), width: 40, height: 4, decoration: BoxDecoration(color: isDark ? Colors.grey.shade800 : Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Row(children: [
            Text('Comments', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface)),
            if (_totalComments > 0) ...[
              const SizedBox(width: 8),
              Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade100, borderRadius: BorderRadius.circular(12)), child: Text(_formatCount(_totalComments), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: isDark ? Colors.grey.shade400 : Colors.grey.shade600))),
            ],
          ]),
          IconButton(icon: Icon(Icons.close, color: theme.colorScheme.onSurface), onPressed: () => Navigator.pop(context)),
        ])),
        Divider(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200),
        Expanded(child: _isLoading && _comments.isEmpty ? const Center(child: CircularProgressIndicator()) : _comments.isEmpty ? _buildEmptyState(theme, isDark) : _buildCommentsList(theme, isDark)),
        if (_replyingToUsername != null) Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), color: isDark ? const Color(0xFF1A1A1A) : Colors.blue.shade50, child: Row(children: [Icon(Icons.reply, size: 16, color: isDark ? Colors.blue.shade300 : Colors.blue.shade600), const SizedBox(width: 8), Expanded(child: Text('Replying to @$_replyingToUsername', style: TextStyle(color: isDark ? Colors.blue.shade300 : Colors.blue.shade600, fontSize: 12, fontWeight: FontWeight.w600))), IconButton(icon: Icon(Icons.close, size: 16, color: isDark ? Colors.grey.shade500 : Colors.grey.shade600), onPressed: _cancelReply, padding: EdgeInsets.zero, constraints: const BoxConstraints())])),
        Container(padding: EdgeInsets.only(left: 16, right: 16, top: 8, bottom: MediaQuery.of(context).viewInsets.bottom + 8), decoration: BoxDecoration(color: isDark ? Colors.black : Colors.white, border: Border(top: BorderSide(color: isDark ? Colors.grey.shade800 : Colors.grey.shade300))), child: SafeArea(child: Column(children: [
          if (_showVoiceRecorder || _isSendingVoiceNote) _buildVoiceRecorder(theme, isDark),
          Row(children: [
            Container(decoration: BoxDecoration(color: _isRecording ? Colors.red.shade100 : (isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade100), shape: BoxShape.circle), child: IconButton(icon: _isSendingVoiceNote ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.grey)) : Icon(_isRecording ? Icons.stop : Icons.mic, color: _isRecording ? Colors.red : Colors.grey.shade600, size: 20), onPressed: _isSendingVoiceNote ? null : (_isRecording ? _stopRecordingAndSend : _startRecording))),
            const SizedBox(width: 8),
            Expanded(child: Container(decoration: BoxDecoration(color: isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade100, borderRadius: BorderRadius.circular(24), border: Border.all(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200)), child: TextField(controller: _commentController, focusNode: _focusNode, style: TextStyle(color: theme.colorScheme.onSurface), decoration: InputDecoration(hintText: _replyingToUsername != null ? 'Reply to @$_replyingToUsername...' : 'Add a comment...', hintStyle: TextStyle(color: isDark ? Colors.grey.shade600 : Colors.grey.shade500), border: InputBorder.none, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8)), maxLines: null, enabled: !_isSending && !_isRecording && !_isSendingVoiceNote))),
            const SizedBox(width: 8),
            Container(decoration: BoxDecoration(color: (_commentController.text.trim().isNotEmpty || _isRecording) ? theme.colorScheme.primary : (isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade200), shape: BoxShape.circle), child: IconButton(icon: _isSending || _isSendingVoiceNote ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Icon(Icons.send_rounded, color: (_commentController.text.trim().isNotEmpty || _isRecording) ? Colors.white : (isDark ? Colors.grey.shade700 : Colors.grey.shade500), size: 20), onPressed: (_commentController.text.trim().isNotEmpty || _isRecording) ? _sendComment : null)),
          ]),
        ]))),
      ]),
    );
  }

  Widget _buildEmptyState(ThemeData theme, bool isDark) => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.chat_bubble_outline, size: 48, color: isDark ? Colors.grey.shade700 : Colors.grey.shade400), const SizedBox(height: 16), Text('No comments yet', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: isDark ? Colors.grey.shade500 : Colors.grey.shade600)), const SizedBox(height: 8), Text('Be the first to comment!', style: TextStyle(color: isDark ? Colors.grey.shade600 : Colors.grey.shade500))]));

  
  Widget _buildLoadMoreButton() => _isLoadingMore ? const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())) : _hasMore ? Center(child: Padding(padding: const EdgeInsets.all(16), child: ElevatedButton(onPressed: _loadMoreComments, child: const Text('Load more')))) : const SizedBox.shrink();

  Widget _buildVoiceRecorder(ThemeData theme, bool isDark) => Container(padding: const EdgeInsets.all(16), margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade50, borderRadius: BorderRadius.circular(16), border: Border.all(color: _isSendingVoiceNote ? Colors.blue.shade300 : Colors.red.shade300, width: 2)), child: Row(children: [
    _isSendingVoiceNote ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.blue)) : const Icon(Icons.circle, color: Colors.red, size: 16),
    const SizedBox(width: 8),
    Text(_isSendingVoiceNote ? 'Sending...' : 'Recording...', style: TextStyle(color: _isSendingVoiceNote ? Colors.blue.shade700 : Colors.red.shade700, fontWeight: FontWeight.bold)),
    const SizedBox(width: 8),
    Text(_voiceService.formatDuration(_voiceService.recordingDuration), style: TextStyle(color: _isSendingVoiceNote ? Colors.blue.shade600 : Colors.red.shade600, fontWeight: FontWeight.w600)),
    const Spacer(),
    _isSendingVoiceNote ? Text('Uploading...', style: const TextStyle(color: Colors.blue, fontSize: 12)) : TextButton(onPressed: _cancelRecording, child: const Text('Cancel', style: TextStyle(color: Colors.red))),
  ]));

  // Replace _buildCommentItem method in reels_screen.dart ReelCommentsSheet

Widget _buildCommentItem(Map<String, dynamic> comment, ThemeData theme, bool isDark) {
  final isLiked = comment['is_liked'] == true;
  final likesCount = _ensureInt(comment['likes_count']);
  final repliesCount = _ensureInt(comment['replies_count']);
  final createdAt = DateTime.tryParse(comment['created_at']?.toString() ?? '') ?? DateTime.now();
  final replies = comment['replies'] as List<dynamic>? ?? [];
  final hasVoiceNote = _hasVoiceNote(comment);
  
  // Check if current user is the comment owner
  final auth = Provider.of<AuthProvider>(context, listen: false);
  final currentUserId = auth.user?['id']?.toString();
  final commentUserId = comment['user']?['id']?.toString();
  final isOwnComment = currentUserId == commentUserId;

  return Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
          backgroundImage: NetworkImage(ImageHelper.getProfileImageUrl(comment['user']?['profile_image'])),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            comment['user']?['name'] ?? 'Unknown',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        // Delete button for own comments
                        if (isOwnComment)
                          PopupMenuButton<String>(
                            icon: Icon(
                              Icons.more_vert,
                              size: 18,
                              color: Colors.grey.shade600,
                            ),
                            onSelected: (value) {
                              if (value == 'delete') {
                                _showDeleteCommentDialog(comment['id'].toString());
                              }
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete_outline, size: 18, color: Colors.red),
                                    const SizedBox(width: 8),
                                    Text('Delete', style: TextStyle(color: Colors.red)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (hasVoiceNote) ...[
                      VoiceNotePlayer(
                        voiceNoteUrl: comment['voice_note_url'],
                        duration: _ensureInt(comment['voice_note_duration']),
                      ),
                      if (comment['content']?.toString().isNotEmpty == true) const SizedBox(height: 8),
                    ],
                    if (comment['content']?.toString().isNotEmpty == true) 
                      _buildCommentTextWithMentions(comment['content'], theme, isDark),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    timeago.format(createdAt),
                    style: TextStyle(
                      color: isDark ? Colors.grey.shade600 : Colors.grey.shade600,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: () => _toggleCommentLike(comment['id'].toString(), isLiked),
                    child: Row(
                      children: [
                        Icon(
                          isLiked ? Icons.favorite : Icons.favorite_outline,
                          size: 14,
                          color: isLiked ? Colors.red.shade400 : Colors.grey.shade600,
                        ),
                        if (likesCount > 0) ...[
                          const SizedBox(width: 4),
                          Text(
                            likesCount.toString(),
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: () => _startReply(comment['id'].toString(), comment['user']?['name'] ?? 'Unknown'),
                    child: Row(
                      children: [
                        const Icon(Icons.reply_rounded, size: 14, color: Colors.grey),
                        const SizedBox(width: 4),
                        const Text('Reply', style: TextStyle(color: Colors.grey, fontSize: 12)),
                        if (repliesCount > 0) ...[
                          const SizedBox(width: 4),
                          Text(
                            '($repliesCount)',
                            style: const TextStyle(color: Colors.grey, fontSize: 11),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (replies.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 16, top: 12),
                  child: Column(
                    children: replies.map((r) => _buildReplyItem(r as Map<String, dynamic>, theme, isDark)).toList(),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

// Add delete dialog for reels
Future<void> _showDeleteCommentDialog(String commentId) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Delete Comment'),
      content: const Text('Are you sure you want to delete this comment? This action cannot be undone.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          child: const Text('Delete'),
        ),
      ],
    ),
  );

  if (confirmed == true) {
    await _deleteComment(commentId);
  }
}

// Add delete method for reels
Future<void> _deleteComment(String commentId) async {
  try {
    final result = await _reelsProvider.deleteComment(commentId);

    if (result['success']) {
      // Refresh comments
      await _loadComments(refresh: true);
      await _loadCommentCount();
      widget.onCommentCountChanged(_totalComments);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Comment deleted successfully'),
            backgroundColor: Colors.green.shade600,
          ),
        );
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Failed to delete comment'),
            backgroundColor: Colors.red.shade600,
          ),
        );
      }
    }
  } catch (e) {
    print('Error deleting comment: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red.shade600,
        ),
      );
    }
  }
}

// Replace _buildReplyItem method in reels_screen.dart ReelCommentsSheet

Widget _buildReplyItem(Map<String, dynamic> reply, ThemeData theme, bool isDark) {
  final createdAt = DateTime.tryParse(reply['created_at']?.toString() ?? '') ?? DateTime.now();
  final isLiked = reply['is_liked'] == true;
  final likesCount = _ensureInt(reply['likes_count']);
  final hasVoiceNote = _hasVoiceNote(reply);
  
  // Check if current user is the reply owner
  final auth = Provider.of<AuthProvider>(context, listen: false);
  final currentUserId = auth.user?['id']?.toString();
  final replyUserId = reply['user']?['id']?.toString();
  final isOwnReply = currentUserId == replyUserId;

  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
          backgroundImage: NetworkImage(ImageHelper.getProfileImageUrl(reply['user']?['profile_image'])),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0D0D0D) : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            reply['user']?['name'] ?? 'Unknown',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        // Delete button for own replies
                        if (isOwnReply)
                          GestureDetector(
                            onTap: () => _showDeleteCommentDialog(reply['id'].toString()),
                            child: Icon(
                              Icons.delete_outline,
                              size: 16,
                              color: Colors.red.shade400,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    if (hasVoiceNote) ...[
                      VoiceNotePlayer(
                        voiceNoteUrl: reply['voice_note_url'],
                        duration: _ensureInt(reply['voice_note_duration']),
                        showDuration: false,
                      ),
                      if (reply['content']?.toString().isNotEmpty == true) const SizedBox(height: 4),
                    ],
                    if (reply['content']?.toString().isNotEmpty == true)
                      Text(
                        reply['content'],
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(
                    timeago.format(createdAt),
                    style: TextStyle(
                      color: isDark ? Colors.grey.shade700 : Colors.grey.shade600,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(width: 12),
                  GestureDetector(
                    onTap: () => _toggleCommentLike(reply['id'].toString(), isLiked),
                    child: Row(
                      children: [
                        Icon(
                          isLiked ? Icons.favorite : Icons.favorite_outline,
                          size: 12,
                          color: isLiked ? Colors.red.shade400 : Colors.grey.shade600,
                        ),
                        if (likesCount > 0) ...[
                          const SizedBox(width: 4),
                          Text(
                            likesCount.toString(),
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

  Widget _buildCommentTextWithMentions(String content, ThemeData theme, bool isDark) {
    final parts = content.split(RegExp(r'@(\w+)'));
    final matches = RegExp(r'@(\w+)').allMatches(content).toList();
    final spans = <TextSpan>[];
    for (int i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) spans.add(TextSpan(text: parts[i], style: TextStyle(fontSize: 14, height: 1.4, color: theme.colorScheme.onSurface)));
      if (i < matches.length) spans.add(TextSpan(text: matches[i].group(0), style: TextStyle(fontSize: 14, height: 1.4, color: isDark ? Colors.blue.shade300 : Colors.blue.shade600, fontWeight: FontWeight.w600)));
    }
    return RichText(text: TextSpan(children: spans));
  }

  String _formatCount(int count) => count < 1000 ? count.toString() : count < 1000000 ? '${(count / 1000).toStringAsFixed(1)}K' : '${(count / 1000000).toStringAsFixed(1)}M';

  Future<void> _cancelRecording() async {
    if (_isRecording) await _voiceService.cancelRecording();
    if (mounted) setState(() { _showVoiceRecorder = false; _isRecording = false; });
  }

  Future<void> _toggleCommentLike(String commentId, bool isLiked) async {
    try {
      // Implement in ReelsProvider if needed
      await _loadComments(refresh: true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Like failed: $e')));
    }
  }
}