import 'package:flutter/material.dart';
import 'package:mash_social_media/providers/auth_provider.dart';
import 'package:mash_social_media/widgets/story_reactions_viewer.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import '../models/story_model.dart';
import '../services/api_service.dart';
import '../services/story_service.dart';
import '../services/story_reactions_service.dart';
import '../services/video_processing_service.dart';
import '../utils/permission_helper.dart';
import '../widgets/story_reaction_button.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';

class StoryViewerScreen extends StatefulWidget {
  final UserStories userStories;
  final int initialIndex;

  const StoryViewerScreen({
    super.key,
    required this.userStories,
    this.initialIndex = 0,
  });

  @override
  State<StoryViewerScreen> createState() => _StoryViewerScreenState();
}

class _StoryViewerScreenState extends State<StoryViewerScreen> 
    with SingleTickerProviderStateMixin {
  late PageController _pageController;
  late AnimationController _animationController;
  VideoPlayerController? _videoController;
  int _currentStoryIndex = 0;
  bool _isPaused = false;
  bool _isLoading = true;
  late StoryService _storyService;
  bool _isLongPressing = false;
  OverlayEntry? _likeOverlayEntry;
  bool _isDownloading = false;
  bool _mediaLoaded = false; // 🆕 Track if media is fully loaded

  @override
  void initState() {
    super.initState();
    _storyService = context.read<StoryService>();
    _currentStoryIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    
    // Initialize AnimationController with dynamic duration
    _animationController = AnimationController(
      vsync: this,
      duration: Duration(seconds: _getStoryDuration(widget.userStories.stories[_currentStoryIndex])),
    );
    
    _initializeStory();
  }

  // Get appropriate duration for each story type
  int _getStoryDuration(StoryModel story) {
    if (story.isVideo) {
      // For videos, use the video's actual duration (up to 30 seconds)
      return story.duration.clamp(1, 30);
    } else {
      // For images, use 8 seconds or custom duration (up to 30 seconds)
      return story.duration.clamp(5, 30);
    }
  }

  void _initializeStory() async {
    final currentStory = widget.userStories.stories[_currentStoryIndex];
    
    setState(() {
      _isLoading = true;
      _mediaLoaded = false; // 🆕 Reset media loaded state
    });
    
    // Mark story as viewed
    await _storyService.viewStory(currentStory.id);
    
    if (currentStory.isVideo) {
      _videoController = VideoPlayerController.network(currentStory.mediaUrl)
        ..initialize().then((_) {
          if (!mounted) return;
          
          setState(() {
            _isLoading = false;
            _mediaLoaded = true; // 🆕 Mark media as loaded
          });
          
          _videoController!.play();
          
          // Use actual video duration if available, capped at 30 seconds
          final videoDuration = _videoController!.value.duration.inSeconds;
          final effectiveDuration = videoDuration.clamp(1, 30);
          
          // 🔄 CHANGED: Only start animation after video is loaded and playing
          _setupAnimationController(effectiveDuration);
        }).catchError((error) {
          print('Video initialization error: $error');
          if (!mounted) return;
          
          setState(() {
            _isLoading = false;
            _mediaLoaded = false;
          });
          
          // Start animation even on error to move to next story
          _setupAnimationController();
        });
    } else {
      // For images, we'll start the animation only after the image loads
      // The loading will be handled in _buildImageStory
      setState(() {
        _isLoading = false;
      });
    }
  }

  // 🆕 NEW: Called when image finishes loading
  void _onImageLoaded() {
    if (!_mediaLoaded && mounted) {
      setState(() {
        _mediaLoaded = true;
      });
      // Start animation after image is loaded
      _setupAnimationController();
    }
  }

  void _setupAnimationController([int? customDuration]) {
    // 🔄 CHANGED: Don't start animation if media isn't loaded yet
    if (!_mediaLoaded) {
      print('Media not loaded yet, delaying animation start');
      return;
    }
    
    final currentStory = widget.userStories.stories[_currentStoryIndex];
    
    // Use custom duration if provided, otherwise calculate from story
    final duration = customDuration ?? _getStoryDuration(currentStory);
    
    // Reset the controller with new duration
    _animationController.reset();
    _animationController.duration = Duration(seconds: duration);
    
    // Remove old listener and add new one
    _animationController.removeStatusListener(_onAnimationStatusChanged);
    _animationController.addStatusListener(_onAnimationStatusChanged);

    // 🔄 CHANGED: Only start if not paused and not long pressing
    if (!_isPaused && !_isLongPressing) {
      print('Starting animation with duration: ${duration}s');
      _animationController.forward();
    }
  }

  void _onAnimationStatusChanged(AnimationStatus status) {
    if (status == AnimationStatus.completed && !_isLongPressing) {
      _nextStory();
    }
  }

  void _nextStory() {
    if (_currentStoryIndex < widget.userStories.stories.length - 1) {
      setState(() {
        _currentStoryIndex++;
      });
      _pageController.animateToPage(
        _currentStoryIndex,
        duration: const Duration(milliseconds: 300),
        curve: Curves.ease,
      );
      _resetAnimation();
    } else {
      Navigator.of(context).pop();
    }
  }

  void _previousStory() {
    if (_currentStoryIndex > 0) {
      setState(() {
        _currentStoryIndex--;
      });
      _pageController.animateToPage(
        _currentStoryIndex,
        duration: const Duration(milliseconds: 300),
        curve: Curves.ease,
      );
      _resetAnimation();
    } else {
      Navigator.of(context).pop();
    }
  }

  void _resetAnimation() {
    // Dispose video controller if exists
    if (_videoController != null) {
      _videoController!.dispose();
      _videoController = null;
    }
    
    // Remove like overlay if exists
    _removeLikeOverlay();
    
    setState(() {
      _isLoading = true;
      _isPaused = false;
      _isLongPressing = false;
      _mediaLoaded = false; // 🆕 Reset media loaded state
    });
    
    _initializeStory();
  }

  void _togglePause() {
    setState(() {
      _isPaused = !_isPaused;
    });
    
    if (_isPaused) {
      _animationController.stop();
      if (_videoController != null && _videoController!.value.isPlaying) {
        _videoController!.pause();
      }
    } else {
      _animationController.forward();
      if (_videoController != null && !_videoController!.value.isPlaying) {
        _videoController!.play();
      }
    }
  }

  void _startLongPress() {
    if (_isLoading) return;
    
    setState(() {
      _isLongPressing = true;
    });
    
    // Pause animation
    _animationController.stop();
    
    // Pause video if playing
    if (_videoController != null && _videoController!.value.isPlaying) {
      _videoController!.pause();
    }
  }

  void _endLongPress() {
    if (!_isLongPressing) return;
    
    setState(() {
      _isLongPressing = false;
    });
    
    // Resume animation if not manually paused
    if (!_isPaused) {
      _animationController.forward();
      
      // Resume video if it was playing
      if (_videoController != null && !_videoController!.value.isPlaying) {
        _videoController!.play();
      }
    }
  }

  // Quick like functionality
  void _quickLikeStory() async {
    final currentStory = widget.userStories.stories[_currentStoryIndex];
    
    final storyReactionsService = Provider.of<StoryReactionsService>(context, listen: false);
    
    final result = await storyReactionsService.toggleReaction(
      currentStory.id,
      'like',
    );

    if (result['success'] == true) {
      _showLikeAnimation();
      
      setState(() {
        widget.userStories.stories[_currentStoryIndex] = StoryModel(
          id: currentStory.id,
          userId: currentStory.userId,
          mediaUrl: currentStory.mediaUrl,
          mediaType: currentStory.mediaType,
          caption: currentStory.caption,
          createdAt: currentStory.createdAt,
          expiresAt: currentStory.expiresAt,
          viewCount: currentStory.viewCount,
          isViewed: currentStory.isViewed,
          duration: currentStory.duration,
          isReacted: result['isReacted'] ?? false,
          userReaction: result['userReaction'],
          totalReactions: result['totalReactions'] ?? 0,
          reactionCounts: result['reactionCounts'],
        );
      });
    }
  }

  Widget _buildCaption(StoryModel story) {
  if (story.caption == null || story.caption!.isEmpty) {
    return const SizedBox.shrink();
  }

  return Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.transparent,
          Colors.black.withOpacity(0.6),
        ],
      ),
    ),
    child: SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.5),
          borderRadius: BorderRadius.circular(25),
          border: Border.all(
            color: Colors.white.withOpacity(0.2),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Text(
          story.caption!,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w500,
            height: 1.5,
            letterSpacing: 0.2,
            shadows: [
              Shadow(
                color: Colors.black,
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          textAlign: TextAlign.center,
          maxLines: 4,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ),
  );
}

  // Download story media
  Future<void> _downloadStory() async {
    final currentStory = widget.userStories.stories[_currentStoryIndex];
    
    final hasPermission = await PermissionHelper.requestStoragePermission(context);
    
    if (!hasPermission) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Storage permission is required to download stories'),
            backgroundColor: Colors.red.shade600,
            action: SnackBarAction(
              label: 'Settings',
              textColor: Colors.white,
              onPressed: () async {
                await openAppSettings();
              },
            ),
          ),
        );
      }
      return;
    }

    setState(() {
      _isDownloading = true;
    });

    try {
      final mediaUrl = currentStory.mediaUrl;
      if (mediaUrl.isEmpty) {
        throw Exception('No media to download');
      }

      String extension = currentStory.isVideo ? '.mp4' : '.jpg';
      final fileName = 'Mash_Story_${DateTime.now().millisecondsSinceEpoch}$extension';
      
      String filePath;

      if (currentStory.isVideo) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => Dialog(
            backgroundColor: Colors.black87,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 3,
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Downloading story...',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Saving to your downloads folder',
                    style: TextStyle(
                      color: Colors.grey.shade400,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        
        filePath = await VideoProcessingService.downloadVideoOnly(
          videoUrl: mediaUrl,
          fileName: fileName,
          onProgress: (progress) {
            print('Story download progress: ${(progress * 100).toStringAsFixed(0)}%');
          },
        );
        
        if (mounted) {
          Navigator.of(context).pop();
        }

        if (mounted) {
          final downloadsLocation = await VideoProcessingService.getDownloadsLocationString();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    '✅ Story downloaded successfully!',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Location: $downloadsLocation',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
              backgroundColor: Colors.green.shade600,
              duration: const Duration(seconds: 5),
              action: SnackBarAction(
                label: 'Open Folder',
                textColor: Colors.white,
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Files are saved in: $downloadsLocation'),
                      duration: const Duration(seconds: 3),
                    ),
                  );
                },
              ),
            ),
          );
        }
      } else {
        final apiService = Provider.of<ApiService>(context, listen: false);
        filePath = await apiService.downloadMedia(mediaUrl, fileName);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Story image saved to gallery!'),
              backgroundColor: Colors.green.shade600,
            ),
          );
        }
      }
    } catch (e) {
      print('Story download error: $e');
      
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Download failed: ${e.toString()}'),
            backgroundColor: Colors.red.shade600,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isDownloading = false;
        });
      }
    }
  }

  void _showLikeAnimation() {
    _removeLikeOverlay();
    
    _likeOverlayEntry = OverlayEntry(
      builder: (context) => Center(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 800),
          builder: (context, value, child) {
            return Opacity(
              opacity: 1.0 - value,
              child: Transform.scale(
                scale: 0.5 + (value * 1.5),
                child: const Icon(
                  Icons.favorite,
                  color: Colors.red,
                  size: 80,
                ),
              ),
            );
          },
        ),
      ),
    );
    
    Overlay.of(context).insert(_likeOverlayEntry!);
    Future.delayed(const Duration(milliseconds: 800), () {
      _removeLikeOverlay();
    });
  }

  void _removeLikeOverlay() {
    if (_likeOverlayEntry != null) {
      _likeOverlayEntry!.remove();
      _likeOverlayEntry = null;
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _animationController.dispose();
    if (_videoController != null) {
      _videoController!.dispose();
    }
    _removeLikeOverlay();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentStory = widget.userStories.stories[_currentStoryIndex];
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentUserId = authProvider.user?['id']?.toString() ?? '';
    
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Main content area
          GestureDetector(
            onTapDown: (details) {
              final screenWidth = MediaQuery.of(context).size.width;
              if (details.globalPosition.dx < screenWidth / 3) {
                _previousStory();
              } else if (details.globalPosition.dx > screenWidth * 2 / 3) {
                _nextStory();
              } else {
                _togglePause();
              }
            },
            onLongPressStart: (_) => _startLongPress(),
            onLongPressEnd: (_) => _endLongPress(),
            onLongPressCancel: () => _endLongPress(),
            onDoubleTap: _quickLikeStory,
            child: PageView.builder(
              controller: _pageController,
              itemCount: widget.userStories.stories.length,
              physics: const NeverScrollableScrollPhysics(),
              onPageChanged: (index) {
                setState(() {
                  _currentStoryIndex = index;
                });
                _resetAnimation();
              },
              itemBuilder: (context, index) {
                final story = widget.userStories.stories[index];
                
                if (_isLoading) {
                  return const Center(
                    child: CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  );
                }
                
                if (story.isVideo) {
                  return _buildVideoStory(story);
                } else {
                  return _buildImageStory(story);
                }
              },
            ),
          ),

          // Progress Indicator (top)
          Positioned(
            top: 40,
            left: 16,
            right: 16,
            child: _buildProgressIndicator(),
          ),

          // Header (below progress)
          Positioned(
            top: 60,
            left: 16,
            right: 16,
            child: _buildHeader(),
          ),

          Positioned(
            bottom: 130,
            left: 0,
            right: 0,
            child: _buildCaption(currentStory),
          ),

          // Download Button (bottom left)
          Positioned(
            bottom: 100,
            left: 20,
            child: _buildDownloadButton(),
          ),

          // Reaction Button (bottom right)
          Positioned(
            bottom: 100,
            right: 20,
            child: _buildReactionButton(currentStory),
          ),

          // Long press indicator (centered)
          if (_isLongPressing) 
            Positioned.fill(
              child: _buildLongPressIndicator(),
            ),

          StoryReactionsViewer(
            story: currentStory,
            currentUserId: currentUserId,
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadButton() {
    return GestureDetector(
      onTap: _isDownloading ? null : _downloadStory,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isDownloading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else
              const Icon(
                Icons.download,
                color: Colors.white,
                size: 20,
              ),
            const SizedBox(width: 6),
            Text(
              _isDownloading ? 'Saving...' : 'Save',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageStory(StoryModel story) {
    return Container(
      color: Colors.black,
      child: Center(
        child: Image.network(
          story.mediaUrl,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) {
              // 🆕 Image loaded successfully - start animation
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _onImageLoaded();
              });
              return child;
            }
            // Still loading
            return Container(
              color: Colors.black,
              child: Center(
                child: CircularProgressIndicator(
                  value: loadingProgress.expectedTotalBytes != null
                      ? loadingProgress.cumulativeBytesLoaded /
                          loadingProgress.expectedTotalBytes!
                      : null,
                  valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                  strokeWidth: 2,
                ),
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            print('Story image loading error: $error');
            print('Failed story URL: ${story.mediaUrl}');
            
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.image_not_supported, 
                       color: Colors.white, size: 50),
                  const SizedBox(height: 16),
                  const Text(
                    'Unable to load story',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      'URL: ${story.mediaUrl}',
                      style: const TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: () {
                      setState(() {
                        _isLoading = true;
                      });
                      _resetAnimation();
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white.withOpacity(0.2),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildVideoStory(StoryModel story) {
    if (_videoController != null && _videoController!.value.isInitialized) {
      return Center(
        child: AspectRatio(
          aspectRatio: _videoController!.value.aspectRatio,
          child: VideoPlayer(_videoController!),
        ),
      );
    } else {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
        ),
      );
    }
  }

  Widget _buildProgressIndicator() {
    return Row(
      children: List.generate(widget.userStories.stories.length, (index) {
        return Expanded(
          child: Container(
            height: 3,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: Colors.grey.withOpacity(0.5),
              borderRadius: BorderRadius.circular(2),
            ),
            child: AnimatedBuilder(
              animation: _animationController,
              builder: (context, child) {
                if (index == _currentStoryIndex) {
                  return LinearProgressIndicator(
                    value: _animationController.value,
                    backgroundColor: Colors.grey.withOpacity(0.5),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      _isLongPressing ? Colors.grey.shade300 : Colors.white
                    ),
                  );
                } else if (index < _currentStoryIndex) {
                  return Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  );
                } else {
                  return const SizedBox();
                }
              },
            ),
          ),
        );
      }),
    );
  }

  Widget _buildHeader() {
    final currentUser = widget.userStories.user;
    
    return Row(
      children: [
        CircleAvatar(
          backgroundImage: NetworkImage(currentUser.profileImage),
          radius: 20,
          onBackgroundImageError: (exception, stackTrace) {
            print('Profile image error: $exception');
          },
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                currentUser.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Row(
                children: [
                  Text(
                    '${_currentStoryIndex + 1}/${widget.userStories.stories.length}',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (_isLongPressing)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.3),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Text(
                        'Hold to pause',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.close, color: Colors.white, size: 30),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  Widget _buildReactionButton(StoryModel story) {
    return StoryReactionButton(
      storyId: story.id,
      initialIsReacted: story.isReacted,
      initialUserReaction: story.userReaction,
      initialTotalReactions: story.totalReactions,
      initialReactionCounts: story.reactionCounts,
    );
  }

  Widget _buildLongPressIndicator() {
    return Container(
      color: Colors.black.withOpacity(0.3),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.7),
            borderRadius: BorderRadius.circular(25),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Paused',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}