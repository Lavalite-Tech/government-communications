// screens/followers_following_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_model.dart';
import '../services/api_service.dart';
import '../providers/auth_provider.dart';
import 'profile_screen.dart';

class FollowersFollowingScreen extends StatefulWidget {
  final String userId;
  final String initialTab; // 'followers' or 'following'

  const FollowersFollowingScreen({
    Key? key,
    required this.userId,
    this.initialTab = 'followers',
  }) : super(key: key);

  @override
  State<FollowersFollowingScreen> createState() => _FollowersFollowingScreenState();
}

class _FollowersFollowingScreenState extends State<FollowersFollowingScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<UserModel> _followers = [];
  List<UserModel> _following = [];
  bool _isLoadingFollowers = true;
  bool _isLoadingFollowing = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab == 'following' ? 1 : 0,
    );
    _loadFollowers();
    _loadFollowing();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadFollowers() async {
    setState(() {
      _isLoadingFollowers = true;
      _error = null;
    });

    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final response = await apiService.getUserFollowers(widget.userId);

      print('📊 Followers response: $response');

      if (response['status'] == 'success') {
        // Handle both paginated and non-paginated responses
        final dynamic data = response['data'];
        List<dynamic> usersList;
        
        if (data is Map && data.containsKey('data')) {
          // Paginated response
          usersList = data['data'] as List<dynamic>;
        } else if (data is List) {
          // Direct list response
          usersList = data;
        } else {
          throw Exception('Unexpected data format');
        }

        setState(() {
          _followers = usersList.map((json) {
            print('📝 Parsing follower: $json');
            return UserModel.fromJson(json);
          }).toList();
          _isLoadingFollowers = false;
        });
      } else {
        setState(() {
          _error = response['message'] ?? 'Failed to load followers';
          _isLoadingFollowers = false;
        });
      }
    } catch (e, stackTrace) {
      print('❌ Error loading followers: $e');
      print('Stack trace: $stackTrace');
      setState(() {
        _error = 'Error: $e';
        _isLoadingFollowers = false;
      });
    }
  }

  Future<void> _loadFollowing() async {
    setState(() {
      _isLoadingFollowing = true;
      _error = null;
    });

    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final response = await apiService.getUserFollowing(widget.userId);

      print('📊 Following response: $response');

      if (response['status'] == 'success') {
        // Handle both paginated and non-paginated responses
        final dynamic data = response['data'];
        List<dynamic> usersList;
        
        if (data is Map && data.containsKey('data')) {
          // Paginated response
          usersList = data['data'] as List<dynamic>;
        } else if (data is List) {
          // Direct list response
          usersList = data;
        } else {
          throw Exception('Unexpected data format');
        }

        setState(() {
          _following = usersList.map((json) {
            print('📝 Parsing following user: $json');
            return UserModel.fromJson(json);
          }).toList();
          _isLoadingFollowing = false;
        });
      } else {
        setState(() {
          _error = response['message'] ?? 'Failed to load following';
          _isLoadingFollowing = false;
        });
      }
    } catch (e, stackTrace) {
      print('❌ Error loading following: $e');
      print('Stack trace: $stackTrace');
      setState(() {
        _error = 'Error: $e';
        _isLoadingFollowing = false;
      });
    }
  }

  Future<void> _toggleFollow(String userId, bool isFollowing) async {
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      await apiService.toggleFollow(userId);

      // Refresh both lists
      await _loadFollowers();
      await _loadFollowing();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isFollowing ? 'Unfollowed' : 'Followed'),
            backgroundColor: Colors.green.shade600,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('❌ Error toggling follow: $e');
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

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Connections'),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          labelColor: Theme.of(context).primaryColor,
          unselectedLabelColor: Colors.grey.shade600,
          indicatorColor: Theme.of(context).primaryColor,
          indicatorWeight: 3,
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Followers'),
                  if (_followers.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _followers.length.toString(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).primaryColor,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Following'),
                  if (_following.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        _following.length.toString(),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).primaryColor,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildFollowersList(),
          _buildFollowingList(),
        ],
      ),
    );
  }

  Widget _buildFollowersList() {
    if (_isLoadingFollowers) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return _buildErrorState();
    }

    if (_followers.isEmpty) {
      return _buildEmptyState(
        icon: Icons.people_outline,
        message: 'No followers yet',
        subtitle: 'When people follow this account, they\'ll appear here',
      );
    }

    return RefreshIndicator(
      onRefresh: _loadFollowers,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _followers.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final user = _followers[index];
          return _buildUserCard(user);
        },
      ),
    );
  }

  Widget _buildFollowingList() {
    if (_isLoadingFollowing) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return _buildErrorState();
    }

    if (_following.isEmpty) {
      return _buildEmptyState(
        icon: Icons.person_add_outlined,
        message: 'Not following anyone yet',
        subtitle: 'Find people to follow and they\'ll appear here',
      );
    }

    return RefreshIndicator(
      onRefresh: _loadFollowing,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _following.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final user = _following[index];
          return _buildUserCard(user);
        },
      ),
    );
  }

  Widget _buildUserCard(UserModel user) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentUserId = authProvider.user?['id']?.toString();
    final isOwnProfile = currentUserId == user.id;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.grey.shade800
              : Colors.grey.shade200,
        ),
      ),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ProfileScreen(userId: user.id),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // Profile Image
              Stack(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundImage: NetworkImage(user.profileImage),
                    onBackgroundImageError: (_, __) {},
                    backgroundColor: Colors.grey.shade300,
                  ),
                  if (user.isVerified == true)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.verified,
                          size: 16,
                          color: Colors.blue.shade600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 12),

              // User Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            user.surname != null && user.surname!.isNotEmpty
                                ? '${user.name} ${user.surname}'
                                : user.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.username != null && user.username!.isNotEmpty
                          ? '@${user.username}'
                          : user.email,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (user.bio != null && user.bio!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        user.bio!,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),

              // Follow Button (only if not own profile)
              if (!isOwnProfile) ...[
                const SizedBox(width: 8),
                _buildFollowButton(user.id),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFollowButton(String userId) {
    // Check if currently following this user
    final isFollowing = _following.any((user) => user.id == userId);

    return SizedBox(
      height: 32,
      child: OutlinedButton(
        onPressed: () => _toggleFollow(userId, isFollowing),
        style: OutlinedButton.styleFrom(
          backgroundColor: isFollowing ? Colors.grey.shade200 : Theme.of(context).primaryColor,
          foregroundColor: isFollowing ? Colors.grey.shade800 : Colors.white,
          side: BorderSide(
            color: isFollowing ? Colors.grey.shade300 : Theme.of(context).primaryColor,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: Text(
          isFollowing ? 'Following' : 'Follow',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String message,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 64,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 16),
            Text(
              message,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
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
              onPressed: () {
                _loadFollowers();
                _loadFollowing();
              },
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
}