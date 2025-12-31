// screens/pages_list_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/page_provider.dart';
import '../providers/auth_provider.dart';
import '../models/page_model.dart';
import 'page_detail_screen.dart';
import 'create_page_screen.dart';

class PagesListScreen extends StatefulWidget {
  const PagesListScreen({super.key});

  @override
  _PagesListScreenState createState() => _PagesListScreenState();
}

class _PagesListScreenState extends State<PagesListScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  
  String? _selectedCategory;
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pageProvider = Provider.of<PageProvider>(context, listen: false);
      pageProvider.loadPages(refresh: true);
      pageProvider.loadMyPages();
      pageProvider.loadCategories();
    });

    // Add scroll listener for pagination
    _scrollController.addListener(() {
      if (_scrollController.position.pixels ==
          _scrollController.position.maxScrollExtent) {
        final pageProvider = Provider.of<PageProvider>(context, listen: false);
        if (pageProvider.hasMorePages && !pageProvider.isPagesLoading) {
          pageProvider.loadMorePages(
            category: _selectedCategory,
            search: _searchController.text.trim().isEmpty 
                ? null 
                : _searchController.text.trim(),
          );
        }
      }
    });

    _tabController.addListener(() {
      if (_tabController.index == 1) {
        // Load my pages when switching to My Pages tab
        final pageProvider = Provider.of<PageProvider>(context, listen: false);
        pageProvider.loadMyPages();
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  ImageProvider _getPageImage(String? imageUrl) {
    if (imageUrl == null || imageUrl.isEmpty) {
      return const NetworkImage('https://lavalite.co.za/workspace/index.php/apps/files_sharing/publicpreview/AoHJkoqYrbC4zQX?file=/&fileId=782&x=1440&y=900&a=true&etag=139a02e8121d8a04c128988378a3f91a');
    }
    return NetworkImage(imageUrl);
  }

  void _showCategoryFilter() {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Consumer<PageProvider>(
          builder: (context, pageProvider, child) {
            return Container(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Filter by Category',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        label: const Text('All'),
                        selected: _selectedCategory == null,
                        onSelected: (selected) {
                          setState(() {
                            _selectedCategory = null;
                          });
                          pageProvider.loadPages(refresh: true);
                          Navigator.pop(context);
                        },
                      ),
                      ...pageProvider.categories.map((category) {
                        return FilterChip(
                          label: Text(category.replaceAll('_', ' ').toUpperCase()),
                          selected: _selectedCategory == category,
                          onSelected: (selected) {
                            setState(() {
                              _selectedCategory = selected ? category : null;
                            });
                            pageProvider.loadPages(
                              category: _selectedCategory,
                              refresh: true,
                            );
                            Navigator.pop(context);
                          },
                        );
                      }).toList(),
                    ],
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _onSearchChanged(String query) {
    final pageProvider = Provider.of<PageProvider>(context, listen: false);
    
    if (query.trim().isEmpty) {
      setState(() {
        _isSearching = false;
      });
      pageProvider.loadPages(category: _selectedCategory, refresh: true);
    } else {
      setState(() {
        _isSearching = true;
      });
      
      // Debounce search
      Future.delayed(const Duration(milliseconds: 500), () {
        if (_searchController.text.trim() == query.trim()) {
          pageProvider.loadPages(
            category: _selectedCategory,
            search: query.trim(),
            refresh: true,
          );
        }
      });
    }
  }

  String _getCategoryDisplayName(String category) {
    return category.replaceAll('_', ' ').split(' ').map((word) {
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join(' ');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pages'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'All Pages'),
            Tab(text: 'My Pages'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showCategoryFilter,
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search pages...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                      )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Colors.grey.shade100,
              ),
              onChanged: _onSearchChanged,
            ),
          ),
          
          // Category Filter Chip
          if (_selectedCategory != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Chip(
                    label: Text(_getCategoryDisplayName(_selectedCategory!)),
                    deleteIcon: const Icon(Icons.close, size: 18),
                    onDeleted: () {
                      setState(() {
                        _selectedCategory = null;
                      });
                      final pageProvider = Provider.of<PageProvider>(context, listen: false);
                      pageProvider.loadPages(refresh: true);
                    },
                  ),
                ],
              ),
            ),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildAllPagesTab(),
                _buildMyPagesTab(),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const CreatePageScreen(),
            ),
          ).then((_) {
            // Refresh pages after creating a new one
            final pageProvider = Provider.of<PageProvider>(context, listen: false);
            pageProvider.loadPages(refresh: true);
            pageProvider.loadMyPages();
          });
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildAllPagesTab() {
    return Consumer<PageProvider>(
      builder: (context, pageProvider, child) {
        return RefreshIndicator(
          onRefresh: () => pageProvider.refreshPages(
            category: _selectedCategory,
            search: _searchController.text.trim().isEmpty 
                ? null 
                : _searchController.text.trim(),
          ),
          child: pageProvider.isPagesLoading && pageProvider.pages.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : pageProvider.pages.isEmpty
                  ? _buildEmptyState('No pages found', 'Try adjusting your search or filters')
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: pageProvider.pages.length + (pageProvider.hasMorePages ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= pageProvider.pages.length) {
                          // Loading indicator for pagination
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        
                        final page = pageProvider.pages[index];
                        return _buildPageCard(page);
                      },
                    ),
        );
      },
    );
  }

  Widget _buildMyPagesTab() {
    return Consumer<PageProvider>(
      builder: (context, pageProvider, child) {
        return RefreshIndicator(
          onRefresh: pageProvider.loadMyPages,
          child: pageProvider.isLoading && pageProvider.myPages.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : pageProvider.myPages.isEmpty
                  ? _buildEmptyState(
                      'No pages created yet',
                      'Create your first page to get started!',
                      showCreateButton: true,
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: pageProvider.myPages.length,
                      itemBuilder: (context, index) {
                        final page = pageProvider.myPages[index];
                        return _buildPageCard(page, isOwned: true);
                      },
                    ),
        );
      },
    );
  }

  Widget _buildPageCard(PageModel page, {bool isOwned = false}) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => PageDetailScreen(pageId: page.id),
            ),
          );
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Page Avatar
              CircleAvatar(
                radius: 30,
                backgroundImage: _getPageImage(page.profileImage),
              ),
              const SizedBox(width: 16),
              
              // Page Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            page.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (page.isVerified)
                          const Icon(
                            Icons.verified,
                            color: Colors.blue,
                            size: 18,
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      page.description,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 14,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Chip(
                          label: Text(
                            _getCategoryDisplayName(page.category),
                            style: const TextStyle(fontSize: 12),
                          ),
                          backgroundColor: Colors.grey.shade200,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${page.followersCount} followers',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              
              // Follow Button or Options
              if (isOwned)
                PopupMenuButton<String>(
                  onSelected: (value) async {
                    final pageProvider = Provider.of<PageProvider>(context, listen: false);
                    
                    if (value == 'edit') {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => CreatePageScreen(page: page),
                        ),
                      );
                    } else if (value == 'delete') {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Delete Page'),
                          content: Text('Are you sure you want to delete "${page.name}"?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel'),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                      
                      if (confirm == true && context.mounted) {
                        final result = await pageProvider.deletePage(page.id);
                        if (result['success'] == true && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(result['message'])),
                          );
                        }
                      }
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit),
                          SizedBox(width: 8),
                          Text('Edit'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Delete', style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                  ],
                )
              else
                Consumer<PageProvider>(
                  builder: (context, pageProvider, child) {
                    return ElevatedButton(
                      onPressed: () async {
                        final result = await pageProvider.togglePageFollow(page.id);
                        if (result['success'] != true && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(result['message'])),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: page.isFollowing 
                            ? Colors.grey.shade300 
                            : Theme.of(context).primaryColor,
                        foregroundColor: page.isFollowing 
                            ? Colors.black 
                            : Colors.white,
                      ),
                      child: Text(page.isFollowing ? 'Following' : 'Follow'),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(String title, String subtitle, {bool showCreateButton = false}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.pages_outlined,
            size: 80,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade500,
            ),
            textAlign: TextAlign.center,
          ),
          if (showCreateButton) ...[
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const CreatePageScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.add),
              label: const Text('Create Page'),
            ),
          ],
        ],
      ),
    );
  }
}