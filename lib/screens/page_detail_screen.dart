// screens/page_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/page_provider.dart';
import '../providers/auth_provider.dart';
import '../models/page_model.dart';
import '../models/post_model.dart';
import '../widgets/post_card.dart';
import 'create_page_screen.dart';
import '../widgets/create_page_post_card.dart';

class PageDetailScreen extends StatefulWidget {
  final String pageId;

  const PageDetailScreen({super.key, required this.pageId});

  @override
  _PageDetailScreenState createState() => _PageDetailScreenState();
}

class _PageDetailScreenState extends State<PageDetailScreen>
    with TickerProviderStateMixin {
  late TabController _tabController;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pageProvider = Provider.of<PageProvider>(context, listen: false);
      pageProvider.loadPageById(widget.pageId);
      pageProvider.loadPagePosts(widget.pageId, refresh: true);
    });

    // Add scroll listener for pagination
    _scrollController.addListener(() {
      if (_scrollController.position.pixels ==
          _scrollController.position.maxScrollExtent) {
        final pageProvider = Provider.of<PageProvider>(context, listen: false);
        if (!pageProvider.isPostsLoading) {
          // Load more posts (you'll need to implement pagination in the provider)
          // pageProvider.loadMorePagePosts(widget.pageId);
        }
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  ImageProvider _getPageImage(String? imageUrl) {
    if (imageUrl == null || imageUrl.isEmpty) {
      return const NetworkImage('https://lavalite.co.za/workspace/index.php/apps/files_sharing/publicpreview/AoHJkoqYrbC4zQX?file=/&fileId=782&x=1440&y=900&a=true&etag=139a02e8121d8a04c128988378a3f91a');
    }
    return NetworkImage(imageUrl);
  }

  void _launchUrl(String url) async {
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
    }
    
    final Uri uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the website')),
        );
      }
    }
  }

  void _launchEmail(String email) async {
    final Uri emailUri = Uri(
      scheme: 'mailto',
      path: email,
    );
    
    if (await canLaunchUrl(emailUri)) {
      await launchUrl(emailUri);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open email app')),
        );
      }
    }
  }

  void _launchPhone(String phone) async {
    final Uri phoneUri = Uri(
      scheme: 'tel',
      path: phone,
    );
    
    if (await canLaunchUrl(phoneUri)) {
      await launchUrl(phoneUri);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open phone app')),
        );
      }
    }
  }

  String _getCategoryDisplayName(String category) {
    return category.replaceAll('_', ' ').split(' ').map((word) {
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join(' ');
  }

  bool _isOwner(PageModel page, String? currentUserId) {
    return page.owner.id == currentUserId;
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final currentUserId = authProvider.user?['id']?.toString();

    return Scaffold(
      body: Consumer<PageProvider>(
        builder: (context, pageProvider, child) {
          if (pageProvider.isPageLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          final page = pageProvider.currentPage;
          if (page == null) {
            return const Center(
              child: Text('Page not found'),
            );
          }

          final isOwner = _isOwner(page, currentUserId);

          return NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              return [
                SliverAppBar(
                  expandedHeight: 200,
                  floating: false,
                  pinned: true,
                  flexibleSpace: FlexibleSpaceBar(
                    background: page.coverImageUrl != null
                        ? Image.network(
                            page.coverImageUrl!,
                            fit: BoxFit.cover,
                          )
                        : Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Theme.of(context).primaryColor,
                                  Theme.of(context).primaryColor.withOpacity(0.7),
                                ],
                              ),
                            ),
                          ),
                  ),
                  actions: [
                    if (isOwner)
                      PopupMenuButton<String>(
                        onSelected: (value) async {
                          if (value == 'edit') {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => CreatePageScreen(page: page),
                              ),
                            ).then((_) {
                              // Refresh page after editing
                              pageProvider.loadPageById(widget.pageId);
                            });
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
                                Navigator.pop(context);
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
                                Text('Edit Page'),
                              ],
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete, color: Colors.red),
                                SizedBox(width: 8),
                                Text('Delete Page', style: TextStyle(color: Colors.red)),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ];
            },
            body: Column(
              children: [
                // Page Header
                Container(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      // Profile Image and Basic Info
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 40,
                            backgroundImage: _getPageImage(page.profileImage),
                          ),
                          const SizedBox(width: 16),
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
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    if (page.isVerified)
                                      const Icon(
                                        Icons.verified,
                                        color: Colors.blue,
                                        size: 24,
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Chip(
                                  label: Text(
                                    _getCategoryDisplayName(page.category),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  backgroundColor: Colors.grey.shade200,
                                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Description
                      if (page.description.isNotEmpty)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            page.description,
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      
                      const SizedBox(height: 16),
                      
                      // Stats Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _buildStatColumn('Followers', page.followersCount.toString()),
                          _buildStatColumn('Posts', page.postsCount.toString()),
                          _buildStatColumn('Category', _getCategoryDisplayName(page.category)),
                        ],
                      ),
                      
                      const SizedBox(height: 16),
                      
                      // Contact Information
                      if (page.website != null || page.phone != null || page.email != null || page.address != null)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Contact Information',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                if (page.website != null && page.website!.isNotEmpty)
                                  _buildContactItem(
                                    Icons.language,
                                    page.website!,
                                    () => _launchUrl(page.website!),
                                  ),
                                if (page.phone != null && page.phone!.isNotEmpty)
                                  _buildContactItem(
                                    Icons.phone,
                                    page.phone!,
                                    () => _launchPhone(page.phone!),
                                  ),
                                if (page.email != null && page.email!.isNotEmpty)
                                  _buildContactItem(
                                    Icons.email,
                                    page.email!,
                                    () => _launchEmail(page.email!),
                                  ),
                                if (page.address != null && page.address!.isNotEmpty)
                                  _buildContactItem(
                                    Icons.location_on,
                                    page.address!,
                                    null,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      
                      const SizedBox(height: 16),
                      
                      // Follow/Unfollow Button (if not owner)
                      if (!isOwner)
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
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
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: Text(
                              page.isFollowing ? 'Unfollow' : 'Follow',
                              style: const TextStyle(fontSize: 16),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                
                // Tabs
                TabBar(
                  controller: _tabController,
                  tabs: const [
                    Tab(text: 'Posts'),
                    Tab(text: 'About'),
                  ],
                ),
                
                // Tab Content
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildPostsTab(pageProvider),
                      _buildAboutTab(page),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildStatColumn(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _buildContactItem(IconData icon, String text, VoidCallback? onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, size: 20, color: Colors.grey.shade600),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 14,
                  color: onTap != null ? Theme.of(context).primaryColor : Colors.grey.shade700,
                  decoration: onTap != null ? TextDecoration.underline : null,
                ),
              ),
            ),
            if (onTap != null)
              Icon(
                Icons.open_in_new,
                size: 16,
                color: Colors.grey.shade500,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostsTab(PageProvider pageProvider) {
  final authProvider = Provider.of<AuthProvider>(context, listen: false);
  final currentUserId = authProvider.user?['id']?.toString();
  final page = pageProvider.currentPage;
  final isOwner = page != null && _isOwner(page, currentUserId);

  return Column(
    children: [
      // Show create post card for page owners
      if (isOwner)
        CreatePagePostCard(
          pageId: widget.pageId,
          onPostCreated: (PostModel newPost) {
            // The post will be automatically added to the list via the provider
            // You can scroll to top or show a confirmation if needed
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Post created successfully on ${page?.name}'),
                backgroundColor: Colors.green,
              ),
            );
          },
        ),
      
      // Posts list
      Expanded(
        child: RefreshIndicator(
          onRefresh: () => pageProvider.loadPagePosts(widget.pageId, refresh: true),
          child: pageProvider.isPostsLoading && pageProvider.pagePosts.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : pageProvider.pagePosts.isEmpty
                  ? _buildEmptyPostsState(isOwner)
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: pageProvider.pagePosts.length + 
                          (pageProvider.isPostsLoading ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index >= pageProvider.pagePosts.length) {
                          return const Padding(
                            padding: EdgeInsets.all(16),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        
                        final post = pageProvider.pagePosts[index];
                        return PostCard(post: post);
                      },
                    ),
        ),
      ),
    ],
  );
}

// Add this helper method for empty state
Widget _buildEmptyPostsState(bool isOwner) {
  return Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.post_add_outlined,
          size: 80,
          color: Colors.grey,
        ),
        SizedBox(height: 16),
        Text(
          isOwner ? 'No posts yet' : 'No posts available',
          style: TextStyle(
            fontSize: 18,
            color: Colors.grey,
          ),
        ),
        SizedBox(height: 8),
        Text(
          isOwner 
            ? 'Start sharing content with your followers!'
            : 'This page hasn\'t posted anything yet.',
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}

  Widget _buildAboutTab(PageModel page) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildAboutSection('Description', page.description),
          _buildAboutSection('Category', _getCategoryDisplayName(page.category)),
          if (page.website != null && page.website!.isNotEmpty)
            _buildAboutSection('Website', page.website!),
          if (page.phone != null && page.phone!.isNotEmpty)
            _buildAboutSection('Phone', page.phone!),
          if (page.email != null && page.email!.isNotEmpty)
            _buildAboutSection('Email', page.email!),
          if (page.address != null && page.address!.isNotEmpty)
            _buildAboutSection('Address', page.address!),
          _buildAboutSection('Owner', page.owner.name),
          _buildAboutSection('Created', _formatDate(page.createdAt)),
        ],
      ),
    );
  }

  Widget _buildAboutSection(String title, String? content) {
    if (content == null || content.isEmpty) return const SizedBox.shrink();
    
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            content,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}