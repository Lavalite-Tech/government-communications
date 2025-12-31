// Create a new file: lib/screens/hidden_posts_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../models/post_model.dart';
import '../widgets/post_card.dart';

class HiddenPostsScreen extends StatefulWidget {
  const HiddenPostsScreen({Key? key}) : super(key: key);

  @override
  State<HiddenPostsScreen> createState() => _HiddenPostsScreenState();
}

class _HiddenPostsScreenState extends State<HiddenPostsScreen> {
  final ScrollController _scrollController = ScrollController();
  List<Map<String, dynamic>> _hiddenPosts = [];
  bool _isLoading = false;
  bool _hasMore = true;
  int _currentPage = 1;
  String? _error;

  @override
  void initState() {
    super.initState();
    print('🙈 HiddenPostsScreen initialized');
    _loadHiddenPosts();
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
        _loadHiddenPosts();
      }
    }
  }

  Future<void> _loadHiddenPosts({bool refresh = false}) async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      _error = null;
      if (refresh) {
        _currentPage = 1;
        _hasMore = true;
        _hiddenPosts.clear();
      }
    });

    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      
      print('📥 Loading hidden posts, page: $_currentPage');
      
      final response = await apiService.getHiddenPosts(
        page: _currentPage,
        perPage: 20,
      );

      print('📦 Response received: ${response['status']}');

      if (response['status'] == 'success') {
        final data = response['data'];
        
        List<dynamic> hiddenPostsJson = [];
        if (data['data'] is List) {
          hiddenPostsJson = data['data'];
        }

        print('✅ Parsed ${hiddenPostsJson.length} hidden posts');

        final newHiddenPosts = hiddenPostsJson
            .map((json) => json as Map<String, dynamic>)
            .toList();

        setState(() {
          if (refresh) {
            _hiddenPosts = newHiddenPosts;
          } else {
            _hiddenPosts.addAll(newHiddenPosts);
          }
          _hasMore = hiddenPostsJson.length >= 20;
          if (!refresh) _currentPage++;
          _isLoading = false;
        });

        print('📊 Total hidden posts loaded: ${_hiddenPosts.length}');
      } else {
        throw Exception(response['message'] ?? 'Failed to load hidden posts');
      }
    } catch (e) {
      print('❌ Error loading hidden posts: $e');
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
      
      if (mounted && !refresh) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load hidden posts: ${e.toString()}'),
            backgroundColor: Colors.red[700],
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> _unhidePost(String postId, int index) async {
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final result = await apiService.unhidePost(postId);
      
      if (result['status'] == 'success') {
        setState(() {
          _hiddenPosts.removeAt(index);
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Post restored to your feed'),
              backgroundColor: Colors.green.shade700,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      print('❌ Error unhiding post: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to unhide post: ${e.toString()}'),
            backgroundColor: Colors.red[700],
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
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.visibility_off,
                color: Colors.grey.shade700,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Hidden Posts',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  if (_hiddenPosts.isNotEmpty)
                    Text(
                      '${_hiddenPosts.length} ${_hiddenPosts.length == 1 ? 'post' : 'posts'}',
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
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadHiddenPosts(refresh: true),
        color: Colors.blue,
        child: _buildBody(isDark),
      ),
    );
  }

  Widget _buildBody(bool isDark) {
    if (_error != null && _hiddenPosts.isEmpty) {
      return _buildErrorState(isDark);
    }

    if (_hiddenPosts.isEmpty && _isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              color: isDark ? Colors.blue[400] : Colors.blue,
            ),
            const SizedBox(height: 16),
            Text(
              'Loading hidden posts...',
              style: TextStyle(
                color: isDark ? Colors.grey[400] : Colors.grey[600],
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    if (_hiddenPosts.isEmpty) {
      return _buildEmptyState(isDark);
    }

    return ListView.builder(
      controller: _scrollController,
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: _hiddenPosts.length + (_hasMore && _isLoading ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == _hiddenPosts.length) {
          return Container(
            padding: const EdgeInsets.all(16),
            alignment: Alignment.center,
            child: CircularProgressIndicator(
              color: isDark ? Colors.blue[400] : Colors.blue,
            ),
          );
        }

        final hiddenPost = _hiddenPosts[index];
        final post = PostModel.fromJson(hiddenPost['post']);
        final hiddenAt = DateTime.parse(hiddenPost['hidden_at']);
        final reason = hiddenPost['reason'];

        return Column(
          children: [
            // Hidden info banner
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: isDark ? Colors.grey[850] : Colors.grey[100],
              child: Row(
                children: [
                  Icon(
                    Icons.visibility_off,
                    size: 16,
                    color: isDark ? Colors.grey[500] : Colors.grey[600],
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Hidden ${_formatTime(hiddenAt)} • ${_formatReason(reason)}',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.grey[500] : Colors.grey[600],
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _unhidePost(post.id, index),
                    child: const Text(
                      'Unhide',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Post card
            PostCard(
              key: ValueKey(post.id),
              post: post,
            ),
          ],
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
                  Icons.visibility_off,
                  size: 64,
                  color: isDark ? Colors.grey[600] : Colors.grey[400],
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'No Hidden Posts',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Posts you hide will appear here',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'You can unhide them anytime',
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
                'Failed to load hidden posts',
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
                onPressed: () => _loadHiddenPosts(refresh: true),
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

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);

    if (difference.inDays > 7) {
      return '${difference.inDays ~/ 7} ${difference.inDays ~/ 7 == 1 ? 'week' : 'weeks'} ago';
    } else if (difference.inDays > 0) {
      return '${difference.inDays} ${difference.inDays == 1 ? 'day' : 'days'} ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} ${difference.inHours == 1 ? 'hour' : 'hours'} ago';
    } else {
      return 'recently';
    }
  }

  String _formatReason(String reason) {
    switch (reason) {
      case 'not_interested':
        return 'Not interested';
      case 'inappropriate':
        return 'Inappropriate';
      case 'spam':
        return 'Spam';
      case 'repetitive':
        return 'Repetitive';
      default:
        return 'Other';
    }
  }
}