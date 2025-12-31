import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../models/post_model.dart';
import '../widgets/post_card.dart';

class HashtagPostsScreen extends StatefulWidget {
  final String hashtag;

  const HashtagPostsScreen({
    Key? key,
    required this.hashtag,
  }) : super(key: key);

  @override
  State<HashtagPostsScreen> createState() => _HashtagPostsScreenState();
}

class _HashtagPostsScreenState extends State<HashtagPostsScreen> {
  final ScrollController _scrollController = ScrollController();
  List<PostModel> _posts = [];
  bool _isLoading = false;
  bool _hasMore = true;
  int _currentPage = 1;
  String? _error;
  int _postCount = 0;
  bool _isFollowing = false;
  bool _isFollowLoading = false;
  String? _hashtagId;

  @override
  void initState() {
    super.initState();
    print('#️⃣ HashtagPostsScreen initialized for: ${widget.hashtag}');
    _loadPosts();
    _checkFollowStatus();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= 
        _scrollController.position.maxScrollExtent * 0.8) {
      if (_hasMore && !_isLoading) {
        _loadPosts();
      }
    }
  }

  Future<void> _checkFollowStatus() async {
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final response = await apiService.checkHashtagFollowStatus(
        hashtagName: widget.hashtag,
      );
      
      if (response['status'] == 'success') {
        setState(() {
          _isFollowing = response['data']['is_following'] ?? false;
        });
      }
    } catch (e) {
      print('❌ Error checking follow status: $e');
    }
  }

  Future<void> _loadPosts({bool refresh = false}) async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      _error = null;
      if (refresh) {
        _currentPage = 1;
        _hasMore = true;
        _posts.clear();
      }
    });

    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      
      print('📥 Loading posts for hashtag: ${widget.hashtag}, page: $_currentPage');
      
      final response = await apiService.getHashtagPosts(
        widget.hashtag,
        page: _currentPage,
        perPage: 20,
      );

      print('📦 Response received: ${response['status']}');

      if (response['status'] == 'success') {
        final data = response['data'];
        
        // Handle both array and object responses
        List<dynamic> postsJson;
        if (data is List) {
          postsJson = data;
        } else if (data is Map) {
          postsJson = data['data'] ?? data['posts'] ?? [];
          _postCount = data['total'] ?? postsJson.length;
        } else {
          postsJson = [];
        }

        print('✅ Parsed ${postsJson.length} posts');

        final newPosts = postsJson
            .map((json) => PostModel.fromJson(json))
            .toList();

        setState(() {
          if (refresh) {
            _posts = newPosts;
          } else {
            _posts.addAll(newPosts);
          }
          _hasMore = newPosts.length >= 20;
          if (!refresh) _currentPage++;
          _isLoading = false;
        });

        print('📊 Total posts loaded: ${_posts.length}');
      } else {
        throw Exception(response['message'] ?? 'Failed to load posts');
      }
    } catch (e) {
      print('❌ Error loading hashtag posts: $e');
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
      
      if (mounted && !refresh) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load posts: ${e.toString()}'),
            backgroundColor: Colors.red[700],
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey[50],
      appBar: AppBar(
        backgroundColor: isDark ? Colors.grey[900] : Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: isDark ? Colors.white : Colors.black87,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.blue[400]!, Colors.blue[600]!],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.tag, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '#${widget.hashtag}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  if (_postCount > 0)
                    Text(
                      '$_postCount ${_postCount == 1 ? 'post' : 'posts'}',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          _isFollowLoading
              ? Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        isDark ? Colors.blue[400]! : Colors.blue,
                      ),
                    ),
                  ),
                )
              : IconButton(
                  icon: Icon(
                    _isFollowing ? Icons.bookmark : Icons.bookmark_outline,
                    color: _isFollowing 
                        ? Colors.blue 
                        : (isDark ? Colors.white : Colors.black87),
                  ),
                  onPressed: _toggleFollowHashtag,
                  tooltip: _isFollowing ? 'Unfollow hashtag' : 'Follow hashtag',
                ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadPosts(refresh: true),
        color: Colors.blue,
        child: _buildBody(isDark),
      ),
    );
  }

  Widget _buildBody(bool isDark) {
    if (_error != null && _posts.isEmpty) {
      return _buildErrorState(isDark);
    }

    if (_posts.isEmpty && _isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              color: isDark ? Colors.blue[400] : Colors.blue,
            ),
            const SizedBox(height: 16),
            Text(
              'Loading posts...',
              style: TextStyle(
                color: isDark ? Colors.grey[400] : Colors.grey[600],
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    if (_posts.isEmpty) {
      return _buildEmptyState(isDark);
    }

    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: _posts.length + (_hasMore && _isLoading ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _posts.length) {
          return Container(
            padding: const EdgeInsets.all(16),
            alignment: Alignment.center,
            child: CircularProgressIndicator(
              color: isDark ? Colors.blue[400] : Colors.blue,
            ),
          );
        }

        return PostCard(
          key: ValueKey(_posts[index].id),
          post: _posts[index],
        );
      },
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[850] : Colors.grey[100],
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.tag,
                  size: 64,
                  color: isDark ? Colors.grey[600] : Colors.grey[400],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'No posts yet',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'No posts found with #${widget.hashtag}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Be the first to post with this hashtag!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.grey[600] : Colors.grey[500],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState(bool isDark) {
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.error_outline,
                size: 80,
                color: isDark ? Colors.orange[400] : Colors.orange,
              ),
              const SizedBox(height: 20),
              Text(
                'Failed to load posts',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _error ?? 'Unknown error occurred',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () => _loadPosts(refresh: true),
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleFollowHashtag() async {
    if (_isFollowLoading) return;

    setState(() {
      _isFollowLoading = true;
    });

    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      
      // First, get the hashtag ID if we don't have it
      if (_hashtagId == null) {
        // We need to get the hashtag ID from the posts or search
        // For now, we'll use the hashtag name and let backend handle it
        final response = await apiService.toggleHashtagFollow(widget.hashtag);
        
        if (response['status'] == 'success') {
          setState(() {
            _isFollowing = response['is_following'];
            _isFollowLoading = false;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(response['message'] ?? 
                  (_isFollowing ? 'Following #${widget.hashtag}' : 'Unfollowed #${widget.hashtag}')),
              backgroundColor: _isFollowing ? Colors.green[700] : Colors.grey[700],
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      print('❌ Error toggling hashtag follow: $e');
      setState(() {
        _isFollowLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to ${_isFollowing ? 'unfollow' : 'follow'} hashtag: ${e.toString()}'),
          backgroundColor: Colors.red[700],
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  bool get isDark => Theme.of(context).brightness == Brightness.dark;
}