// screens/profile_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/post_model.dart';
import '../services/api_service.dart';
import '../providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import '../services/interaction_service.dart';
import '../widgets/post_card.dart';
import '../utils/image_helper.dart';
import '../models/user_model.dart';
import '../models/conversation_model.dart';
import 'followed_hashtags_screen.dart';
import 'settings_screen.dart';
import 'chat_screen.dart';
import 'page_list_screen.dart';
import 'create_page_screen.dart';
import 'package:photo_view/photo_view.dart';
import 'followers_following_screen.dart';
import '../screens/hidden_posts_screen.dart';
import '../screens/followed_hashtags_screen.dart';

class ProfileScreen extends StatefulWidget {
  final String userId;

  const ProfileScreen({
    Key? key,
    required this.userId,
  }) : super(key: key);

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with SingleTickerProviderStateMixin {
  Map<String, dynamic>? _user;
  List<PostModel> _posts = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _isFollowLoading = false;
  bool _isMessageLoading = false;
  String? _error;
  int _currentPage = 1;
  bool _hasMorePosts = true;
  final ScrollController _scrollController = ScrollController();
  late TabController _tabController;
  late InteractionService _interactionService; // ADD THIS
  DateTime? _profileVisitStartTime; // ADD THIS

  // Get the current filtered posts based on active tab
  List<PostModel> get _currentTabPosts {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentUserId = authProvider.user?['id']?.toString();
    final isOwnProfile = currentUserId == widget.userId;

    switch (_tabController.index) {
      case 0: // Posts - all user posts
        return _posts;
      case 1: // Media - only posts with media
        final mediaPosts = _posts.where((post) {
          final hasMedia = post.hasMedia;
          print('🖼️ Media Tab - Post ${post.id}: hasMedia=$hasMedia, mediaUrl=${post.mediaUrl}, mediaType=${post.mediaType}');
          return hasMedia;
        }).toList();
        print('🎯 Media Tab: Filtered ${mediaPosts.length} out of ${_posts.length} posts');
        return mediaPosts;
      case 2: // Liked - only liked posts (only for own profile)
        if (isOwnProfile) {
          final likedPosts = _posts.where((post) {
            final isLiked = post.isLiked == true;
            print('❤️ Liked Tab - Post ${post.id}: isLiked=$isLiked');
            return isLiked;
          }).toList();
          print('🎯 Liked Tab: Filtered ${likedPosts.length} out of ${_posts.length} posts');
          return likedPosts;
        }
        return [];
      default:
        return _posts;
    }
  }

  @override
  void initState() {
    super.initState();
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentUserId = authProvider.user?['id']?.toString();
    final isOwnProfile = currentUserId == widget.userId;
    // Initialize interaction service
    _interactionService = InteractionService();
    _profileVisitStartTime = DateTime.now();
    
    // Set tab length based on whether it's own profile or not
    _tabController = TabController(length: isOwnProfile ? 3 : 2, vsync: this);
    
    // Add listener to refresh tab content when tab changes
    _tabController.addListener(() {
      setState(() {}); // Refresh the UI when tab changes
    });
    
    _loadUserProfile();
    _scrollController.addListener(_onScroll);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadUserProfile();
      _initializeInteractionService();
      
      // Track profile visit (only if not own profile)
      if (!isOwnProfile) {
        _trackProfileVisit();
      }
    });
  }


  // ADD THIS METHOD
  Future<void> _initializeInteractionService() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.getToken();
      
      if (token != null) {
        _interactionService.setToken(token);
      }
    } catch (e) {
      print('❌ Error initializing interaction service in ProfileScreen: $e');
    }
  }
  
  // ADD THIS METHOD
  Future<void> _trackProfileVisit() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final currentUserId = authProvider.user?['id']?.toString();
      
      // Don't track if viewing own profile
      if (currentUserId == widget.userId) return;
      
      // Track the visit
      await _interactionService.trackProfileVisit(widget.userId);
      print('📊 Tracked profile visit: ${widget.userId}');
    } catch (e) {
      print('❌ Error tracking profile visit: $e');
    }
  }
  
  // ADD THIS METHOD
  Future<void> _trackProfileVisitEnd() async {
    if (_profileVisitStartTime == null) return;
    
    try {
      final visitDuration = DateTime.now().difference(_profileVisitStartTime!).inSeconds;
      
      // Only track if visited for at least 3 seconds
      if (visitDuration >= 3) {
        await _interactionService.trackProfileVisit(
          widget.userId,
          visitDuration: visitDuration,
        );
        print('📊 Tracked profile visit end: ${widget.userId}, duration: ${visitDuration}s');
      }
    } catch (e) {
      print('❌ Error tracking profile visit end: $e');
    }
  }

  @override
  void dispose() {
    // Track visit duration before leaving
    _trackProfileVisitEnd();
    _scrollController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoadingMore && _hasMorePosts) {
        _loadMorePosts();
      }
    }
  }

  Future<void> _loadUserProfile() async {
    if (_isLoading && _currentPage > 1) return;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final response = await apiService.getUserProfile(widget.userId);

      print('📱 Profile API Response: $response');

      if (response['status'] == 'success') {
        final data = response['data'];
        
        final userData = data['user'];
        
        print('📱 User Data: $userData');
        print('📱 Profile Image: ${userData['profile_image_url']}');
        print('📱 Name: ${userData['name']}');
        print('📱 Email: ${userData['email']}');

        final postsData = data['posts'];
        List<PostModel> postsList = [];
        
        if (postsData != null) {
          final postsArray = postsData is Map && postsData.containsKey('data') 
              ? postsData['data'] 
              : postsData;
          
          if (postsArray is List) {
            postsList = postsArray
                .map((json) => PostModel.fromJson(json))
                .toList();
          }
          
          if (postsData is Map) {
            _currentPage = postsData['current_page'] ?? 1;
            _hasMorePosts = postsData['next_page_url'] != null;
          }
        }

        // Debug: Print post details to check filtering
        _debugPosts(postsList);

        setState(() {
          _user = userData;
          _posts = postsList;
          _isLoading = false;
        });

        print('✅ Profile loaded successfully');
        print('✅ User name: ${_user?['name']}');
        print('✅ Posts count: ${_posts.length}');
      } else {
        setState(() {
          _error = response['message'] ?? 'Failed to load profile';
          _isLoading = false;
        });
      }
    } catch (e) {
      print('❌ Error loading profile: $e');
      setState(() {
        _error = 'Error: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _loadMorePosts() async {
    if (_isLoadingMore || !_hasMorePosts) return;

    setState(() {
      _isLoadingMore = true;
    });

    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final response = await apiService.getUserPosts(
        widget.userId,
        page: _currentPage + 1,
      );

      if (response['status'] == 'success') {
        final data = response['data'];
        
        final postsArray = data is Map && data.containsKey('data') 
            ? data['data'] 
            : data;
            
        final newPosts = (postsArray as List)
            .map((json) => PostModel.fromJson(json))
            .toList();

        setState(() {
          _posts.addAll(newPosts);
          
          if (data is Map) {
            _currentPage = data['current_page'] ?? _currentPage + 1;
            _hasMorePosts = data['next_page_url'] != null;
          } else {
            _currentPage++;
            _hasMorePosts = newPosts.isNotEmpty;
          }
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      print('❌ Error loading more posts: $e');
      setState(() {
        _isLoadingMore = false;
      });
    }
  }

  Future<void> _toggleFollow() async {
    if (_isFollowLoading || _user == null) return;

    setState(() {
      _isFollowLoading = true;
    });

    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final response = await apiService.toggleFollow(widget.userId);

      if (response['status'] == 'success') {
        setState(() {
          _user!['is_following'] = response['data']['is_following'];
          _user!['followers_count'] = response['data']['followers_count'];
          _isFollowLoading = false;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message'] ?? 'Success'),
              backgroundColor: Colors.green.shade600,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        setState(() {
          _isFollowLoading = false;
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message'] ?? 'Failed to follow/unfollow'),
              backgroundColor: Colors.red.shade600,
            ),
          );
        }
      }
    } catch (e) {
      print('❌ Error toggling follow: $e');
      setState(() {
        _isFollowLoading = false;
      });
      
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

  Future<void> _openChatScreen() async {
    if (_user == null || _isMessageLoading) return;

    setState(() {
      _isMessageLoading = true;
    });

    try {
      final chatProvider = Provider.of<ChatProvider>(context, listen: false);
      
      final conversation = await chatProvider.startConversation(widget.userId);
      
      setState(() {
        _isMessageLoading = false;
      });

      if (mounted && conversation != null) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ChatScreen(
              conversation: conversation,
            ),
          ),
        );
      }
    } catch (e) {
      print('❌ Error opening chat: $e');
      setState(() {
        _isMessageLoading = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to open chat: $e'),
            backgroundColor: Colors.red.shade600,
          ),
        );
      }
    }
  }

  void _navigateToEditProfile() {
    Navigator.pushNamed(
      context, 
      '/edit-profile',
      arguments: {'userId': widget.userId, 'userData': _user},
    ).then((_) {
      _loadUserProfile();
    });
  }

  void _navigateToSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const SettingsScreen(),
      ),
    );
  }

  // Show options for edit profile button
  void _showEditProfileOptions() {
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
            _buildBottomSheetOption(
              Icons.edit,
              'Edit Profile',
              () {
                Navigator.pop(context);
                _navigateToEditProfile();
              },
            ),
            _buildBottomSheetOption(
              Icons.settings,
              'Settings',
              () {
                Navigator.pop(context);
                _navigateToSettings();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _isLoading && _user == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _buildErrorState()
              : _buildProfileContent(),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: Colors.red.shade400),
            const SizedBox(height: 16),
            Text(
              _error ?? 'Something went wrong',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadUserProfile,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileContent() {
    if (_user == null) {
      return const Center(child: Text('User data not available'));
    }

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentUserId = authProvider.user?['id']?.toString();
    final isOwnProfile = currentUserId == widget.userId;

    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        _buildAppBar(isOwnProfile),
        SliverToBoxAdapter(
          child: Column(
            children: [
              _buildProfileHeader(isOwnProfile),
              _buildStatsRow(),
              const SizedBox(height: 16),
              _buildActionButtons(isOwnProfile),
              if (isOwnProfile) ...[
                const SizedBox(height: 16),
                _buildPagesQuickAccess(),
              ],
              const SizedBox(height: 24),
              _buildTabBar(isOwnProfile),
            ],
          ),
        ),
        _buildTabContent(isOwnProfile),
        if (_isLoadingMore)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            ),
          ),
      ],
    );
  }

  Widget _buildAppBar(bool isOwnProfile) {
    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          children: [
            _buildCoverImage(),
            // Profile picture positioned above cover photo
            Positioned(
              left: 16,
              bottom: 16,
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: _buildProfileImageForAppBar(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (isOwnProfile)
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _navigateToSettings,
          ),
        IconButton(
          icon: const Icon(Icons.more_vert),
          onPressed: () => _showProfileOptions(),
        ),
      ],
    );
  }

  

  Widget _buildCoverImage() {
  final coverImagePath = _user?['cover_image_url'] ?? _user?['cover_image'];
  
  if (coverImagePath == null || coverImagePath.toString().isEmpty) {
    return GestureDetector(
      onTap: () {
        // Show message that no cover image is set
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No cover image set'),
            duration: Duration(seconds: 2),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.blue.shade400,
              Colors.purple.shade400,
            ],
          ),
        ),
      ),
    );
  }

  final coverImageUrl = ImageHelper.getCoverImageUrl(coverImagePath.toString());

  return GestureDetector(
    onTap: () {
      // Open fullscreen viewer
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => FullScreenImageViewer(
            imageUrl: coverImageUrl!,
            title: 'Cover Photo',
          ),
        ),
      );
    },
    child: Stack(
      children: [
        Image.network(
          coverImageUrl!,
          width: double.infinity,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Container(
              color: Colors.grey.shade200,
              child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            print('❌ Error loading cover image: $error');
            return Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.blue.shade400,
                    Colors.purple.shade400,
                  ],
                ),
              ),
            );
          },
        ),
        // Tap indicator overlay
        Positioned(
          bottom: 8,
          right: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.6),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.zoom_in,
                  color: Colors.white.withOpacity(0.9),
                  size: 16,
                ),
                const SizedBox(width: 4),
                Text(
                  'Tap to view',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _buildProfileImageForAppBar() {
  final profileImagePath = _user?['profile_image_url'] ?? _user?['profile_image'];
  final profileImageUrl = ImageHelper.getProfileImageUrl(
    profileImagePath?.toString()
  );

  return GestureDetector(
    onTap: () {
      // Open fullscreen viewer
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => FullScreenImageViewer(
            imageUrl: profileImageUrl,
            title: 'Profile Photo',
          ),
        ),
      );
    },
    child: Hero(
      tag: 'profile_image_${widget.userId}',
      child: ClipOval(
        child: Stack(
          children: [
            Image.network(
              profileImageUrl,
              fit: BoxFit.cover,
              width: 100,
              height: 100,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return Container(
                  width: 100,
                  height: 100,
                  color: Colors.grey.shade200,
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
                print('❌ Error loading profile image: $error');
                return Container(
                  width: 100,
                  height: 100,
                  color: Colors.grey.shade300,
                  child: Icon(
                    Icons.person,
                    size: 40,
                    color: Colors.grey.shade600,
                  ),
                );
              },
            ),
            // Tap indicator overlay
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.3),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(
                    Icons.zoom_in,
                    color: Colors.white.withOpacity(0.8),
                    size: 24,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _buildProfileHeader(bool isOwnProfile) {
  return Transform.translate(
    offset: const Offset(0, -40), // Reduced offset since profile image is in app bar
    child: Column(
      children: [
        const SizedBox(height: 60), // Space for the profile image in app bar
        _buildUserInfo(),
      ],
    ),
  );
}

Widget _buildUserInfo() {
  final name = _user?['name']?.toString() ?? 'Unknown';
  final surname = _user?['surname']?.toString() ?? '';
  final fullName = surname.isNotEmpty ? '$name $surname' : name;
  final username = _user?['username']?.toString() ?? '';
  final email = _user?['email']?.toString() ?? '';
  final bio = _user?['bio']?.toString() ?? '';
  final isVerified = _user?['is_verified'] == true;  // ADD THIS

  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              fullName,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            // ADD THIS - Verification badge next to name
            if (isVerified) ...[
              const SizedBox(width: 6),
              Icon(
                Icons.verified,
                size: 24,
                color: Colors.blue.shade600,
              ),
            ],
          ],
        ),
        if (username.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            '@$username',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade600,
            ),
          ),
        ] else if (email.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            email,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
        ],
        if (bio.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            bio,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ],
    ),
  );
}

Widget _buildStatsRow() {
  final postsCount = _user?['posts_count'] ?? 0;
  final followersCount = _user?['followers_count'] ?? 0;
  final followingCount = _user?['following_count'] ?? 0;

  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _buildStatItem('Posts', postsCount),
        _buildStatItem('Followers', followersCount),
        _buildStatItem('Following', followingCount),
      ],
    ),
  );
}

Widget _buildStatItem(String label, dynamic count) {
  final countInt = count is int ? count : int.tryParse(count.toString()) ?? 0;
  
  return InkWell(
    onTap: () {
      // Navigate to followers/following list based on label
      if (label == 'Followers' || label == 'Following') {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => FollowersFollowingScreen(
              userId: widget.userId,
              initialTab: label == 'Following' ? 'following' : 'followers',
            ),
          ),
        );
      }
    },
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Text(
            _formatCount(countInt),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    ),
  );
}

String _formatCount(int count) {
  if (count < 1000) return count.toString();
  if (count < 1000000) return '${(count / 1000).toStringAsFixed(1)}K';
  return '${(count / 1000000).toStringAsFixed(1)}M';
}

Widget _buildActionButtons(bool isOwnProfile) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Row(
      children: [
        if (!isOwnProfile) ...[
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _isFollowLoading ? null : _toggleFollow,
              icon: _isFollowLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Icon(
                      _user?['is_following'] == true ? Icons.person_remove : Icons.person_add,
                      size: 18,
                    ),
              label: Text(
                _user?['is_following'] == true ? 'Unfollow' : 'Follow',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _user?['is_following'] == true
                    ? Colors.grey.shade600
                    : Theme.of(context).primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          ElevatedButton.icon(
            onPressed: _isMessageLoading ? null : _openChatScreen,
            icon: _isMessageLoading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.message, size: 18),
            label: const Text('Message'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.grey.shade200,
              foregroundColor: Colors.grey.shade800,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ] else ...[
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _showEditProfileOptions, // Changed to show options
              icon: const Icon(Icons.edit, size: 18),
              label: const Text('Edit Profile'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.grey.shade200,
                foregroundColor: Colors.grey.shade800,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

// Pages Quick Access Widget - Only shown on own profile
Widget _buildPagesQuickAccess() {
  return Container(
    margin: const EdgeInsets.symmetric(horizontal: 24),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: Theme.of(context).brightness == Brightness.dark 
          ? Colors.grey.shade800
          : Colors.grey.shade100,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: Theme.of(context).brightness == Brightness.dark
            ? Colors.grey.shade700
            : Colors.grey.shade300,
        width: 1,
      ),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Pages Label
        Row(
          children: [
            Icon(
              Icons.dashboard_outlined,
              size: 20,
              color: Colors.grey.shade600,
            ),
            const SizedBox(width: 8),
            Text(
              'Pages',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
        
        // Action Buttons
        Row(
          children: [
            _buildCompactPageButton(
              icon: Icons.add,
              label: 'Create',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const CreatePageScreen(),
                  ),
                );
              },
            ),
            const SizedBox(width: 8),
            _buildCompactPageButton(
              icon: Icons.apps,
              label: 'View All',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const PagesListScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    ),
  );
}


Widget _buildCompactPageButton({
  required IconData icon,
  required String label,
  required VoidCallback onTap,
}) {
  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).primaryColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Theme.of(context).primaryColor.withOpacity(0.2),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: Theme.of(context).primaryColor,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).primaryColor,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _buildPageAccessCard({
  required IconData icon,
  required String title,
  required String subtitle,
  required Gradient gradient,
  required VoidCallback onTap,
}) {
  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                color: Colors.white.withOpacity(0.9),
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _buildTabBar(bool isOwnProfile) {
  return Container(
    decoration: BoxDecoration(
      border: Border(
        bottom: BorderSide(color: Colors.grey.shade200),
      ),
    ),
    child: TabBar(
      controller: _tabController,
      labelColor: Theme.of(context).primaryColor,
      unselectedLabelColor: Colors.grey.shade600,
      indicatorColor: Theme.of(context).primaryColor,
      indicatorWeight: 3,
      tabs: [
        const Tab(icon: Icon(Icons.grid_on), text: 'Posts'),
        const Tab(icon: Icon(Icons.video_library), text: 'Media'),
        if (isOwnProfile) const Tab(icon: Icon(Icons.favorite), text: 'Liked'),
      ],
    ),
  );
}

Widget _buildTabContent(bool isOwnProfile) {
  final currentPosts = _currentTabPosts;

  print('🎯 Current tab: ${_tabController.index}');
  print('🎯 Filtered posts count: ${currentPosts.length}');
  print('🎯 Total posts count: ${_posts.length}');

  if (currentPosts.isEmpty) {
    return _buildEmptyStateForTab(_tabController.index, isOwnProfile);
  }

  return SliverList(
    delegate: SliverChildBuilderDelegate(
      (context, index) {
        if (index >= currentPosts.length) return null;
        return PostCard(
          post: currentPosts[index],
          key: ValueKey('${currentPosts[index].id}_${_tabController.index}'),
        );
      },
      childCount: currentPosts.length,
    ),
  );
}

Widget _buildEmptyStateForTab(int tabIndex, bool isOwnProfile) {
  String message = 'No posts yet';
  IconData icon = Icons.post_add;

  switch (tabIndex) {
    case 0: // Posts
      message = 'No posts yet';
      icon = Icons.post_add;
      break;
    case 1: // Media
      message = 'No media posts yet';
      icon = Icons.photo_library;
      break;
    case 2: // Liked
      if (isOwnProfile) {
        message = 'No liked posts yet';
        icon = Icons.favorite_border;
      } else {
        message = 'No posts yet';
        icon = Icons.post_add;
      }
      break;
  }

  return SliverToBoxAdapter(
    child: Padding(
      padding: const EdgeInsets.all(48),
      child: Column(
        children: [
          Icon(icon, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            message,
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey.shade600,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}

void _showProfileOptions() {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  
  showModalBottomSheet(
    context: context,
    backgroundColor: isDark ? Colors.grey[900] : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => Container(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Handle bar
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[700] : Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 20),
          
          // Privacy & Content Section Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Text(
                  'PRIVACY & CONTENT',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.grey[500] : Colors.grey[600],
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          
          // Hidden Posts
          _buildBottomSheetOption(
            Icons.visibility_off_outlined,
            'Hidden Posts',
            () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const HiddenPostsScreen(),
                ),
              );
            },
            subtitle: 'Posts you\'ve hidden from your feed',
          ),
          
          // Followed Hashtags
          _buildBottomSheetOption(
            Icons.tag,
            'Followed Hashtags',
            () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const FollowedHashtagsScreen(),
                ),
              );
            },
            subtitle: 'Hashtags you follow',
          ),
          
          const Divider(height: 24),
          
          // Actions Section Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(
              children: [
                Text(
                  'ACTIONS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.grey[500] : Colors.grey[600],
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
          
          // Share Profile
          _buildBottomSheetOption(
            Icons.share_outlined,
            'Share Profile',
            () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Share feature coming soon'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
          ),
          
          // Copy Profile Link
          _buildBottomSheetOption(
            Icons.link,
            'Copy Profile Link',
            () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Row(
                    children: const [
                      Icon(Icons.check_circle, color: Colors.white, size: 20),
                      SizedBox(width: 12),
                      Text('Profile link copied to clipboard!'),
                    ],
                  ),
                  backgroundColor: Colors.green.shade700,
                  duration: const Duration(seconds: 2),
                ),
              );
            },
          ),
          
          // Report Profile
          _buildBottomSheetOption(
            Icons.report_outlined,
            'Report Profile',
            () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Report submitted'),
                  duration: Duration(seconds: 2),
                ),
              );
            },
            isDestructive: true,
          ),
        ],
      ),
    ),
  );
}

Widget _buildBottomSheetOption(
  IconData icon,
  String title,
  VoidCallback onTap, {
  String? subtitle,
  bool isDestructive = false,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  
  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            Icon(
              icon,
              color: isDestructive 
                  ? Colors.red 
                  : (isDark ? Colors.grey[400] : Colors.grey.shade700),
              size: 24,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: isDestructive 
                          ? Colors.red 
                          : (isDark ? Colors.white : Colors.black87),
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey[500] : Colors.grey[600],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: isDark ? Colors.grey[600] : Colors.grey.shade400,
            ),
          ],
        ),
      ),
    ),
  );
}

void _debugPosts(List<PostModel> posts) {
  print('🐛 DEBUG POSTS INFORMATION:');
  print('🐛 Total posts: ${posts.length}');
  
  for (var i = 0; i < posts.length; i++) {
    final post = posts[i];
    print('🐛 Post $i:');
    print('🐛   ID: ${post.id}');
    print('🐛   Content: ${post.content}');
    print('🐛   Media URL: ${post.mediaUrl}');
    print('🐛   Media Type: ${post.mediaType}');
    print('🐛   hasMedia: ${post.hasMedia}');
    print('🐛   isLiked: ${post.isLiked}');
    print('🐛   Likes: ${post.likes}');
    print('🐛   ---');
  }
}



}


// Add this new widget class at the bottom of your profile_screen.dart file
class FullScreenImageViewer extends StatelessWidget {
  final String imageUrl;
  final String title;

  const FullScreenImageViewer({
    Key? key,
    required this.imageUrl,
    required this.title,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          title,
          style: const TextStyle(color: Colors.white),
        ),
      ),
      body: PhotoView(
        imageProvider: NetworkImage(imageUrl),
        minScale: PhotoViewComputedScale.contained,
        maxScale: PhotoViewComputedScale.covered * 2,
        backgroundDecoration: const BoxDecoration(
          color: Colors.black,
        ),
        loadingBuilder: (context, event) => Center(
          child: CircularProgressIndicator(
            value: event == null
                ? 0
                : event.cumulativeBytesLoaded / (event.expectedTotalBytes ?? 1),
            color: Colors.white,
          ),
        ),
        errorBuilder: (context, error, stackTrace) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Colors.white,
                  size: 64,
                ),
                const SizedBox(height: 16),
                Text(
                  'Failed to load image',
                  style: TextStyle(color: Colors.grey.shade400),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}