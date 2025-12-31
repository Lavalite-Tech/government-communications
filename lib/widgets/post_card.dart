// widgets/post_card.dart
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:audioplayers/audioplayers.dart';
import '../models/poll_option_model.dart';
import '../models/post_model.dart';
import '../models/comment_model.dart';
import '../models/user_model.dart';
import '../screens/profile_screen.dart';
import '../services/api_service.dart';
import '../services/interaction_service.dart';
import '../services/likes_service.dart';
import '../services/comments_service.dart';
import '../providers/auth_provider.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../services/video_processing_service.dart';
import '../services/video_visibility_service.dart';
import '../services/voice_recording_service.dart';
import 'chewie_video_player.dart';
import 'package:path/path.dart' as path_helper;
import 'package:share_plus/share_plus.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../utils/permission_helper.dart';
import 'rich_text_display.dart';
import 'voice_note_player.dart';
import '../widgets/reaction_picker.dart';
import '../widgets/multi_media_display.dart';
import '../widgets/edit_post_dialog.dart';
import '../widgets/report_post_dialog.dart';
import 'verification_badge.dart';
import '../widgets/download_progress_overlay.dart';
import '../services/translation_service.dart';


class PostCard extends StatefulWidget {
  final PostModel post;
  final VoidCallback? onPostDeleted;
  final VoidCallback? onPostUpdated;

  const PostCard({
    super.key, 
    required this.post,
    this.onPostDeleted,
    this.onPostUpdated,
  });

  @override
  _PostCardState createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> with SingleTickerProviderStateMixin {
  
  
  int commentsCount = 0;
  int viewsCount = 0;
  int sharesCount = 0;
  
  bool _isDeleting = false;
  bool _isFollowing = false;
  bool _isFollowLoading = false;
  bool _isDownloading = false;
  late AnimationController _animationController;
  late Animation<double> _likeAnimation;
  late InteractionService _interactionService; // ADD THIS
  DateTime? _postViewStartTime; // ADD THIS
  bool _hasTrackedView = false; // ADD THIS

  // NEW: Translation state
  String? _translatedContent;
  String? _translatedLanguage;
  bool _isTranslating = false;
  bool _showOriginal = false;

  @override
void initState() {
  super.initState();
  commentsCount = _getIntValue(widget.post.comments);
  viewsCount = _getIntValue(widget.post.views);
  sharesCount = _getIntValue(widget.post.shares);
  
  _animationController = AnimationController(
    duration: const Duration(milliseconds: 200),
    vsync: this,
  );
  _likeAnimation = Tween<double>(begin: 1.0, end: 1.3).animate(
    CurvedAnimation(parent: _animationController, curve: Curves.elasticOut),
  );
  // Initialize interaction service
    _interactionService = InteractionService();

  WidgetsBinding.instance.addPostFrameCallback((_) {
    _recordView();
    _checkFollowStatus();
    _initializeInteractionService(); // ADD THIS
    _startViewTracking(); // ADD THIS
    _initializeInteractionService(); // ADD THIS
    _startViewTracking(); // ADD THIS
  });
}

  // ADD THIS METHOD
  Future<void> _initializeInteractionService() async {
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final token = auth.getToken();
      
      if (token != null) {
        _interactionService.setToken(token);
      }
    } catch (e) {
      print('❌ Error initializing interaction service in PostCard: $e');
    }
  }
  
  // ADD THIS METHOD - Start tracking view time
  void _startViewTracking() {
    _postViewStartTime = DateTime.now();
    
    // Start tracking with the service
    final isVideo = widget.post.mediaType == 'video';
    _interactionService.startViewTracking(
      widget.post.id,
      isVideo: isVideo,
    );
  }
  
  // ADD THIS METHOD - End tracking when card is disposed
  Future<void> _endViewTracking() async {
    if (_postViewStartTime == null || _hasTrackedView) return;
    
    final viewDuration = DateTime.now().difference(_postViewStartTime!).inSeconds;
    
    // Only track if viewed for at least 1 second
    if (viewDuration >= 1) {
      final isVideo = widget.post.mediaType == 'video';
      final completed = isVideo ? false : true; // For images, consider completed
      
      await _interactionService.endViewTracking(
        widget.post.id,
        completed: completed,
        scrollDepth: 1.0,
      );
      
      _hasTrackedView = true;
      print('📊 Tracked view for post ${widget.post.id}: ${viewDuration}s');
    }
  }

  Future<void> _refreshAuthToken() async {
  try {
    print('🔄 Refreshing auth token for PostCard...');
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final apiService = Provider.of<ApiService>(context, listen: false);
    
    // Sync the API service token with auth provider
    await apiService.syncToken();
    
    // Verify we have a user
    if (auth.user == null) {
      throw Exception("User not logged in");
    }
    
    print('✅ Auth token refreshed. User ID: ${auth.user?['id']}');
    
  } catch (e) {
    print('❌ Error refreshing auth token in PostCard: $e');
    throw Exception("Authentication error: Please check your login status");
  }
}

Future<void> _recordView() async {
  print('📊 Attempting to record view for post ${widget.post.id}');
  
  try {
    final apiService = Provider.of<ApiService>(context, listen: false);
    print('📊 API Service found, making request...');
    
    final response = await apiService.recordPostView(widget.post.id);
    print('📊 API Response: $response');
    
    if (response['status'] == 'success') {
      final newViewsCount = response['data']['views_count'] ?? viewsCount + 1;
      print('📊 View recorded successfully. New count: $newViewsCount');
      
      setState(() {
        viewsCount = newViewsCount;
      });
    } else {
      print('📊 API returned error: ${response['message']}');
    }
  } catch (e) {
    print('❌ Error recording view: $e');
    print('❌ Stack trace: ${e.toString()}');
  }
}



Future<void> _checkFollowStatus() async {
  final auth = Provider.of<AuthProvider>(context, listen: false);
  final currentUserId = auth.user?['id']?.toString();
  
  // Don't check if it's the user's own post
  if (currentUserId == widget.post.user.id.toString()) {
    return;
  }

  try {
    final apiService = Provider.of<ApiService>(context, listen: false);
    final result = await apiService.checkFollowStatus(widget.post.user.id);
    
    if (result['status'] == 'success') {
      setState(() {
        _isFollowing = result['data']['is_following'] ?? false;
      });
    }
  } catch (e) {
    print('Error checking follow status: $e');
  }
}

// Method to toggle follow
Future<void> _toggleFollow() async {
  if (_isFollowLoading) return;

  setState(() {
    _isFollowLoading = true;
  });

  try {
    final apiService = Provider.of<ApiService>(context, listen: false);
    final result = await apiService.toggleFollow(widget.post.user.id);

    if (result['status'] == 'success') {
      setState(() {
        _isFollowing = result['data']['is_following'] ?? false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isFollowing 
                  ? 'Following ${widget.post.user.name}'
                  : 'Unfollowed ${widget.post.user.name}'
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  } catch (e) {
    print('Toggle follow error: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red.shade600,
        ),
      );
    }
  } finally {
    setState(() {
      _isFollowLoading = false;
    });
  }
}

  // ✅ UPDATED: Now uses MediaStore API (Google Play compliant)
  Future<void> _downloadMedia() async {
    if (_isDownloading) return;

    // Track save interaction
    try {
      await _interactionService.trackSave(widget.post.id);
      print('📊 Tracked save for post ${widget.post.id}');
    } catch (e) {
      print('❌ Error tracking save: $e');
    }

    // ✅ Use MediaStore-compliant permission helper
    final hasPermission = await PermissionHelper.requestStoragePermission(context);
    
    if (!hasPermission) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Media permissions required to save content'),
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

    final downloadManager = DownloadManager();
    downloadManager.showDownloadProgress(context);

    try {
      final mediaUrl = widget.post.mediaUrl;
      if (mediaUrl == null || mediaUrl.isEmpty) {
        throw Exception('No media to download');
      }

      final mediaType = widget.post.mediaType;
      String extension = '';
      switch (mediaType) {
        case 'image':
          extension = '.jpg';
          break;
        case 'video':
          extension = '.mp4';
          break;
        case 'audio':
          extension = '.mp3';
          break;
        default:
          extension = '.file';
      }

      final fileName = 'Mash_${DateTime.now().millisecondsSinceEpoch}$extension';
      String filePath;

      if (mediaType == 'video') {
        // ✅ VideoProcessingService now uses MediaStore API internally
        filePath = await VideoProcessingService.downloadVideoOnly(
          videoUrl: mediaUrl,
          fileName: fileName,
          onProgress: (progress) {
            downloadManager.updateProgress(progress);
          },
        );
      } else {
        // ✅ For images and audio, use MediaStore approach via API service
        final apiService = Provider.of<ApiService>(context, listen: false);
        
        downloadManager.updateProgress(0.3);
        await Future.delayed(const Duration(milliseconds: 200));
        downloadManager.updateProgress(0.6);
        
        // API service should handle MediaStore internally for non-video files
        filePath = await apiService.downloadMedia(mediaUrl, fileName);
        
        downloadManager.updateProgress(0.9);
      }

      downloadManager.completeDownload();

    } catch (e) {
      print('❌ Download error: $e');
      downloadManager.showError();
    } finally {
      setState(() {
        _isDownloading = false;
      });
    }
  }

  @override
  void dispose() {
    // Track view before disposing
    _endViewTracking();
    _animationController.dispose();
    // Clear any translations for this post to free memory
    _translatedContent = null;
    _translatedLanguage = null;
    super.dispose();
  }

  // ADD THIS METHOD - Track hide/report
  Future<void> _hidePost() async {
  // Show reason selection dialog
  final reason = await showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Hide Post'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Why do you want to hide this post?',
            style: TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 16),
          _buildHideReasonOption('Not Interested', 'not_interested'),
          _buildHideReasonOption('Inappropriate', 'inappropriate'),
          _buildHideReasonOption('Spam', 'spam'),
          _buildHideReasonOption('Repetitive', 'repetitive'),
          _buildHideReasonOption('Other', 'other'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
    ),
  );

  if (reason == null) return;

  try {
    // Track hide interaction with InteractionService
    await _interactionService.trackHide(widget.post.id);
    print('📊 Tracked hide for post ${widget.post.id}');
    
    // Hide the post via API
    final apiService = Provider.of<ApiService>(context, listen: false);
    final result = await apiService.hidePost(widget.post.id, reason: reason);
    
    if (result['status'] == 'success' && mounted) {
      // Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Post Hidden',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      result['message'] ?? 'You\'ll see less content like this',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
          backgroundColor: Colors.green.shade700,
          duration: const Duration(seconds: 3),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          action: SnackBarAction(
            label: 'UNDO',
            textColor: Colors.white,
            onPressed: () => _unhidePost(),
          ),
        ),
      );
      
      // Optionally remove the post from the feed immediately
      if (widget.onPostDeleted != null) {
        widget.onPostDeleted!();
      }
    }
  } catch (e) {
    print('❌ Error hiding post: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to hide post: ${e.toString()}'),
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }
}


// Add this helper method to build hide reason options
Widget _buildHideReasonOption(String label, String value) {
  return InkWell(
    onTap: () => Navigator.of(context).pop(value),
    borderRadius: BorderRadius.circular(8),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(
            _getReasonIcon(value),
            size: 20,
            color: Colors.grey.shade700,
          ),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    ),
  );
}

// Add helper method for reason icons
IconData _getReasonIcon(String reason) {
  switch (reason) {
    case 'not_interested':
      return Icons.thumb_down_outlined;
    case 'inappropriate':
      return Icons.warning_outlined;
    case 'spam':
      return Icons.block_outlined;
    case 'repetitive':
      return Icons.repeat_outlined;
    default:
      return Icons.more_horiz;
  }
}

// Add this method to unhide if user clicks undo
Future<void> _unhidePost() async {
  try {
    final apiService = Provider.of<ApiService>(context, listen: false);
    final result = await apiService.unhidePost(widget.post.id);
    
    if (result['status'] == 'success' && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Post restored to your feed'),
          backgroundColor: Colors.blue.shade700,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  } catch (e) {
    print('❌ Error unhiding post: $e');
  }
}

// DELETE POST FUNCTIONALITY
  Future<void> _deletePost() async {
  final bool? shouldDelete = await _showDeleteConfirmationDialog();
  if (shouldDelete != true) return;

  setState(() {
    _isDeleting = true;
  });

  try {
    // Enhanced token refresh with better error handling
    await _refreshAuthToken();
    
    final apiService = Provider.of<ApiService>(context, listen: false);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    
    // Debug: Print user IDs for verification
    print('🧪 VERIFICATION - Current User ID: ${auth.user?['id']}');
    print('🧪 VERIFICATION - Post User ID: ${widget.post.user.id}');
    print('🧪 VERIFICATION - Is Owner: ${auth.user?['id'].toString() == widget.post.user.id.toString()}');
    
    final response = await apiService.deletePost(widget.post.id);

    if (response['status'] == 'success') {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Post deleted successfully'),
            backgroundColor: Colors.green.shade600,
            duration: const Duration(seconds: 2),
          ),
        );
      }

      // Wait a bit before calling the callback to ensure UI updates
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (widget.onPostDeleted != null) {
        widget.onPostDeleted!();
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message'] ?? 'Failed to delete post'),
            backgroundColor: Colors.red.shade600,
          ),
        );
      }
    }
  } catch (e) {
    print('❌ Error deleting post: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error: $e'),
          backgroundColor: Colors.red.shade600,
          duration: const Duration(seconds: 3),
        ),
      );
    }
  } finally {
    if (mounted) {
      setState(() {
        _isDeleting = false;
      });
    }
  }
}

  Future<bool?> _showDeleteConfirmationDialog() async {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text(
            'Delete Post',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
          content: const Text(
            'Are you sure you want to delete this post? This action cannot be undone.',
            style: TextStyle(fontSize: 16),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 16,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red.shade600,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Delete',
                style: TextStyle(fontSize: 16),
              ),
            ),
          ],
        );
      },
    );
  }


  Widget _buildUserProfileImage(String? imageUrl) {
  // Debug print to see what URL we're working with
  print('Profile image URL: $imageUrl');
  
  if (imageUrl != null && imageUrl.isNotEmpty) {
    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Container(
          color: Colors.transparent,
          child: Center(
            child: SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.grey.shade400,
              ),
            ),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        print('Error loading profile image: $error');
        return _buildFallbackUserAvatar();
      },
    );
  } else {
    print('No profile image URL provided');
    return _buildFallbackUserAvatar();
  }
}

  Widget _buildFallbackUserAvatar() {
    return Container(
      color: Colors.transparent,
      child: Center(
        child: Icon(
          Icons.person,
          size: 20,
          color: Colors.grey.shade400,
        ),
      ),
    );
  }

  



  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPostHeader(),
          _buildPostContent(),
          _buildPoll(),
          if (widget.post.hasMedia) _buildPostMedia(),
          _buildPostActions(),
        ],
      ),
    );
  }

  // REPLACE the _buildPostHeader() method in post_card.dart with this:

Widget _buildPostHeader() {
  final auth = Provider.of<AuthProvider>(context, listen: false);
  final currentUserId = auth.user?['id']?.toString();
  final isOwnPost = currentUserId == widget.post.user.id.toString();
  
  final bool isPagePost = widget.post.page != null;
  final String displayName = isPagePost 
      ? widget.post.page!.name 
      : widget.post.user.name;
  final String displayImage = isPagePost 
      ? widget.post.page!.profileImageUrl 
      : widget.post.user.profileImage;
  
  // Get verification status
  final bool isVerified = isPagePost 
      ? (widget.post.page!.isVerified ?? false)
      : (widget.post.user.isVerified ?? false);
  
  // ✅ FIX: Get the actual badge type from user/page data
  final String? badgeType = isPagePost 
      ? widget.post.page!.verificationBadgeType
      : widget.post.user.verificationBadgeType;

  return Padding(
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        GestureDetector(
          onTap: () {
            if (isPagePost) {
              print('Navigate to page: ${widget.post.page!.id}');
            } else {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => ProfileScreen(userId: widget.post.user.id),
                ),
              );
            }
          },
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: isVerified ? _getVerificationBorderColor(badgeType) : Colors.grey.shade200,
                width: isVerified ? 3 : 2,
              ),
            ),
            child: CircleAvatar(
              radius: 22,
              backgroundImage: NetworkImage(displayImage),
              backgroundColor: Colors.grey.shade100,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: GestureDetector(
                      onTap: () {
                        if (isPagePost) {
                          print('Navigate to page: ${widget.post.page!.id}');
                        } else {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => ProfileScreen(userId: widget.post.user.id),
                            ),
                          );
                        }
                      },
                      child: Text(
                        displayName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          letterSpacing: -0.2,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  // ✅ FIX: Use dynamic verification badge with correct color
                  if (isVerified) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.verified,
                      size: 18,
                      color: _getVerificationBadgeColor(badgeType),
                    ),
                  ],
                  // Follow button logic (unchanged)
                  if (!isOwnPost && !isPagePost) ...[
                    const SizedBox(width: 8),
                    if (!_isFollowing)
                      Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: _toggleFollow,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade600,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: _isFollowLoading
                                ? SizedBox(
                                    width: 40,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    'Follow',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                timeago.format(widget.post.timestamp),
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: const Color.fromARGB(0, 250, 250, 250),
            shape: BoxShape.circle,
          ),
          child: IconButton(
            icon: Icon(
              Icons.more_horiz,
              color: Colors.grey.shade700,
              size: 20,
            ),
            onPressed: () => _showPostOptions(context),
            splashRadius: 20,
          ),
        ),
      ],
    ),
  );
}

// ✅ ADD these helper methods to _PostCardState class:

/// Get verification badge color based on badge type
Color _getVerificationBadgeColor(String? badgeType) {
  switch (badgeType?.toLowerCase()) {
    case 'gold':
      return Colors.amber.shade600;
    case 'official':
      return Colors.grey.shade700;
    default:
      return Colors.blue.shade600;
  }
}

/// Get verification border color for profile picture
Color _getVerificationBorderColor(String? badgeType) {
  switch (badgeType?.toLowerCase()) {
    case 'gold':
      return Colors.amber.shade400;
    case 'official':
      return Colors.grey.shade500;
    default:
      return Colors.blue.shade400;
  }
}

  Widget _buildPostContent() {
    if (widget.post.content.isEmpty) return const SizedBox.shrink();
    
    final displayContent = _showOriginal 
        ? widget.post.content 
        : (_translatedContent ?? widget.post.content);
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Post content
          RichTextDisplay(
            text: displayContent,
            textStyle: const TextStyle(
              fontSize: 15,
              height: 1.5,
              letterSpacing: -0.1,
            ),
          ),
          
          // Translation controls
          const SizedBox(height: 8),
          _buildTranslationControls(),
        ],
      ),
    );
  }

  // NEW: Build translation controls
  Widget _buildTranslationControls() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // If translated, show "See original" option
    if (_translatedContent != null && !_showOriginal) {
      return Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle,
                  size: 14,
                  color: Colors.blue.shade600,
                ),
                const SizedBox(width: 4),
                Text(
                  'Translated to $_translatedLanguage',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.blue.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () {
              setState(() {
                _showOriginal = true;
              });
            },
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'See original',
              style: TextStyle(
                fontSize: 12,
                color: Colors.blue.shade600,
              ),
            ),
          ),
        ],
      );
    }

    // If showing original after translation, show "See translation" option
    if (_translatedContent != null && _showOriginal) {
      return TextButton.icon(
        onPressed: () {
          setState(() {
            _showOriginal = false;
          });
        },
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: Icon(
          Icons.translate,
          size: 14,
          color: Colors.blue.shade600,
        ),
        label: Text(
          'See translation',
          style: TextStyle(
            fontSize: 12,
            color: Colors.blue.shade600,
          ),
        ),
      );
    }

    // Show "Translate" button if not translated yet
    return _isTranslating
        ? Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.blue.shade600,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Translating...',
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          )
        : TextButton.icon(
            onPressed: _showTranslationOptions,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: Icon(
              Icons.translate,
              size: 14,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
            label: Text(
              'Translate',
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
            ),
          );
  }

  // NEW: Show translation options dialog
  void _showTranslationOptions() {
    TranslationService.showTranslationDialog(
      context,
      text: widget.post.content,
      onTranslated: (translatedText, languageName) {
        setState(() {
          _translatedContent = translatedText;
          _translatedLanguage = languageName;
          _showOriginal = false;
        });
        
        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text('Translated to $languageName'),
              ],
            ),
            backgroundColor: Colors.green.shade600,
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPoll() {
    if (widget.post.pollQuestion == null || widget.post.pollOptions == null) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.grey.shade50,
              Colors.grey.shade100.withOpacity(0.5),
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Colors.grey.shade200,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.poll,
                    color: Colors.blue.shade600,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.post.pollQuestion!,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: Colors.grey.shade800,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            ...widget.post.pollOptions!.asMap().entries.map((entry) {
              int index = entry.key;
              PollOption option = entry.value;
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index < widget.post.pollOptions!.length - 1 ? 12 : 0,
                ),
                child: _buildPollOption(option),
              );
            }).toList(),
            if (widget.post.hasVoted) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.blue.shade100,
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.how_to_vote,
                      color: Colors.blue.shade600,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_calculateTotalVotes()} total votes',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.blue.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPollOption(PollOption option) {
    final totalVotes = _calculateTotalVotes();
    final voteCount = _getIntValue(option.voteCount);
    final percentage = totalVotes > 0 ? (voteCount / totalVotes) * 100.0 : 0.0;
    final hasVoted = widget.post.hasVoted;
    final isSelected = option.isSelected;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: hasVoted ? null : () => _voteOnPoll(option.id),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _getOptionBackgroundColor(hasVoted, isSelected, percentage),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _getOptionBorderColor(hasVoted, isSelected),
                width: _getOptionBorderWidth(hasVoted, isSelected),
              ),
              boxShadow: isSelected && hasVoted
                  ? [
                      BoxShadow(
                        color: Colors.blue.shade200.withOpacity(0.4),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              children: [
                // Background progress bar for voted state
                if (hasVoted)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: LinearProgressIndicator(
                        value: percentage / 100,
                        backgroundColor: Colors.transparent,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isSelected
                              ? Colors.blue.shade100.withOpacity(0.3)
                              : Colors.grey.shade100.withOpacity(0.3),
                        ),
                        minHeight: double.infinity,
                      ),
                    ),
                  ),
                // Content
                Row(
                  children: [
                    // Option indicator
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _getIndicatorColor(hasVoted, isSelected),
                        border: Border.all(
                          color: _getIndicatorBorderColor(hasVoted, isSelected),
                          width: 2,
                        ),
                      ),
                      child: isSelected && hasVoted
                          ? Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 16,
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    // Option text
                    Expanded(
                      child: Text(
                        option.text,
                        style: TextStyle(
                          fontWeight: isSelected && hasVoted
                              ? FontWeight.w700
                              : FontWeight.w600,
                          fontSize: 15,
                          color: _getTextColor(hasVoted, isSelected),
                          height: 1.3,
                        ),
                      ),
                    ),
                    // Vote information
                    if (hasVoted) ...[
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${percentage.toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? Colors.blue.shade700
                                  : Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$voteCount vote${voteCount == 1 ? '' : 's'}',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      const SizedBox(width: 8),
                      Icon(
                        Icons.radio_button_unchecked,
                        color: Colors.grey.shade400,
                        size: 20,
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Helper methods for styling
  Color _getOptionBackgroundColor(bool hasVoted, bool isSelected, double percentage) {
    if (!hasVoted) {
      return Colors.white;
    }
    if (isSelected) {
      return Colors.blue.shade50;
    }
    return const Color.fromARGB(255, 136, 136, 136);
  }

  Color _getOptionBorderColor(bool hasVoted, bool isSelected) {
    if (!hasVoted) {
      return Colors.grey.shade300;
    }
    if (isSelected) {
      return Colors.blue.shade300;
    }
    return Colors.grey.shade200;
  }

  double _getOptionBorderWidth(bool hasVoted, bool isSelected) {
    if (isSelected && hasVoted) {
      return 1.5;
    }
    return 1.0;
  }

  Color _getIndicatorColor(bool hasVoted, bool isSelected) {
    if (isSelected && hasVoted) {
      return Colors.blue.shade600;
    }
    if (hasVoted) {
      return Colors.grey.shade100;
    }
    return Colors.white;
  }

  Color _getIndicatorBorderColor(bool hasVoted, bool isSelected) {
    if (isSelected && hasVoted) {
      return Colors.blue.shade600;
    }
    if (hasVoted) {
      return Colors.grey.shade300;
    }
    return Colors.grey.shade400;
  }

  Color _getTextColor(bool hasVoted, bool isSelected) {
    if (isSelected && hasVoted) {
      return Colors.blue.shade800;
    }
    return Colors.grey.shade800;
  }



int _calculateTotalVotes() {
  if (widget.post.pollOptions == null) return 0;
  return widget.post.pollOptions!.fold<int>(0, (sum, option) => sum + _getIntValue(option.voteCount));
}


// Add this helper method to safely convert any value to int
int _getIntValue(dynamic value) {
  if (value == null) return 0;
  if (value is int) return value;
  if (value is String) {
    return int.tryParse(value) ?? 0;
  }
  if (value is double) return value.round();
  return 0;
}




void _voteOnPoll(String optionId) async {
  try {
    // Call your API to vote on the poll
    final apiService = Provider.of<ApiService>(context, listen: false);
    final result = await apiService.voteOnPoll(widget.post.id, optionId);
    
    if (result['success']) {
      // Refresh the post to get updated poll data
      // You might want to implement a refresh mechanism here
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Vote submitted!'),
          duration: Duration(seconds: 2),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to vote: ${result['message']}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error voting: $e'),
        backgroundColor: Colors.red,
      ),
    );
  }
}

  Widget _buildPostMedia() {
  // ✅ DEBUG: Log what we're receiving
  print('🖼️ POST MEDIA DEBUG for post ${widget.post.id}:');
  print('  - mediaUrls: ${widget.post.mediaUrls}');
  print('  - mediaTypes: ${widget.post.mediaTypes}');
  print('  - mediaCount: ${widget.post.mediaCount}');
  print('  - hasMedia: ${widget.post.hasMedia}');
  print('  - hasMultipleMedia: ${widget.post.hasMultipleMedia}');
  
  // Check if post has multiple media (new system)
  if (widget.post.mediaUrls != null && widget.post.mediaUrls!.isNotEmpty) {
    print('  ✅ Using multi-media display with ${widget.post.mediaUrls!.length} items');
    
    // ✅ Validate that we have matching arrays
    if (widget.post.mediaTypes == null || 
        widget.post.mediaTypes!.length != widget.post.mediaUrls!.length) {
      print('  ⚠️ WARNING: mediaTypes length mismatch!');
      print('     mediaUrls length: ${widget.post.mediaUrls!.length}');
      print('     mediaTypes length: ${widget.post.mediaTypes?.length ?? 0}');
      
      // Create default types if missing
      final types = List<String>.filled(
        widget.post.mediaUrls!.length, 
        'image'
      );
      
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: MultiMediaDisplay(
            mediaUrls: widget.post.mediaUrls!,
            mediaTypes: types,
            postId: widget.post.id,
          ),
        ),
      );
    }
    
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: MultiMediaDisplay(
          mediaUrls: widget.post.mediaUrls!,
          mediaTypes: widget.post.mediaTypes!,
          postId: widget.post.id,
        ),
      ),
    );
  }
  
  // Fallback to single media (old system - backward compatibility)
  final String? mediaUrl = widget.post.mediaUrl;
  final String? mediaType = widget.post.mediaType;
  
  if (mediaUrl == null || mediaUrl.isEmpty) {
    print('  ℹ️ No media to display');
    return const SizedBox.shrink(); 
  }

  print('  ℹ️ Using single media display (backward compatibility)');
  
  return Padding(
    padding: const EdgeInsets.only(top: 12),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: _buildMediaContent(mediaUrl, mediaType),
    ),
  );
}

  Widget _buildMediaContent(String mediaUrl, String? mediaType) {
  switch (mediaType) {
    case 'image':
      return _buildImageMedia(mediaUrl);
    case 'video':
      return _buildVideoMedia(mediaUrl);
    case 'audio':
      return _buildAudioMedia(mediaUrl);
    default:
      if (mediaUrl.toLowerCase().contains(RegExp(r'\.(jpg|jpeg|png|gif|webp)(\?|$)'))) {
        return _buildImageMedia(mediaUrl);
      } else if (mediaUrl.toLowerCase().contains(RegExp(r'\.(mp4|mov|avi|mkv|webm)(\?|$)'))) {
        return _buildVideoMedia(mediaUrl);
      } else if (mediaUrl.toLowerCase().contains(RegExp(r'\.(mp3|wav|aac|m4a)(\?|$)'))) {
        return _buildAudioMedia(mediaUrl);
      }
      return _buildGenericMedia(mediaUrl, mediaType);
  }
}

Widget _buildImageMedia(String imageUrl) {
  return GestureDetector(
    onTap: () => _showFullScreenImage(context, imageUrl),
    onDoubleTap: () async {
      // Trigger like animation overlay
      if (mounted) {
        final overlay = OverlayEntry(
          builder: (context) => Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 800),
              builder: (context, value, child) {
                return Opacity(
                  opacity: 1.0 - value,
                  child: Transform.scale(
                    scale: 0.5 + (value * 1.5),
                    child: Icon(
                      Icons.favorite,
                      color: Colors.red.shade500,
                      size: 100,
                    ),
                  ),
                );
              },
            ),
          ),
        );
        
        Overlay.of(context).insert(overlay);
        Future.delayed(const Duration(milliseconds: 800), () {
          overlay.remove();
        });
      }
    },
    child: AspectRatio(
      aspectRatio: 16 / 24, // Twitter-like aspect ratio image size
      child: Image.network(
        imageUrl,
        fit: BoxFit.cover, // Changed to cover for consistency
        width: double.infinity,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            color: Colors.grey.shade100,
            child: Center(
              child: CircularProgressIndicator(
                value: loadingProgress.expectedTotalBytes != null
                    ? loadingProgress.cumulativeBytesLoaded /
                        loadingProgress.expectedTotalBytes!
                    : null,
                strokeWidth: 2,
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: Colors.grey.shade100,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.image_not_supported, 
                       color: Colors.grey.shade400, size: 32),
                  const SizedBox(height: 8),
                  Text(
                    'Unable to load image',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );
}

Widget _buildVideoMedia(String videoUrl) {
  return AspectRatio(
    aspectRatio: 16 / 14, // Consistent aspect ratio like Twitter
    child: Container(
      color: Colors.black,
      child: PersistentVideoPlayer(
        videoUrl: videoUrl,
        postId: widget.post.id,
        key: ValueKey('post_video_${widget.post.id}'),
      ),
    ),
  );
}

  Widget _buildAudioMedia(String audioUrl) {
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.grey.shade50,
      borderRadius: BorderRadius.circular(16),
    ),
    child: CompactAudioPlayer(
      audioUrl: audioUrl,
      title: 'Audio from ${widget.post.user.name}',
      onFullScreenTap: () => _showFullAudioPlayer(context, audioUrl),
    ),
  );
}

  Widget _buildGenericMedia(String mediaUrl, String? mediaType) {
  return AspectRatio(
    aspectRatio: 16 / 9,
    child: Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.attachment, size: 28, color: Colors.grey.shade500),
            const SizedBox(height: 8),
            Text(
              'Media File${mediaType != null ? ' ($mediaType)' : ''}',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

  Widget _buildPostActions() {
  return PostReactionBar(
    postId: widget.post.id,
    initialIsLiked: widget.post.isLiked ?? false,
    initialLikesCount: widget.post.likes,
    initialUserReaction: widget.post.userReaction,
    initialReactionCounts: widget.post.reactionCounts,
    commentsCount: commentsCount,
    viewsCount: viewsCount,
    sharesCount: sharesCount,
    onCommentsTap: () => _showCommentsBottomSheet(context),
    onShareTap: () => _showShareOptions(context),
  );
}


  Widget _buildViewsCounter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.remove_red_eye_outlined,
            color: Colors.grey.shade600,
            size: 20,
          ),
          if (viewsCount > 0) ...[
            const SizedBox(width: 6),
            Text(
              _formatCount(viewsCount),
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required Widget icon,
    required int? count,
    required VoidCallback onTap,
    bool isActive = false,
    Color? activeColor,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              if (count != null && count > 0) ...[
                const SizedBox(width: 6),
                Text(
                  _formatCount(count),
                  style: TextStyle(
                    color: isActive ? activeColor : Colors.grey.shade600,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatCount(int count) {
    if (count < 1000) return count.toString();
    if (count < 1000000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '${(count / 1000000).toStringAsFixed(1)}M';
  }

  void _showFullAudioPlayer(BuildContext context, String audioUrl) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(Icons.audiotrack, color: Colors.blue.shade600, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Audio Player',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 24),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              FullFeaturedAudioPlayer(
                audioUrl: audioUrl,
                title: 'Audio from ${widget.post.user.name}',
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPostOptions(BuildContext context) {
  final auth = Provider.of<AuthProvider>(context, listen: false);
  final currentUserId = auth.user?['id']?.toString();
  final isOwner = currentUserId == widget.post.user.id.toString();
  final isPagePost = widget.post.page != null;
  final hasMedia = widget.post.hasMedia;

  showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          
          // Edit option (only for owner)
          if (isOwner)
            _buildBottomSheetOption(
              context,
              Icons.edit_outlined,
              'Edit Post',
              () {
                Navigator.pop(context);
                _showEditDialog();
              },
            ),
          
          // Delete option (only for owner)
          if (isOwner)
            _buildBottomSheetOption(
              context,
              Icons.delete_outline,
              'Delete Post',
              _deletePost,
              isDestructive: true,
              isLoading: _isDeleting,
            ),
          
          // Download/Save option
          if (hasMedia)
            _buildBottomSheetOption(
              context,
              Icons.download_outlined,
              'Save Post',
              () {
                Navigator.pop(context);
                _downloadMedia();
              },
              isLoading: _isDownloading,
            ),
          
          // Hide Post (only if not owner)
          if (!isOwner)
            _buildBottomSheetOption(
              context,
              Icons.visibility_off_outlined,
              'Hide Post',
              () {
                Navigator.pop(context);
                _hidePost();
              },
            ),
          
          // Report Post (only if not owner)
          if (!isOwner)
            _buildBottomSheetOption(
              context,
              Icons.flag_outlined,
              'Report Post',
              () async {
                Navigator.pop(context);
                // Show report dialog
                final result = await showDialog<bool>(
                  context: context,
                  builder: (context) => ReportPostDialog(
                    postId: widget.post.id,
                    postAuthorName: widget.post.user.name,
                  ),
                );
                
                if (result == true && mounted) {
                  // Optionally hide the post after reporting
                  _hidePost();
                }
              },
            ),
          
          // Unfollow User (only if not owner and not page post)
          if (!isOwner && !isPagePost && _isFollowing)
            _buildBottomSheetOption(
              context,
              Icons.person_remove_outlined,
              'Unfollow User',
              () {
                Navigator.pop(context);
                _toggleFollow();
              },
            ),
        ],
      ),
    ),
  );
}

void _showEditDialog() {
  showDialog(
    context: context,
    builder: (context) => EditPostDialog(
      post: widget.post,
      onPostUpdated: (updatedPost) {
        // Call the refresh callback
        if (widget.onPostUpdated != null) {
          widget.onPostUpdated!();
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Post updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
      },
    ),
  );
}

  Widget _buildBottomSheetOption(
  BuildContext context,
  IconData icon,
  String title,
  VoidCallback onTap, {
  bool isDestructive = false,
  bool isLoading = false,
}) {
  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: isLoading ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Row(
          children: [
            if (isLoading)
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: isDestructive ? Colors.red : Colors.grey.shade700,
                ),
              )
            else
              Icon(
                icon,
                color: isDestructive ? Colors.red : Colors.grey.shade700,
                size: 22,
              ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: isDestructive ? Colors.red : null,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

  void _showShareOptions(BuildContext context) async {
  setState(() {
    sharesCount++;
  });

  // Use custom scheme for better app detection
  final deepLink = 'mash://post/${widget.post.id}';
  final webLink = 'https://mash.lethuhambo.co.za/share/post/${widget.post.id}';
  
  final shareText = '''
Check out this post on Mash:

${widget.post.content.isNotEmpty ? widget.post.content : 'Shared from Mash'}

$webLink
''';

  try {
    await Share.share(
      shareText,
      subject: 'Shared from Mash',
    );
  } catch (e) {
    print('Share error: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to share: $e'),
          backgroundColor: Colors.red.shade600,
        ),
      );
    }
  }
}

  Widget _buildShareOption(BuildContext context, IconData icon, String label, Color color) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Navigator.pop(context);
          setState(() {
            sharesCount++;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Shared via $label')),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 60,
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFullScreenImage(BuildContext context, String imageUrl) {
  showDialog(
    context: context,
    builder: (BuildContext context) {
      return Dialog(
        insetPadding: EdgeInsets.zero,
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                panEnabled: false, // Disable panning
                scaleEnabled: true, // Keep zoom enabled
                minScale: 1.0, // Start at normal size
                maxScale: 4.0, // Allow zoom up to 4x
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Center(
                      child: CircularProgressIndicator(
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded /
                                loadingProgress.expectedTotalBytes!
                            : null,
                        color: Colors.white,
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error, color: Colors.white, size: 40),
                          const SizedBox(height: 10),
                          const Text(
                            'Failed to load image',
                            style: TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            Positioned(
              top: 50,
              right: 20,
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white, size: 24),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            // Add tap to close anywhere on screen
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                behavior: HitTestBehavior.translucent,
                child: Container(color: Colors.transparent),
              ),
            ),
          ],
        ),
      );
    },
  );
}

  void _showCommentsBottomSheet(BuildContext context) {
    // Track that user opened comments
    // The actual comment tracking happens in CommentsService
    
    final auth = Provider.of<AuthProvider>(context, listen: false);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => CommentsBottomSheet(
        postId: widget.post.id,
        currentUser: auth.user,
        onCommentAdded: (int newCount) {
          setState(() {
            commentsCount = newCount;
          });
        },
      ),
    );
  }
}

// Compact Audio Player Widget
class CompactAudioPlayer extends StatefulWidget {
  final String audioUrl;
  final String? title;
  final VoidCallback? onFullScreenTap;

  const CompactAudioPlayer({
    Key? key,
    required this.audioUrl,
    this.title,
    this.onFullScreenTap,
  }) : super(key: key);

  @override
  _CompactAudioPlayerState createState() => _CompactAudioPlayerState();
}

class _CompactAudioPlayerState extends State<CompactAudioPlayer> {
  late AudioPlayer _audioPlayer;
  bool _isPlaying = false;
  bool _isLoading = false;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();
    _setupAudioPlayer();
  }

  void _setupAudioPlayer() {
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
          _isLoading = false;
        });
      }
    });

    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
        });
      }
    });
  
  }

  Future<void> _togglePlayPause() async {
    try {
      if (_hasError) {
        setState(() {
          _hasError = false;
        });
      }

      setState(() {
        _isLoading = true;
      });

      if (_isPlaying) {
        await _audioPlayer.pause();
      } else {
        await _audioPlayer.play(UrlSource(widget.audioUrl));
      }
    } catch (e) {
      setState(() {
        _hasError = true;
        _isLoading = false;
        _isPlaying = false;
      });
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 70,
      decoration: BoxDecoration(
        color: const Color.fromARGB(0, 0, 0, 0),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.shade100),
      ),
      child: Row(
        children: [
          // Play/Pause Button
          Container(
            width: 50,
            height: 50,
            margin: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color.fromARGB(0, 255, 115, 0),
              shape: BoxShape.circle,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _togglePlayPause,
                borderRadius: BorderRadius.circular(25),
                child: Center(
                  child: _isLoading
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: const Color.fromARGB(255, 255, 136, 0),
                          ),
                        )
                      : Icon(
                          _hasError
                              ? Icons.refresh
                              : _isPlaying
                                  ? Icons.pause
                                  : Icons.play_arrow,
                          color: _hasError
                              ? const Color.fromARGB(255, 214, 0, 0)
                              : const Color.fromARGB(255, 255, 123, 0),
                          size: 24,
                        ),
                ),
              ),
            ),
          ),
          // Audio Info
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title ?? 'Audio File',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: const Color.fromARGB(255, 68, 68, 68),
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  _hasError 
                      ? 'Error playing audio' 
                      : _isPlaying 
                          ? 'Now playing...' 
                          : 'Tap to play',
                  style: TextStyle(
                    fontSize: 12,
                    color: _hasError ? const Color.fromARGB(255, 209, 3, 0) : Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          // Full Screen Button
          if (widget.onFullScreenTap != null)
            Container(
              margin: const EdgeInsets.only(right: 4),
              child: IconButton(
                icon: Icon(
                  Icons.open_in_full,
                  color: const Color.fromARGB(255, 255, 136, 0),
                  size: 20,
                ),
                onPressed: widget.onFullScreenTap,
                tooltip: 'Open full player',
              ),
            ),
          // Audio Icon
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Icon(
              Icons.audiotrack,
              color: const Color.fromARGB(255, 255, 136, 0),
              size: 20,
            ),
          ),
        ],
      ),
    );
  }
}

// Full Featured Audio Player Widget
class FullFeaturedAudioPlayer extends StatefulWidget {
  final String audioUrl;
  final String? title;

  const FullFeaturedAudioPlayer({
    Key? key,
    required this.audioUrl,
    this.title,
  }) : super(key: key);

  @override
  _FullFeaturedAudioPlayerState createState() => _FullFeaturedAudioPlayerState();
}

class _FullFeaturedAudioPlayerState extends State<FullFeaturedAudioPlayer>
    with TickerProviderStateMixin {
  late AudioPlayer _audioPlayer;
  bool _isPlaying = false;
  bool _isLoading = false;
  bool _hasError = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  
  late AnimationController _playButtonController;
  late Animation<double> _playButtonAnimation;

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();
    _setupAudioPlayer();
    
    _playButtonController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _playButtonAnimation = Tween<double>(
      begin: 1.0,
      end: 1.1,
    ).animate(CurvedAnimation(
      parent: _playButtonController,
      curve: Curves.elasticOut,
    ));
  }

  void _setupAudioPlayer() {
    _audioPlayer.onDurationChanged.listen((duration) {
      if (mounted) {
        setState(() {
          _duration = duration;
        });
      }
    });

    _audioPlayer.onPositionChanged.listen((position) {
      if (mounted) {
        setState(() {
          _position = position;
        });
      }
    });

    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
          _isLoading = state == PlayerState.playing && _position.inSeconds == 0;
        });
      }
    });

    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _position = Duration.zero;
        });
      }
    });
  }

  Future<void> _togglePlayPause() async {
    try {
      if (_hasError) {
        setState(() {
          _hasError = false;
        });
      }

      if (_isPlaying) {
        await _audioPlayer.pause();
      } else {
        _playButtonController.forward().then((_) {
          _playButtonController.reverse();
        });
        
        setState(() {
          _isLoading = true;
        });

        if (_position.inSeconds == 0) {
          await _audioPlayer.play(UrlSource(widget.audioUrl));
        } else {
          await _audioPlayer.resume();
        }
      }
    } catch (e) {
      setState(() {
        _hasError = true;
        _isLoading = false;
        _isPlaying = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error playing audio: ${e.toString()}'),
            backgroundColor: Colors.red.shade600,
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: _togglePlayPause,
            ),
          ),
        );
      }
    }
  }

  Future<void> _seekTo(double value) async {
    final position = Duration(milliseconds: (value * _duration.inMilliseconds).round());
    await _audioPlayer.seek(position);
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes.remainder(60));
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _playButtonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color.fromARGB(0, 227, 242, 253),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color.fromARGB(0, 187, 222, 251)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Audio Info
          if (widget.title != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.only(bottom: 20),
              child: Text(
                widget.title!,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade800,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          
          // Play Button
          _buildPlayButton(),
          
          const SizedBox(height: 24),
          
          // Progress Section
          _buildProgressSection(),
        ],
      ),
    );
  }

  Widget _buildPlayButton() {
    return AnimatedBuilder(
      animation: _playButtonAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _playButtonAnimation.value,
          child: Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: _hasError ? Colors.red.shade100 : const Color.fromARGB(0, 187, 222, 251),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: const Color.fromARGB(0, 0, 0, 0),
              child: InkWell(
                onTap: _togglePlayPause,
                borderRadius: BorderRadius.circular(40),
                child: Center(
                  child: _buildPlayButtonIcon(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildPlayButtonIcon() {
    if (_isLoading) {
      return SizedBox(
        width: 32,
        height: 32,
        child: CircularProgressIndicator(
          strokeWidth: 3,
          color: const Color.fromARGB(255, 255, 136, 0),
        ),
      );
    }

    if (_hasError) {
      return Icon(
        Icons.refresh,
        color: Colors.red.shade700,
        size: 32,
      );
    }

    return Icon(
      _isPlaying ? Icons.pause : Icons.play_arrow,
      color: const Color.fromARGB(255, 255, 136, 0),
      size: 32,
    );
  }

  Widget _buildProgressSection() {
    return Column(
      children: [
        Row(
          children: [
            Text(
              _formatDuration(_position),
              style: TextStyle(
                fontSize: 14,
                color: const Color.fromARGB(255, 255, 136, 0),
                fontWeight: FontWeight.w500,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildProgressSlider(),
              ),
            ),
            Text(
              _formatDuration(_duration),
              style: TextStyle(
                fontSize: 14,
                color: const Color.fromARGB(255, 255, 136, 0),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Progress percentage
        Text(
          _duration.inMilliseconds > 0
              ? '${((_position.inMilliseconds / _duration.inMilliseconds) * 100).toInt()}% completed'
              : 'Loading...',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade500,
          ),
        ),
      ],
    );
  }

  Widget _buildProgressSlider() {
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        activeTrackColor: const Color.fromARGB(255, 255, 185, 120),
        inactiveTrackColor: Colors.grey.shade300,
        thumbColor: const Color.fromARGB(255, 255, 136, 0),
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
        trackHeight: 4,
      ),
      child: Slider(
        value: _duration.inMilliseconds > 0
            ? _position.inMilliseconds / _duration.inMilliseconds
            : 0.0,
        onChanged: _duration.inMilliseconds > 0
            ? (value) {
                _seekTo(value);
              }
            : null,
      ),
    );
  }
}



class CommentsBottomSheet extends StatefulWidget {
  final String postId;
  final Map<String, dynamic>? currentUser;
  final Function(int) onCommentAdded;

  const CommentsBottomSheet({
    super.key,
    required this.postId,
    required this.currentUser,
    required this.onCommentAdded,
  });

  @override
  _CommentsBottomSheetState createState() => _CommentsBottomSheetState();
}

class _CommentsBottomSheetState extends State<CommentsBottomSheet> {
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  // Add voice recording variables
  final VoiceRecordingService _voiceService = VoiceRecordingService();
  bool _showVoiceRecorder = false;
  bool _isRecording = false;
  bool _isSendingVoiceNote = false;
  List<Map<String, dynamic>> _comments = [];
  bool _isLoading = false;
  bool _isSubmitting = false;
  int _currentPage = 1;
  bool _hasMore = true;
  String? _replyingToCommentId;
  String? _replyingToUsername;
  

  @override
  void initState() {
    super.initState();
    _loadComments();
    // Set up voice service listener
    _voiceService.addListener(_onVoiceStateChanged);
    
    // Set context for voice service
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _voiceService.setContext(context);
    });

    
  }

  @override
  void dispose() {
    _commentController.dispose();
    _focusNode.dispose();
    _voiceService.removeListener(_onVoiceStateChanged);
    _voiceService.dispose();
    super.dispose();
  }

  void _onVoiceStateChanged() {
    setState(() {
      _isRecording = _voiceService.isRecording;
    });
  }

  Future<void> _loadComments({bool refresh = false}) async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      if (refresh) {
        _currentPage = 1;
        _hasMore = true;
        _comments.clear();
      }
    });

    try {
      final commentsService = Provider.of<CommentsService>(context, listen: false);
      final result = await commentsService.getComments(widget.postId, page: _currentPage);

      if (result['success']) {
        // Process comments to build nested structure
        final newComments = _processComments(result['comments'] as List<CommentModel>);
        
        setState(() {
          _comments.addAll(newComments);
          _hasMore = result['hasMore'];
          _currentPage++;
        });
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> _processComments(List<CommentModel> comments) {
    return comments.map((comment) => {
      'id': comment.id,
      'post_id': comment.postId,
      'user': {
        'id': comment.user.id,
        'name': comment.user.name,
        'profile_image': comment.user.profileImage,
      },
      'content': comment.content,
      'voice_note_url': comment.voiceNoteUrl, // ADD VOICE NOTE FIELDS
      'voice_note_duration': comment.voiceNoteDuration,
      'created_at': comment.createdAt.toIso8601String(),
      'likes_count': comment.likesCount,
      'is_liked': comment.isLiked,
      'replies_count': comment.repliesCount,
      'replies': comment.replies?.map((reply) => _commentToMap(reply)).toList() ?? [],
    }).toList();
  }

  Map<String, dynamic> _commentToMap(CommentModel comment) {
    return {
      'id': comment.id,
      'post_id': comment.postId,
      'user': {
        'id': comment.user.id,
        'name': comment.user.name,
        'profile_image': comment.user.profileImage,
      },
      'content': comment.content,
      'voice_note_url': comment.voiceNoteUrl,
      'voice_note_duration': comment.voiceNoteDuration,
      'created_at': comment.createdAt.toIso8601String(),
      'likes_count': comment.likesCount,
      'is_liked': comment.isLiked,
    };
  }

  // In widgets/post_card.dart - Update the add comment method

Future<void> _addComment() async {
  // If we're recording, stop and send the voice note instead
  if (_isRecording) {
    await _stopRecordingAndSend();
    return;
  }

  // Handle text comment
  if (_commentController.text.trim().isEmpty || _isSubmitting) return;

  setState(() {
    _isSubmitting = true;
  });

  try {
    final commentsService = Provider.of<CommentsService>(context, listen: false);
    
    if (_replyingToCommentId != null) {
      // Add as reply
      await _addReply(_replyingToCommentId!, _commentController.text.trim());
    } else {
      // Add as regular comment
      final result = await commentsService.addComment(
        widget.postId,
        _commentController.text.trim(),
        parentId: _replyingToCommentId,
      );

      if (result['success']) {
        _commentController.clear();
        _focusNode.unfocus();
        _cancelReply();
        await _loadComments(refresh: true);
        widget.onCommentAdded(_comments.length);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['message'] ?? 'Comment added successfully'),
              backgroundColor: Colors.green.shade600,
            ),
          );
        }
      }
    }
  } catch (e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to add comment: $e'),
          backgroundColor: Colors.red.shade600,
        ),
      );
    }
  } finally {
    if (mounted) {
      setState(() {
        _isSubmitting = false;
      });
    }
  }
}

  Future<void> _addReply(String commentId, String content) async {
    try {
      final commentsService = Provider.of<CommentsService>(context, listen: false);
      final result = await commentsService.addComment(
        widget.postId,
        content,
        parentId: commentId,
      );

      if (result['success']) {
        _commentController.clear();
        _focusNode.unfocus();
        _cancelReply();
        await _loadComments(refresh: true);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Reply added successfully'),
              backgroundColor: Colors.green.shade600,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to add reply: $e'),
            backgroundColor: Colors.red.shade600,
          ),
        );
      }
    }
  }

  Future<void> _startRecording() async {
    try {
      print('🎤 Starting voice recording...');
      
      // Check permissions first
      final canRecord = await _voiceService.canRecord(context);
      if (!canRecord) {
        // Request permissions if not granted
        final hasPermission = await _voiceService.requestRecordingPermissions(context);
        if (!hasPermission) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Microphone and storage permissions are required for voice recording'),
                backgroundColor: Colors.red,
                duration: Duration(seconds: 3),
              ),
            );
          }
          return;
        }
      }

      // Start recording
      final success = await _voiceService.startRecording(context);
      
      if (success && mounted) {
        setState(() {
          _showVoiceRecorder = true;
          _isRecording = true;
        });
        
        print('🎤 Recording started successfully');
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to start recording'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      print('❌ Error starting recording: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Recording error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
Future<void> _stopRecordingAndSend() async {
  if (!_isRecording) return;

  try {
    print('🎤 Stopping recording and preparing to send...');
    
    setState(() {
      _isSendingVoiceNote = true;
    });

    // Stop the recording
    final filePath = await _voiceService.stopRecording();
    
    if (filePath == null) {
      throw Exception('Failed to stop recording - no file path returned');
    }

    print('🎤 Recording stopped, file path: $filePath');
    print('🎤 Recording duration: ${_voiceService.recordingDuration} seconds');

    // Enhanced file verification
    final fileVerified = await _verifyFileExists(filePath);
    if (!fileVerified) {
      throw Exception('Voice note file not found after recording');
    }

    await _sendVoiceNote(filePath, _voiceService.recordingDuration);

  } catch (e) {
    print('❌ Error stopping/sending recording: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to send voice note: $e'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  } finally {
    if (mounted) {
      setState(() {
        _showVoiceRecorder = false;
        _isRecording = false;
        _isSendingVoiceNote = false;
      });
    }
  }
}



Future<bool> _verifyFileExists(String filePath) async {
  try {
    final file = File(filePath);
    bool exists = await file.exists();
    
    if (exists) {
      final fileSize = await file.length();
      print('✅ File verified: $filePath');
      print('📊 File size: ${fileSize ~/ 1024} KB');
      return fileSize > 0;
    }
    
    // If file doesn't exist at given path, search for it
    print('🔍 File not found at $filePath, searching...');
    
    final filename = filePath.split('/').last;
    final Directory appDir = await getApplicationCacheDirectory();
    
    // Check common locations
    final possiblePaths = [
      filePath,
      '${appDir.path}/voice_notes/$filename',
      '${appDir.path}/$filename',
      '${appDir.path}/cache/voice_notes/$filename',
    ];
    
    for (final path in possiblePaths) {
      final testFile = File(path);
      if (await testFile.exists()) {
        final size = await testFile.length();
        print('✅ Found file at: $path (${size ~/ 1024} KB)');
        return true;
      }
    }
    
    print('❌ File not found in any location');
    return false;
    
  } catch (e) {
    print('❌ File verification error: $e');
    return false;
  }
}

  // FIXED: Cancel recording method
  Future<void> _cancelRecording() async {
    if (_isRecording) {
      print('🎤 Cancelling recording...');
      await _voiceService.cancelRecording();
      
      if (mounted) {
        setState(() {
          _showVoiceRecorder = false;
          _isRecording = false;
        });
      }
    }
  }

  Future<void> _sendVoiceNote(String filePath, int duration) async {
  try {
    print('🎤 Starting voice note upload process...');
    print('🎤 File path: $filePath');
    print('🎤 Duration: $duration seconds');

    // FIXED: Verify file before sending
    final fileVerified = await _voiceService.verifyRecordingFile(filePath);
    if (!fileVerified) {
      throw Exception('Voice note file verification failed');
    }

    final commentsService = Provider.of<CommentsService>(context, listen: false);
    
    print('📤 Uploading voice note to server...');
    
    final result = await commentsService.addCommentWithVoiceNote(
      widget.postId, 
      filePath, 
      duration,
      parentId: _replyingToCommentId,
    );

    if (result['success']) {
      print('✅ Voice note sent successfully');
      
      // Clean up temporary file after successful upload
      try {
        final file = File(filePath);
        if (await file.exists()) {
          await file.delete();
          print('🗑️ Temporary voice note file deleted');
        }
      } catch (e) {
        print('⚠️ Could not delete temporary file: $e');
      }
      
      // Clear the reply state if any
      _cancelReply();
      
      // Refresh comments
      await _loadComments(refresh: true);
      
      // Update comment count
      widget.onCommentAdded(_comments.length);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result['message'] ?? 'Voice note sent successfully'),
            backgroundColor: Colors.green.shade600,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } else {
      throw Exception(result['message'] ?? 'Failed to send voice note');
    }
  } catch (e) {
    print('❌ Error sending voice note: $e');
    
    // Provide more specific error messages
    String errorMessage = 'Failed to send voice note';
    if (e.toString().contains('m4a') || e.toString().contains('file type')) {
      errorMessage = 'Voice note format not supported. Please try recording again.';
    } else if (e.toString().contains('network') || e.toString().contains('connection')) {
      errorMessage = 'Network error. Please check your connection and try again.';
    } else if (e.toString().contains('validation') || e.toString().contains('422')) {
      errorMessage = 'Invalid voice note format. Please try recording again.';
    }
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMessage),
          backgroundColor: Colors.red.shade600,
          duration: const Duration(seconds: 4),
        ),
      );
    }
    rethrow;
  }
}

  Future<void> _stopRecording() async {
    final filePath = await _voiceService.stopRecording();
    if (filePath != null) {
      await _sendVoiceNote(filePath, _voiceService.recordingDuration);
    }
    setState(() {
      _showVoiceRecorder = false;
    });
  }

  
  

  Future<void> _toggleCommentLike(String commentId, bool isLiked) async {
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      await apiService.toggleCommentLike(commentId);
      await _loadComments(refresh: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to like comment: $e')),
        );
      }
    }
  }

  void _startReply(String commentId, String username) {
    setState(() {
      _replyingToCommentId = commentId;
      _replyingToUsername = username;
      _commentController.text = '@$username ';
      _commentController.selection = TextSelection.fromPosition(
        TextPosition(offset: _commentController.text.length),
      );
    });
    _focusNode.requestFocus();
  }

  void _cancelReply() {
    setState(() {
      _replyingToCommentId = null;
      _replyingToUsername = null;
      _commentController.clear();
    });
  }

  int _ensureInt(dynamic value) {
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }

  // FIXED: Add this helper method to check for voice notes
  bool _hasVoiceNote(Map<String, dynamic> comment) {
    return comment['voice_note_url'] != null && 
           comment['voice_note_url'].toString().isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF000000) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Handle bar
          Container(
            margin: const EdgeInsets.symmetric(vertical: 12),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text(
                      'Comments',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    if (_comments.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _formatCount(_comments.length),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                IconButton(
                  icon: Icon(Icons.close, color: theme.colorScheme.onSurface),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          Divider(color: isDark ? Colors.grey.shade800 : Colors.grey.shade200, height: 1),

          // Comments list
          Expanded(
            child: _isLoading && _comments.isEmpty
                ? Center(child: CircularProgressIndicator(color: theme.colorScheme.primary))
                : _comments.isEmpty
                    ? _buildEmptyState(theme, isDark)
                    : RefreshIndicator(
                        onRefresh: () => _loadComments(refresh: true),
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _comments.length + (_hasMore ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == _comments.length) {
                              return _buildLoadMoreButton();
                            }
                            return _buildCommentItem(_comments[index], theme, isDark);
                          },
                        ),
                      ),
          ),

          // Reply indicator
          if (_replyingToUsername != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: isDark ? const Color(0xFF1A1A1A) : Colors.blue.shade50,
              child: Row(
                children: [
                  Icon(
                    Icons.reply,
                    size: 16,
                    color: isDark ? Colors.blue.shade300 : Colors.blue.shade600,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Replying to @$_replyingToUsername',
                      style: TextStyle(
                        color: isDark ? Colors.blue.shade300 : Colors.blue.shade600,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.close,
                      size: 16,
                      color: isDark ? Colors.grey.shade500 : Colors.grey.shade600,
                    ),
                    onPressed: _cancelReply,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
            ),

          // Comment input
          _buildCommentInput(theme, isDark),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.chat_bubble_outline,
            size: 48,
            color: isDark ? Colors.grey.shade700 : Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            'No comments yet',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.grey.shade500 : Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Be the first to comment!',
            style: TextStyle(
              color: isDark ? Colors.grey.shade600 : Colors.grey.shade500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadMoreButton() {
    if (_isLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return Center(
      child: TextButton.icon(
        onPressed: _loadComments,
        icon: const Icon(Icons.expand_more, size: 18),
        label: const Text('Load more comments'),
      ),
    );
  }

  // In widgets/post_card.dart - Update the comment input section

Widget _buildCommentInput(ThemeData theme, bool isDark) {
  return Container(
    padding: EdgeInsets.only(
      left: 16,
      right: 16,
      top: 8,
      bottom: MediaQuery.of(context).viewInsets.bottom + 8,
    ),
    decoration: BoxDecoration(
      color: isDark ? const Color(0xFF000000) : Colors.white,
      border: Border(
        top: BorderSide(
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
        ),
      ),
    ),
    child: SafeArea(
      child: Column(
        children: [
          // Voice Recorder UI - FIXED: Show when recording OR when we have a recording to send
          if (_showVoiceRecorder || _isSendingVoiceNote) 
            _buildVoiceRecorder(theme, isDark),
          
          Row(
            children: [
              // Voice Note Button - FIXED: Proper state management
              Container(
                decoration: BoxDecoration(
                  color: _isRecording 
                      ? Colors.red.shade100 
                      : (isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade100),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: _isSendingVoiceNote
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.grey.shade600,
                          ),
                        )
                      : Icon(
                          _isRecording ? Icons.stop : Icons.mic,
                          color: _isRecording ? Colors.red : Colors.grey.shade600,
                          size: 20,
                        ),
                  onPressed: _isSendingVoiceNote 
                      ? null 
                      : (_isRecording ? _stopRecordingAndSend : _startRecording),
                ),
              ),
              const SizedBox(width: 8),

              // Text Input - FIXED: Disable during recording/sending
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                    ),
                  ),
                  child: TextField(
                    controller: _commentController,
                    focusNode: _focusNode,
                    style: TextStyle(color: theme.colorScheme.onSurface),
                    decoration: InputDecoration(
                      hintText: _replyingToUsername != null 
                          ? 'Reply to @${_replyingToUsername}...' 
                          : 'Add a comment...',
                      hintStyle: TextStyle(
                        color: isDark ? Colors.grey.shade600 : Colors.grey.shade500,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Colors.transparent,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                    ),
                    maxLines: null,
                    enabled: !_isSubmitting && !_isRecording && !_isSendingVoiceNote,
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Send Button - FIXED: Handle both text and voice sending
              Container(
                decoration: BoxDecoration(
                  color: (_commentController.text.trim().isNotEmpty || _isRecording || _isSendingVoiceNote)
                      ? theme.colorScheme.primary
                      : (isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade200),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: _isSubmitting || _isSendingVoiceNote
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Icon(
                          Icons.send_rounded,
                          color: (_commentController.text.trim().isNotEmpty || _isRecording || _isSendingVoiceNote)
                              ? Colors.white
                              : (isDark ? Colors.grey.shade700 : Colors.grey.shade500),
                          size: 20,
                        ),
                  onPressed: (_commentController.text.trim().isNotEmpty || _isRecording || _isSendingVoiceNote) 
                      ? _addComment 
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

  // In widgets/post_card.dart - Update the voice recorder UI

Widget _buildVoiceRecorder(ThemeData theme, bool isDark) {
  return Container(
    padding: const EdgeInsets.all(16),
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color: isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade50,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: _isSendingVoiceNote ? Colors.blue.shade300 : Colors.red.shade300,
        width: 2,
      ),
    ),
    child: Row(
      children: [
        // Recording/Sending Animation
        if (_isSendingVoiceNote) ...[
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.blue.shade600,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Sending...',
            style: TextStyle(
              color: Colors.blue.shade700,
              fontWeight: FontWeight.bold,
            ),
          ),
        ] else ...[
          Icon(
            Icons.circle,
            color: Colors.red,
            size: 16,
          ),
          const SizedBox(width: 8),
          Text(
            'Recording...',
            style: TextStyle(
              color: Colors.red.shade700,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
        
        const SizedBox(width: 8),
        Text(
          _voiceService.formatDuration(_voiceService.recordingDuration),
          style: TextStyle(
            color: _isSendingVoiceNote ? Colors.blue.shade600 : Colors.red.shade600,
            fontWeight: FontWeight.w600,
          ),
        ),
        const Spacer(),
        
        // Action Buttons
        if (_isSendingVoiceNote) 
          Text(
            'Uploading...',
            style: TextStyle(
              color: Colors.blue.shade600,
              fontSize: 12,
            ),
          )
        else 
          TextButton(
            onPressed: _cancelRecording,
            child: Text(
              'Cancel',
              style: TextStyle(
                color: Colors.red.shade700,
              ),
            ),
          ),
      ],
    ),
  );
}

  Widget _buildCurrentUserImage() {
    final imageUrl = widget.currentUser?['profile_image_url'];
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return Image.network(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => _buildFallbackAvatar(),
      );
    }
    return _buildFallbackAvatar();
  }

  Widget _buildFallbackAvatar() {
    return Container(
      color: Colors.transparent,
      child: Center(
        child: Icon(Icons.person, size: 16, color: Colors.grey.shade400),
      ),
    );
  }

  // FIXED: Comment item with voice note support
  // Replace _buildCommentItem method in post_card.dart CommentsBottomSheet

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
          backgroundImage: NetworkImage(
            comment['user']?['profile_image'] ?? '',
          ),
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
                            comment['user']?['name']?.toString() ?? 'Unknown',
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
                    // Voice Note Player
                    if (hasVoiceNote) ...[
                      VoiceNotePlayer(
                        voiceNoteUrl: comment['voice_note_url'].toString(),
                        duration: _ensureInt(comment['voice_note_duration']),
                      ),
                      if (comment['content']?.toString().isNotEmpty ?? false) 
                        const SizedBox(height: 8),
                    ],
                    // Text Content
                    if (comment['content']?.toString().isNotEmpty ?? false)
                      Text(
                        comment['content']?.toString() ?? '',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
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
                          color: isLiked
                              ? Colors.red.shade400
                              : (isDark ? Colors.grey.shade600 : Colors.grey.shade600),
                        ),
                        if (likesCount > 0) ...[
                          const SizedBox(width: 4),
                          Text(
                            likesCount.toString(),
                            style: TextStyle(
                              color: isDark ? Colors.grey.shade600 : Colors.grey.shade600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  GestureDetector(
                    onTap: () => _startReply(
                      comment['id'].toString(),
                      comment['user']?['name']?.toString() ?? 'Unknown',
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.reply_rounded,
                          size: 14,
                          color: isDark ? Colors.grey.shade600 : Colors.grey.shade600,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Reply',
                          style: TextStyle(
                            color: isDark ? Colors.grey.shade600 : Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                        if (repliesCount > 0) ...[
                          const SizedBox(width: 4),
                          Text(
                            '($repliesCount)',
                            style: TextStyle(
                              color: isDark ? Colors.grey.shade700 : Colors.grey.shade500,
                              fontSize: 11,
                            ),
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
                    children: replies.map<Widget>((reply) {
                      return _buildReplyItem(reply as Map<String, dynamic>, theme, isDark);
                    }).toList(),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

// Add delete dialog method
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

// Add delete comment method
Future<void> _deleteComment(String commentId) async {
  try {
    final commentsService = Provider.of<CommentsService>(context, listen: false);
    final result = await commentsService.deleteComment(commentId);

    if (result['success']) {
      // Refresh comments
      await _loadComments(refresh: true);
      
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

  // Replace _buildReplyItem method in post_card.dart CommentsBottomSheet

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
          backgroundImage: NetworkImage(reply['user']?['profile_image'] ?? ''),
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
                            reply['user']?['name']?.toString() ?? 'Unknown',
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
                    // Voice Note in Reply
                    if (hasVoiceNote) ...[
                      VoiceNotePlayer(
                        voiceNoteUrl: reply['voice_note_url'].toString(),
                        duration: _ensureInt(reply['voice_note_duration']),
                        showDuration: false,
                      ),
                      if (reply['content']?.toString().isNotEmpty ?? false) 
                        const SizedBox(height: 4),
                    ],
                    // Text Content
                    if (reply['content']?.toString().isNotEmpty ?? false)
                      Text(
                        reply['content']?.toString() ?? '',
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
                          color: isLiked
                              ? Colors.red.shade400
                              : (isDark ? Colors.grey.shade700 : Colors.grey.shade600),
                        ),
                        if (likesCount > 0) ...[
                          const SizedBox(width: 4),
                          Text(
                            likesCount.toString(),
                            style: TextStyle(
                              color: isDark ? Colors.grey.shade700 : Colors.grey.shade600,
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

  String _formatCount(int count) {
    if (count < 1000) return count.toString();
    if (count < 1000000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '${(count / 1000000).toStringAsFixed(1)}M';
  }

  

}

class PersistentVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final String postId;
  final bool autoPlay;

  const PersistentVideoPlayer({
    Key? key,
    required this.videoUrl,
    required this.postId,
    this.autoPlay = false,
  }) : super(key: key);

  @override
  State<PersistentVideoPlayer> createState() => _PersistentVideoPlayerState();
}

class _PersistentVideoPlayerState extends State<PersistentVideoPlayer> 
    with AutomaticKeepAliveClientMixin {
  
  final GlobalKey _videoKey = GlobalKey();
  final VideoVisibilityService _visibilityService = VideoVisibilityService();
  bool _isUpdatingPosition = false;
  
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startPositionTracking());
  }

  @override
  void dispose() {
    _isUpdatingPosition = false;
    _visibilityService.unregisterVideo(widget.postId);
    super.dispose();
  }

  void _startPositionTracking() {
    _isUpdatingPosition = true;
    _updatePosition();
  }

  void _updatePosition() {
    if (!mounted || !_isUpdatingPosition) return;
    
    final renderBox = _videoKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox != null && renderBox.hasSize) {
      final position = renderBox.localToGlobal(Offset.zero);
      final centerY = position.dy + (renderBox.size.height / 2);
      _visibilityService.updateVideoPosition(widget.postId, centerY);
    }
    
    // Schedule next update
    if (mounted && _isUpdatingPosition) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _updatePosition());
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    
    return Container(
      key: _videoKey,
      child: ListenableBuilder(
        listenable: _visibilityService,
        builder: (context, child) {
          final shouldPlay = _visibilityService.shouldPlay(widget.postId);
          
          return ChewieVideoPlayer(
            key: ValueKey('video_${widget.postId}_$shouldPlay'),
            videoUrl: widget.videoUrl,
            autoPlay: shouldPlay,
          );
        },
      ),
    );
  }
}

    

  class PostReactionBar extends StatefulWidget {
  final String postId;
  final bool initialIsLiked;
  final int initialLikesCount;
  final String? initialUserReaction;
  final Map<String, int>? initialReactionCounts;
  final int commentsCount;
  final int viewsCount;
  final int sharesCount;
  final VoidCallback onCommentsTap;
  final VoidCallback onShareTap;

  const PostReactionBar({
    Key? key,
    required this.postId,
    required this.initialIsLiked,
    required this.initialLikesCount,
    this.initialUserReaction,
    this.initialReactionCounts,
    required this.commentsCount,
    required this.viewsCount,
    required this.sharesCount,
    required this.onCommentsTap,
    required this.onShareTap,
  }) : super(key: key);

  @override
  State<PostReactionBar> createState() => _PostReactionBarState();
}

class _PostReactionBarState extends State<PostReactionBar> {
  late bool isLiked;
  late int likesCount;
  late String? userReaction;
  late Map<String, int>? reactionCounts;
  bool _isLikeLoading = false;

  @override
  void initState() {
    super.initState();
    isLiked = widget.initialIsLiked;
    likesCount = widget.initialLikesCount;
    userReaction = widget.initialUserReaction;
    reactionCounts = widget.initialReactionCounts;
  }

  Future<void> _toggleReaction(ReactionType reactionType) async {
  if (_isLikeLoading) return;

  setState(() {
    _isLikeLoading = true;
  });

  try {
    final likesService = Provider.of<LikesService>(context, listen: false);
    final result = await likesService.toggleReaction(
      widget.postId,
      reactionType.name,
    );

    if (result['success'] == true && mounted) {
      setState(() {
        isLiked = result['isLiked'] ?? false;
        likesCount = result['likesCount'] ?? 0;
        userReaction = result['userReaction'];
        
        // Ensure reactionCounts is always a Map<String, int>
        final rawReactionCounts = result['reactionCounts'];
        if (rawReactionCounts is Map<String, int>) {
          reactionCounts = rawReactionCounts;
        } else if (rawReactionCounts is Map) {
          // Convert any Map to Map<String, int>
          reactionCounts = _convertToIntMap(rawReactionCounts);
        } else {
          reactionCounts = {};
        }
      });
    }
  } catch (e) {
    print('Toggle reaction error: $e');
  } finally {
    if (mounted) {
      setState(() {
        _isLikeLoading = false;
      });
    }
  }
}

// Helper method to convert any map to Map<String, int>
Map<String, int> _convertToIntMap(dynamic map) {
  final Map<String, int> result = {};
  
  if (map is Map) {
    map.forEach((key, value) {
      final String stringKey = key.toString();
      if (value is int) {
        result[stringKey] = value;
      } else if (value is String) {
        result[stringKey] = int.tryParse(value) ?? 0;
      } else if (value is double) {
        result[stringKey] = value.toInt();
      } else {
        result[stringKey] = 0;
      }
    });
  }
  
  return result;
}

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          ReactionButton(
            isReacted: isLiked,
            currentReaction: userReaction,
            reactionCount: likesCount,
            reactionCounts: reactionCounts,
            onReactionSelected: _toggleReaction,
          ),
          _buildActionButton(
            icon: Icon(
              Icons.mode_comment_outlined,
              color: Colors.grey.shade600,
              size: 22,
            ),
            count: widget.commentsCount,
            onTap: widget.onCommentsTap,
          ),
          _buildViewsCounter(widget.viewsCount),
          _buildActionButton(
            icon: Icon(
              Icons.ios_share_outlined,
              color: Colors.grey.shade600,
              size: 22,
            ),
            count: widget.sharesCount,
            onTap: widget.onShareTap,
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required Widget icon,
    required int? count,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              if (count != null && count > 0) ...[
                const SizedBox(width: 6),
                Text(
                  _formatCount(count),
                  style: TextStyle(
                    color: Colors.grey.shade600,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildViewsCounter(int viewsCount) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.remove_red_eye_outlined,
            color: Colors.grey.shade600,
            size: 20,
          ),
          if (viewsCount > 0) ...[
            const SizedBox(width: 6),
            Text(
              _formatCount(viewsCount),
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatCount(int count) {
    if (count < 1000) return count.toString();
    if (count < 1000000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '${(count / 1000000).toStringAsFixed(1)}M';
  }
}


  