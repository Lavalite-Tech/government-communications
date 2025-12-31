// Create a new file: lib/screens/followed_hashtags_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../models/hashtag_model.dart';
import 'hashtag_posts_screen.dart';

class FollowedHashtagsScreen extends StatefulWidget {
  const FollowedHashtagsScreen({Key? key}) : super(key: key);

  @override
  State<FollowedHashtagsScreen> createState() => _FollowedHashtagsScreenState();
}

class _FollowedHashtagsScreenState extends State<FollowedHashtagsScreen> {
  List<HashtagModel> _followedHashtags = [];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    print('🔖 FollowedHashtagsScreen initialized');
    _loadFollowedHashtags();
  }

  Future<void> _loadFollowedHashtags({bool refresh = false}) async {
    if (_isLoading && !refresh) return;

    setState(() {
      _isLoading = true;
      _error = null;
      if (refresh) {
        _followedHashtags.clear();
      }
    });

    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      
      print('📥 Loading followed hashtags');
      
      final response = await apiService.getFollowedHashtags();

      print('📦 Response received: ${response['status']}');

      if (response['status'] == 'success') {
        final data = response['data'];
        
        List<dynamic> hashtagsJson = [];
        if (data is List) {
          hashtagsJson = data;
        }

        print('✅ Parsed ${hashtagsJson.length} followed hashtags');

        final hashtags = hashtagsJson
            .map((json) => HashtagModel.fromJson(json))
            .toList();

        setState(() {
          _followedHashtags = hashtags;
          _isLoading = false;
        });

        print('📊 Total followed hashtags loaded: ${_followedHashtags.length}');
      } else {
        throw Exception(response['message'] ?? 'Failed to load followed hashtags');
      }
    } catch (e) {
      print('❌ Error loading followed hashtags: $e');
      setState(() {
        _isLoading = false;
        _error = e.toString();
      });
      
      if (mounted && !refresh) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load followed hashtags: ${e.toString()}'),
            backgroundColor: Colors.red[700],
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> _unfollowHashtag(String hashtagId, String hashtagName, int index) async {
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final result = await apiService.toggleHashtagFollow(hashtagId);
      
      if (result['status'] == 'success') {
        setState(() {
          _followedHashtags.removeAt(index);
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Unfollowed #$hashtagName'),
              backgroundColor: Colors.grey.shade700,
              duration: const Duration(seconds: 2),
              action: SnackBarAction(
                label: 'UNDO',
                textColor: Colors.white,
                onPressed: () => _refollowHashtag(hashtagId, hashtagName),
              ),
            ),
          );
        }
      }
    } catch (e) {
      print('❌ Error unfollowing hashtag: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to unfollow hashtag: ${e.toString()}'),
            backgroundColor: Colors.red[700],
          ),
        );
      }
    }
  }

  Future<void> _refollowHashtag(String hashtagId, String hashtagName) async {
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      await apiService.toggleHashtagFollow(hashtagId);
      
      // Reload the list
      _loadFollowedHashtags(refresh: true);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Following #$hashtagName again'),
            backgroundColor: Colors.blue.shade700,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('❌ Error refollowing hashtag: $e');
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
                    'Followed Hashtags',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  if (_followedHashtags.isNotEmpty)
                    Text(
                      '${_followedHashtags.length} ${_followedHashtags.length == 1 ? 'hashtag' : 'hashtags'}',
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
        onRefresh: () => _loadFollowedHashtags(refresh: true),
        color: Colors.blue,
        child: _buildBody(isDark),
      ),
    );
  }

  Widget _buildBody(bool isDark) {
    if (_error != null && _followedHashtags.isEmpty) {
      return _buildErrorState(isDark);
    }

    if (_followedHashtags.isEmpty && _isLoading) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(
              color: isDark ? Colors.blue[400] : Colors.blue,
            ),
            const SizedBox(height: 16),
            Text(
              'Loading followed hashtags...',
              style: TextStyle(
                color: isDark ? Colors.grey[400] : Colors.grey[600],
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    if (_followedHashtags.isEmpty) {
      return _buildEmptyState(isDark);
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 16),
      itemCount: _followedHashtags.length,
      separatorBuilder: (context, index) => Divider(
        height: 1,
        color: isDark ? Colors.grey[800] : Colors.grey[200],
      ),
      itemBuilder: (context, index) {
        final hashtag = _followedHashtags[index];
        return _buildHashtagTile(hashtag, index, isDark);
      },
    );
  }

  Widget _buildHashtagTile(HashtagModel hashtag, int index, bool isDark) {
    return Container(
      color: isDark ? Colors.grey[900] : Colors.white,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        leading: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.blue[400]!, Colors.blue[600]!],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.blue.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(Icons.tag, color: Colors.white, size: 28),
        ),
        title: Text(
          '#${hashtag.name}',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 17,
            color: isDark ? Colors.white : Colors.black87,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            children: [
              Icon(
                Icons.article_outlined,
                size: 14,
                color: isDark ? Colors.grey[500] : Colors.grey[600],
              ),
              const SizedBox(width: 4),
              Text(
                '${hashtag.postsCount} ${hashtag.postsCount == 1 ? 'post' : 'posts'}',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.grey[500] : Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Unfollow button
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[800] : Colors.grey[200],
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Following',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.grey[400] : Colors.grey[700],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: isDark ? Colors.grey[600] : Colors.grey[400],
            ),
          ],
        ),
        onTap: () {
          print('#️⃣ Navigating to hashtag posts: ${hashtag.name}');
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => HashtagPostsScreen(
                hashtag: hashtag.name,
              ),
            ),
          );
        },
        onLongPress: () {
          _showUnfollowDialog(hashtag.id, hashtag.name, index);
        },
      ),
    );
  }

  void _showUnfollowDialog(String hashtagId, String hashtagName, int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Unfollow #$hashtagName?'),
        content: const Text(
          'You\'ll see less content from this hashtag in your feed.',
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _unfollowHashtag(hashtagId, hashtagName, index);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade600,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Unfollow'),
          ),
        ],
      ),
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
                'No Followed Hashtags',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Follow hashtags to see more content you\'re interested in',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  // Optionally navigate to search or trending hashtags
                },
                icon: const Icon(Icons.search),
                label: const Text('Discover Hashtags'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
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
                'Failed to load followed hashtags',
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
                onPressed: () => _loadFollowedHashtags(refresh: true),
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
}