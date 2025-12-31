import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import '../services/search_service.dart';
import '../services/api_service.dart';
import '../widgets/post_card.dart';
import 'profile_screen.dart';
import 'hashtag_posts_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late TabController _tabController;
  bool _hasSearched = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    
    // Add listener for live search
    _searchController.addListener(_onSearchChanged);
    
    print('🔍 SearchScreen initialized with live search');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _tabController.dispose();
    print('🔍 SearchScreen disposed');
    super.dispose();
  }

  void _onSearchChanged() {
    // Cancel previous timer
    if (_debounce?.isActive ?? false) _debounce!.cancel();

    // Don't search if query is too short
    if (_searchController.text.trim().isEmpty) {
      setState(() {
        _hasSearched = false;
      });
      final searchService = Provider.of<SearchService>(context, listen: false);
      searchService.clearSearch();
      return;
    }

    // Debounce: Wait 500ms after user stops typing
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (_searchController.text.trim().isNotEmpty) {
        _performSearch();
      }
    });
  }

  void _performSearch() {
    final query = _searchController.text.trim();
    print('🔍 Performing search for: "$query"');
    
    if (query.isEmpty) {
      print('⚠️ Empty search query');
      return;
    }

    setState(() {
      _hasSearched = true;
    });

    final searchService = Provider.of<SearchService>(context, listen: false);
    searchService.searchAll(query);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Scaffold(
      backgroundColor: isDark ? Colors.black : Colors.grey[50],
      body: SafeArea(
        child: Column(
          children: [
            // Custom Header with Search Bar
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey[900] : Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Header Row
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => Navigator.pop(context),
                        tooltip: 'Back',
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Search',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  
                  // Search Bar
                  Container(
                    height: 45,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[850] : Colors.grey[100],
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: isDark 
                            ? Colors.grey[700]! 
                            : Colors.grey[300]!,
                        width: 1,
                      ),
                    ),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search users, posts, hashtags...',
                        hintStyle: TextStyle(
                          color: isDark ? Colors.grey[500] : Colors.grey[600],
                          fontSize: 15,
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                          size: 22,
                        ),
                        suffixIcon: _searchController.text.isNotEmpty
                            ? IconButton(
                                icon: Icon(
                                  Icons.clear,
                                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                                  size: 20,
                                ),
                                onPressed: () {
                                  print('🧹 Clear search field');
                                  _searchController.clear();
                                  setState(() {
                                    _hasSearched = false;
                                  });
                                  final searchService = Provider.of<SearchService>(context, listen: false);
                                  searchService.clearSearch();
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      style: TextStyle(
                        fontSize: 15,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                      onChanged: (value) {
                        setState(() {});
                      },
                    ),
                  ),
                  
                  // Modern Tabs (if search has been performed)
                  if (_hasSearched) ...[
                    const SizedBox(height: 12),
                    Consumer<SearchService>(
                      builder: (context, searchService, child) {
                        return Container(
                          decoration: BoxDecoration(
                            color: isDark ? Colors.grey[850] : Colors.grey[100],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.all(4),
                          child: TabBar(
                            controller: _tabController,
                            indicator: BoxDecoration(
                              color: isDark ? Colors.blue[700] : Colors.blue,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            indicatorSize: TabBarIndicatorSize.tab,
                            dividerColor: Colors.transparent,
                            labelColor: Colors.white,
                            unselectedLabelColor: isDark ? Colors.grey[400] : Colors.grey[700],
                            labelStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                            unselectedLabelStyle: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                            tabs: [
                              _buildModernTab(
                                'Users',
                                searchService.userResults.length,
                                searchService.isSearchingUsers,
                              ),
                              _buildModernTab(
                                'Posts',
                                searchService.postResults.length,
                                searchService.isSearchingPosts,
                              ),
                              _buildModernTab(
                                'Hashtags',
                                searchService.hashtagResults.length,
                                searchService.isSearchingHashtags,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
            
            // Content Area
            Expanded(
              child: _hasSearched
                  ? Consumer<SearchService>(
                      builder: (context, searchService, child) {
                        // Show loading indicator if all categories are loading
                        if (searchService.isSearching && 
                            searchService.userResults.isEmpty && 
                            searchService.postResults.isEmpty && 
                            searchService.hashtagResults.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                CircularProgressIndicator(
                                  color: isDark ? Colors.blue[400] : Colors.blue,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Searching...',
                                  style: TextStyle(
                                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        return TabBarView(
                          controller: _tabController,
                          children: [
                            _buildUsersTab(searchService, isDark),
                            _buildPostsTab(searchService, isDark),
                            _buildHashtagsTab(searchService, isDark),
                          ],
                        );
                      },
                    )
                  : _buildEmptyState(isDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernTab(String label, int count, bool isLoading) {
    return Tab(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLoading)
            const SizedBox(
              width: 12,
              height: 12,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            )
          else
            Text(label),
          if (count > 0 && !isLoading) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.3),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$count',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildUsersTab(SearchService searchService, bool isDark) {
    // Show loading for this specific tab
    if (searchService.isSearchingUsers) {
      return Center(
        child: CircularProgressIndicator(
          color: isDark ? Colors.blue[400] : Colors.blue,
        ),
      );
    }

    // Show error if user search specifically failed
    if (searchService.userError != null) {
      return _buildErrorState(
        'User search error',
        searchService.userError!,
        isDark,
      );
    }

    if (searchService.userResults.isEmpty) {
      return _buildEmptyResults('No users found', Icons.person_off, isDark);
    }

    return ListView.separated(
      itemCount: searchService.userResults.length,
      separatorBuilder: (context, index) => Divider(
        height: 1,
        color: isDark ? Colors.grey[800] : Colors.grey[200],
      ),
      itemBuilder: (context, index) {
        final user = searchService.userResults[index];
        return Container(
          color: isDark ? Colors.grey[900] : Colors.white,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: Hero(
              tag: 'user_avatar_${user.id}',
              child: CircleAvatar(
                radius: 28,
                backgroundImage: user.profileImage.isNotEmpty
                    ? NetworkImage(user.profileImage)
                    : const AssetImage('assets/images/default_avatar.png') as ImageProvider,
                onBackgroundImageError: (_, __) {},
              ),
            ),
            title: Text(
              '${user.name} ${user.surname ?? ''}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 16,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '@${user.displayUsername}',
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
            ),
            trailing: Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: isDark ? Colors.grey[600] : Colors.grey[400],
            ),
            onTap: () {
              print('👤 Navigating to profile: ${user.id}');
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ProfileScreen(userId: user.id),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildPostsTab(SearchService searchService, bool isDark) {
    // Show loading for this specific tab
    if (searchService.isSearchingPosts) {
      return Center(
        child: CircularProgressIndicator(
          color: isDark ? Colors.blue[400] : Colors.blue,
        ),
      );
    }

    // Show error if post search specifically failed
    if (searchService.postError != null) {
      return _buildErrorState(
        'Post search error',
        searchService.postError!,
        isDark,
        showTechHint: searchService.postError!.contains('404') || 
                       searchService.postError!.contains('not found'),
      );
    }

    if (searchService.postResults.isEmpty) {
      return _buildEmptyResults('No posts found', Icons.article_outlined, isDark);
    }

    return ListView.builder(
      itemCount: searchService.postResults.length,
      itemBuilder: (context, index) {
        final post = searchService.postResults[index];
        return PostCard(
          key: ValueKey(post.id),
          post: post,
        );
      },
    );
  }

  Widget _buildHashtagsTab(SearchService searchService, bool isDark) {
    // Show loading for this specific tab
    if (searchService.isSearchingHashtags) {
      return Center(
        child: CircularProgressIndicator(
          color: isDark ? Colors.blue[400] : Colors.blue,
        ),
      );
    }

    // Show error if hashtag search specifically failed
    if (searchService.hashtagError != null) {
      return _buildErrorState(
        'Hashtag search error',
        searchService.hashtagError!,
        isDark,
      );
    }

    if (searchService.hashtagResults.isEmpty) {
      return _buildEmptyResults('No hashtags found', Icons.tag, isDark);
    }

    return ListView.separated(
      itemCount: searchService.hashtagResults.length,
      separatorBuilder: (context, index) => Divider(
        height: 1,
        color: isDark ? Colors.grey[800] : Colors.grey[200],
      ),
      itemBuilder: (context, index) {
        final hashtag = searchService.hashtagResults[index];
        return Container(
          color: isDark ? Colors.grey[900] : Colors.white,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            leading: Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.blue[400]!, Colors.blue[600]!],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.tag, color: Colors.white, size: 24),
            ),
            title: Text(
              '#${hashtag.name}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${hashtag.postsCount} ${hashtag.postsCount == 1 ? 'post' : 'posts'}',
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
            ),
            trailing: Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: isDark ? Colors.grey[600] : Colors.grey[400],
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
          ),
        );
      },
    );
  }

  Widget _buildErrorState(String title, String message, bool isDark, {bool showTechHint = false}) {
    return Center(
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
              title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
            if (showTechHint) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[850] : Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isDark ? Colors.grey[700]! : Colors.blue[200]!,
                  ),
                ),
                child: Text(
                  'Add route to api.php:\nRoute::get(\'/posts/search\', [PostController::class, \'search\']);',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.blue[300] : Colors.blue[800],
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyResults(String message, IconData icon, bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 80,
            color: isDark ? Colors.grey[700] : Colors.grey[300],
          ),
          const SizedBox(height: 20),
          Text(
            message,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Try a different search term',
            style: TextStyle(
              fontSize: 14,
              color: isDark ? Colors.grey[600] : Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue[400]!, Colors.blue[600]!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.search,
              size: 64,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 28),
          Text(
            'Search Mash',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Find users, posts, and hashtags',
            style: TextStyle(
              fontSize: 16,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Results appear as you type',
            style: TextStyle(
              fontSize: 14,
              color: isDark ? Colors.grey[600] : Colors.grey[500],
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }
}