import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../models/admin_notification_model.dart';
import '../models/user_model.dart';
import '../models/story_model.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../services/admin_notification_service.dart';
import '../services/api_service.dart';
import '../services/interaction_service.dart';
import '../services/online_status_service.dart';
import '../services/story_service.dart';
import '../services/app_update_service.dart';
import '../services/notification_service.dart';
import '../models/post_model.dart';
import '../widgets/admin_notification_banner.dart';
import '../widgets/interaction_stats_widget.dart';
import '../widgets/profile_header.dart';
import '../widgets/stories_section.dart';
import '../widgets/create_post_card.dart';
import '../widgets/post_card.dart';
import '../widgets/welcome_message_widget.dart';
import 'reels_screen.dart';
import 'scheduled_posts_screen.dart';
import 'search_screen.dart';
import 'sports/sports_screen.dart';
import 'profile_screen.dart';
import 'notifications_screen.dart';
import 'app_settings_screen.dart';
import 'verification_status_screen.dart';
import '../services/video_visibility_service.dart';
import 'dart:math' as math;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  _HomeScreenState createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin, WidgetsBindingObserver {
  final List<PostModel> _posts = [];
  List<UserStories> _userStories = [];
  bool _isLoading = false;
  bool _isStoriesLoading = true;
  int _currentPage = 1;
  bool _hasMore = true;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  late InteractionService _interactionService;
  final Map<String, bool> _postVisibility = {};
  String _appVersion = '1.0.0';
  bool _showBackToTop = false;
  final VideoVisibilityService _videoVisibilityService = VideoVisibilityService();

  bool _showBottomNav = true;
  double _lastScrollOffset = 0;

  // Christmas animations
  late AnimationController _snowfallController;
  late AnimationController _lightsController;
  final List<Snowflake> _snowflakes = [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    _interactionService = InteractionService();
    
    _initChristmasAnimations();
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAppVersion();
      _loadPosts();
      _loadStories();
      _loadAdminNotifications();
      _initializeNotifications();
      _initializeInteractionService();
      _initializeOnlineStatus();
      AppUpdateService.checkForUpdate(context);
    });
  }

  void _initChristmasAnimations() {
    _snowfallController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();

    _lightsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    final random = math.Random();
    for (int i = 0; i < 50; i++) {
      _snowflakes.add(Snowflake(
        x: random.nextDouble(),
        y: random.nextDouble(),
        size: random.nextDouble() * 4 + 2,
        speed: random.nextDouble() * 0.5 + 0.5,
        opacity: random.nextDouble() * 0.6 + 0.4,
      ));
    }
  }

  Widget _buildChristmasReelsBanner(bool isDark) {
  return Container(
    height: 70,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.green[700]!,
          Colors.red[700]!,
        ],
      ),
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: Colors.green.withOpacity(0.3),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _navigateToReels,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_circle_filled,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              const Flexible(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🎬 Scrolls',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Festive videos',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

  Future<void> _loadAppVersion() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      setState(() {
        _appVersion = 'v${packageInfo.version}';
      });
    } catch (e) {
      print('❌ Error loading app version: $e');
    }
  }

  Future<void> _initializeInteractionService() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.getToken();
      
      if (token != null && token.isNotEmpty) {
        _interactionService.setToken(token);
        print('✅ Interaction service initialized');
      }
    } catch (e) {
      print('❌ Error initializing interaction service: $e');
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _interactionService.dispose();
    _scrollController.dispose();
    _setAppInactive();
    _videoVisibilityService.pauseAllVideos();
    _snowfallController.dispose();
    _lightsController.dispose();
    super.dispose();
  }

  Future<void> _initializeNotifications() async {
    try {
      final notificationService = Provider.of<NotificationService>(context, listen: false);
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final token = authProvider.getToken();
      
      if (token != null && token.isNotEmpty) {
        notificationService.setToken(token);
        await notificationService.initialize();
      }
    } catch (e) {
      print('❌ Error initializing notifications: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    print('🔄 AppLifecycleState changed: $state');
    
    final onlineStatusService = Provider.of<OnlineStatusService>(context, listen: false);
    
    switch (state) {
      case AppLifecycleState.resumed:
        print('📱 App resumed - setting online');
        onlineStatusService.initialize();
        _videoVisibilityService.setScreenActive(true);
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        print('📱 App inactive/paused - setting offline');
        onlineStatusService.setOffline();
        _videoVisibilityService.setScreenActive(false);
        break;
    }
  }

  Future<void> _initializeOnlineStatus() async {
    try {
      final onlineStatusService = Provider.of<OnlineStatusService>(context, listen: false);
      print('🚀 Initializing online status service from HomeScreen');
      await onlineStatusService.initialize();
      onlineStatusService.printDebugInfo();
    } catch (e) {
      print('❌ Error initializing online status: $e');
    }
  }

  Future<void> _setAppInactive() async {
    try {
      final onlineStatusService = Provider.of<OnlineStatusService>(context, listen: false);
      print('🛑 Setting app inactive from dispose');
      await onlineStatusService.setOffline();
      onlineStatusService.printDebugInfo();
    } catch (e) {
      print('❌ Error setting app inactive: $e');
    }
  }

  List<AdminNotificationModel> _adminNotifications = [];
  bool _isLoadingAdminNotifications = false;
  final AdminNotificationService _adminNotificationService = AdminNotificationService();

  Future<void> _loadAdminNotifications() async {
    setState(() => _isLoadingAdminNotifications = true);
    
    try {
      final notifications = await _adminNotificationService.getActiveNotifications();
      setState(() {
        _adminNotifications = notifications;
        _isLoadingAdminNotifications = false;
      });
      
      print('✅ Loaded ${notifications.length} admin notifications');
    } catch (e) {
      print('❌ Error loading admin notifications: $e');
      setState(() => _isLoadingAdminNotifications = false);
    }
  }

  void _handleNotificationDismissed(String notificationId) {
    setState(() {
      _adminNotifications.removeWhere((n) => n.id == notificationId);
    });
  }

  void _onScroll() {
    final screenHeight = MediaQuery.of(context).size.height;
    _videoVisibilityService.calculateActiveVideo(screenHeight);

    final currentOffset = _scrollController.offset;
    final scrollDelta = currentOffset - _lastScrollOffset;
    
    if (scrollDelta > 5 && _showBottomNav) {
      setState(() => _showBottomNav = false);
    } else if (scrollDelta < -5 && !_showBottomNav) {
      setState(() => _showBottomNav = true);
    }
    
    _lastScrollOffset = currentOffset;

    if (_scrollController.offset > 400 && !_showBackToTop) {
      setState(() => _showBackToTop = true);
    } else if (_scrollController.offset <= 400 && _showBackToTop) {
      setState(() => _showBackToTop = false);
    }

    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent * 0.8) {
      if (_hasMore && !_isLoading) {
        _loadPosts();
      }
    }
  }

  void _scrollToTop() {
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _loadStories() async {
    setState(() {
      _isStoriesLoading = true;
    });

    try {
      final storyService = Provider.of<StoryService>(context, listen: false);
      final stories = await storyService.getStories();

      setState(() {
        _userStories = stories;
        _isStoriesLoading = false;
      });
    } catch (e) {
      setState(() {
        _isStoriesLoading = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load stories: $e')),
        );
      }
    }
  }

  Future<void> _loadPosts({bool refresh = false}) async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
      if (refresh) {
        _currentPage = 1;
        _hasMore = true;
        _posts.clear();
      }
    });

    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      
      final newPosts = await apiService.getPersonalizedFeed(
        page: _currentPage,
        perPage: 20,
      );

      setState(() {
        if (refresh) {
          _posts.clear();
        }
        
        for (var newPost in newPosts) {
          if (!_posts.any((existingPost) => existingPost.id == newPost.id)) {
            _posts.add(newPost);
          }
        }
        
        _isLoading = false;
        _hasMore = newPosts.isNotEmpty;
        _currentPage++;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load posts: $e')),
        );
      }
    }
  }

  void _handlePostCreated(PostModel post) {
    setState(() {
      _posts.insert(0, post);
    });
  }

  void _handleStoryCreated() {
    _loadStories();
  }

  void _navigateToReels() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const ReelsScreen(),
      ),
    );
  }

  void _navigateToSports() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const SportsScreen(),
      ),
    );
  }

  void _navigateToProfile() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final currentUserId = authProvider.user?['id']?.toString();
    
    if (currentUserId != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ProfileScreen(userId: currentUserId),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to load profile')),
      );
    }
  }

  void _navigateToNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const NotificationsScreen(),
      ),
    );
  }

  void _showAppDrawer() {
    final apiService = Provider.of<ApiService>(context, listen: false);
    
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => AppDrawer(
        appVersion: _appVersion,
        apiService: apiService,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      key: _scaffoldKey,
      drawer: HomeDrawer(
        appVersion: _appVersion,
        onNavigateToSports: _navigateToSports,
        onNavigateToReels: _navigateToReels,
        onNavigateToProfile: _navigateToProfile,
        onNavigateToNotifications: _navigateToNotifications,
      ),
      appBar: _buildChristmasAppBar(isDark),
      body: Stack(
        children: [
          AnimatedBuilder(
            animation: _snowfallController,
            builder: (context, child) {
              return CustomPaint(
                painter: SnowfallPainter(
                  snowflakes: _snowflakes,
                  animation: _snowfallController.value,
                ),
                child: Container(),
              );
            },
          ),
          
          RefreshIndicator(
            onRefresh: () async {
              await Future.wait([
                _loadPosts(refresh: true),
                _loadStories(),
                _loadAdminNotifications(),
              ]);
              final notificationService = Provider.of<NotificationService>(context, listen: false);
              await notificationService.loadNotifications(refresh: true);
              await notificationService.fetchUnreadCount();
              AppUpdateService.checkForUpdate(context);
            },
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              slivers: [
                SliverToBoxAdapter(
                  child: Consumer<AuthProvider>(
                    builder: (context, authProvider, child) {
                      if (authProvider.user == null) {
                        return const SizedBox.shrink();
                      }
                      
                      final user = authProvider.user!;
                      
                      return ProfileHeader(
                        user: UserModel(
                          id: user['id']?.toString() ?? '0',
                          name: user['name']?.toString() ?? 'User',
                          surname: user['surname']?.toString() ?? '',
                          username: user['username']?.toString() ?? 
                                  user['email']?.toString().split('@').first ?? 'user',
                          email: user['email']?.toString() ?? 'user@example.com',
                          profileImage: user['profile_image_url']?.toString() ?? '',
                          role: user['role']?.toString() ?? 'user',
                        ),
                        onAddStory: _handleStoryCreated,
                      );
                    },
                  ),
                ),
                
                SliverToBoxAdapter(
                  child: _buildChristmasBanner(isDark),
                ),
                
                if (_adminNotifications.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Column(
                      children: _adminNotifications.map((notification) {
                        return AdminNotificationBanner(
                          key: ValueKey(notification.id),
                          notification: notification,
                          onDismissed: () => _handleNotificationDismissed(notification.id),
                        );
                      }).toList(),
                    ),
                  ),
                SliverToBoxAdapter(
                  child: _isStoriesLoading
                      ? Container(
                          height: 100,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: const Center(
                            child: CircularProgressIndicator(),
                          ),
                        )
                      : StoriesSection(
                          userStories: _userStories,
                          onStoryCreated: _handleStoryCreated,
                        ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildChristmasSportsBanner(isDark),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildChristmasReelsBanner(isDark),
                        ),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: WelcomeMessageWidget(
                    onTap: () {
                      print('Welcome message tapped!');
                    },
                  ),
                ),
                SliverToBoxAdapter(
                  child: CreatePostCard(
                    apiService: Provider.of<ApiService>(context, listen: false),
                    onPostCreated: _handlePostCreated,
                  ),
                ),
                if (_isLoading && _posts.isEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      return PostCard(
                        key: ValueKey(_posts[index].id),
                        post: _posts[index],
                      );
                    },
                    childCount: _posts.length,
                    addAutomaticKeepAlives: true,
                    addRepaintBoundaries: true,
                    addSemanticIndexes: true,
                  ),
                ),
                if (_isLoading && _posts.isNotEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ),
                if (!_hasMore && _posts.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Center(
                        child: Text(
                          '🎄 You\'re all caught up! 🎅',
                          style: TextStyle(
                            color: Colors.red[700],
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(
                  child: SizedBox(height: 60),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: AnimatedScale(
        scale: _showBackToTop ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        child: AnimatedOpacity(
          opacity: _showBackToTop ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 300),
          child: GestureDetector(
            onTap: _scrollToTop,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.red[700]!,
                    Colors.green[700]!,
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.red.withOpacity(0.6),
                    blurRadius: 25,
                    spreadRadius: 1,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.arrow_upward_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: _showBottomNav
          ? AnimatedSlide(
              duration: const Duration(milliseconds: 300),
              offset: Offset.zero,
              child: _buildBottomNavigationBar(isDark),
            )
          : null,
    );
  }

  PreferredSizeWidget _buildChristmasAppBar(bool isDark) {
    return AppBar(
      elevation: 0,
      automaticallyImplyLeading: false,
      flexibleSpace: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.red[700]!,
              Colors.green[700]!,
            ],
          ),
        ),
        child: AnimatedBuilder(
          animation: _lightsController,
          builder: (context, child) {
            return CustomPaint(
              painter: ChristmasLightsPainter(
                animation: _lightsController.value,
              ),
              child: child,
            );
          },
          child: SafeArea(
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(
                    children: [
                      const Text(
                        '🎄',
                        style: TextStyle(fontSize: 24),
                      ),
                      const SizedBox(width: 8),
                      Image.asset(
                        'assets/images/name.png',
                        height: 24,
                      ),
                      const SizedBox(width: 8),
                      Consumer<OnlineStatusService>(
                        builder: (context, onlineService, child) {
                          return Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: onlineService.isOnline ? Colors.white : Colors.red[300],
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.white.withOpacity(0.5),
                                  blurRadius: 4,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.search, size: 26, color: Colors.white),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const SearchScreen(),
                      ),
                    );
                  },
                  tooltip: 'Search',
                ),
                IconButton(
                  icon: const Stack(
                    children: [
                      Icon(Icons.play_circle_outline, size: 26, color: Colors.white),
                    ],
                  ),
                  onPressed: _navigateToReels,
                  tooltip: 'Watch Scrolls',
                ),
                IconButton(
                  icon: const Icon(Icons.menu, size: 26, color: Colors.white),
                  onPressed: _showAppDrawer,
                  tooltip: 'Menu',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildChristmasBanner(bool isDark) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.red[700]!,
            Colors.red[900]!,
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.red.withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          const Text(
            '🎅',
            style: TextStyle(fontSize: 48),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Merry Christmas! 🎄',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Wishing you joy and happiness this festive season!',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
              ],
            ),
          ),
          const Text(
            '🎁',
            style: TextStyle(fontSize: 36),
          ),
        ],
      ),
    );
  }

  Widget _buildChristmasSportsBanner(bool isDark) {
  return Container(
    height: 70,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.red[700]!,
          Colors.green[700]!,
        ],
      ),
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(
          color: Colors.red.withOpacity(0.3),
          blurRadius: 6,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _navigateToSports,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.sports_soccer,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 10),
              const Flexible(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '⚽ Sports',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Holiday matches',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

  Widget _buildBottomNavigationBar(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.red[700]!,
            Colors.green[700]!,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(
                icon: Icons.arrow_forward_ios_rounded,
                label: 'Menu',
                onTap: () {
                  _scaffoldKey.currentState?.openDrawer();
                },
                isDark: false,
              ),
              _buildNavItem(
                icon: Icons.home_outlined,
                label: 'Home',
                onTap: () {
                  _scrollToTop();
                },
                isDark: false,
              ),
              _buildNavItem(
                icon: Icons.explore_outlined,
                label: 'Explore',
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Explore - Coming Soon!'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                },
                isDark: false,
              ),
              _buildNavItem(
                icon: Icons.notifications_outlined,
                label: 'Alerts',
                onTap: _navigateToNotifications,
                isDark: false,
              ),
              _buildNavItem(
                icon: Icons.person_outline,
                label: 'Profile',
                onTap: _navigateToProfile,
                isDark: false,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required bool isDark,
    bool showBadge = false,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  children: [
                    Icon(
                      icon,
                      size: 26,
                      color: Colors.white,
                    ),
                    if (showBadge)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: Colors.yellow,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: 1.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Snowflake model
class Snowflake {
  final double x;
  final double y;
  final double size;
  final double speed;
  final double opacity;

  Snowflake({
    required this.x,
    required this.y,
    required this.size,
    required this.speed,
    required this.opacity,
  });
}

// Snowfall painter
class SnowfallPainter extends CustomPainter {
  final List<Snowflake> snowflakes;
  final double animation;

  SnowfallPainter({
    required this.snowflakes,
    required this.animation,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    for (var snowflake in snowflakes) {
      final y = ((snowflake.y + animation * snowflake.speed) % 1.0) * size.height;
      final x = snowflake.x * size.width;

      paint.color = Colors.white.withOpacity(snowflake.opacity);
      canvas.drawCircle(
        Offset(x, y),
        snowflake.size,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(SnowfallPainter oldDelegate) => true;
}

// Christmas lights painter
class ChristmasLightsPainter extends CustomPainter {
  final double animation;

  ChristmasLightsPainter({required this.animation});

  @override
  void paint(Canvas canvas, Size size) {
    final colors = [Colors.red, Colors.green, Colors.yellow, Colors.blue];
    final spacing = size.width / 10;

    for (int i = 0; i < 10; i++) {
      final color = colors[i % colors.length];
      final opacity = (math.sin(animation * math.pi * 2 + i) + 1) / 2;

      final paint = Paint()
        ..color = color.withOpacity(opacity * 0.6)
        ..style = PaintingStyle.fill;

      canvas.drawCircle(
        Offset(spacing * i + spacing / 2, 8),
        4,
        paint,
      );
    }
  }


  @override
  bool shouldRepaint(ChristmasLightsPainter oldDelegate) => true;
}

// HomeDrawer class
class HomeDrawer extends StatelessWidget {
  final String appVersion;
  final VoidCallback onNavigateToSports;
  final VoidCallback onNavigateToReels;
  final VoidCallback onNavigateToProfile;
  final VoidCallback onNavigateToNotifications;

  const HomeDrawer({
    super.key,
    required this.appVersion,
    required this.onNavigateToSports,
    required this.onNavigateToReels,
    required this.onNavigateToProfile,
    required this.onNavigateToNotifications,
  });

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    final user = authProvider.user;
    final userName = user?['name'] ?? 'User';
    final userEmail = user?['email'] ?? '';
    final profileImage = user?['profile_image_url'] ?? '';

    return Drawer(
      width: MediaQuery.of(context).size.width * 0.85,
      backgroundColor: isDark ? Colors.grey.shade900 : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(
          right: Radius.circular(20),
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.only(top: 60, left: 20, right: 20, bottom: 20),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade800 : Colors.grey.shade50,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundImage: profileImage.isNotEmpty 
                      ? NetworkImage(profileImage) 
                      : const AssetImage('assets/images/default_avatar.png') as ImageProvider,
                  onBackgroundImageError: (_, __) {},
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        userEmail,
                        style: TextStyle(
                          fontSize: 14,
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 20),
              children: [
                _DrawerItem(
                  icon: Icons.sports_soccer,
                  title: 'Sports',
                  subtitle: 'Live scores & updates',
                  onTap: () {
                    Navigator.pop(context);
                    onNavigateToSports();
                  },
                  isDark: isDark,
                  color: Colors.green,
                ),
                _DrawerItem(
                  icon: Icons.play_circle_filled,
                  title: 'Scrolls',
                  subtitle: 'Short videos',
                  onTap: () {
                    Navigator.pop(context);
                    onNavigateToReels();
                  },
                  isDark: isDark,
                  color: Colors.purple,
                ),
                _DrawerItem(
                  icon: Icons.person,
                  title: 'Profile',
                  subtitle: 'View your profile',
                  onTap: () {
                    Navigator.pop(context);
                    onNavigateToProfile();
                  },
                  isDark: isDark,
                  color: Colors.blue,
                ),
                _DrawerItem(
                  icon: Icons.verified,
                  title: 'Get Verified',
                  subtitle: 'Apply for verification badge',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const VerificationStatusScreen(),
                      ),
                    );
                  },
                  isDark: isDark,
                  color: Colors.blue,
                ),
                _DrawerItem(
                  icon: Icons.notifications,
                  title: 'Notifications',
                  subtitle: 'Your alerts',
                  onTap: () {
                    Navigator.pop(context);
                    onNavigateToNotifications();
                  },
                  isDark: isDark,
                  color: Colors.orange,
                ),
                _DrawerItem(
                  icon: Icons.search,
                  title: 'Search',
                  subtitle: 'Find people & content',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const SearchScreen(),
                      ),
                    );
                  },
                  isDark: isDark,
                  color: Colors.teal,
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    'Settings',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _DrawerItem(
                  icon: Icons.settings,
                  title: 'Settings',
                  subtitle: 'Appearance & Privacy',
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AppSettingsScreen(),
                      ),
                    );
                  },
                  isDark: isDark,
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade800 : Colors.grey.shade50,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Mash Chat $appVersion',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade600,
                  ),
                ),
                IconButton(
                  icon: Icon(
                    Icons.settings,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AppSettingsScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _DrawerItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required bool isDark,
    Color? color,
  }) {
    final iconColor = color ?? (isDark ? Colors.white : Colors.black87);
    final titleColor = isDark ? Colors.white : Colors.black87;
    final subtitleColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color?.withOpacity(0.1) ?? (isDark ? Colors.grey.shade800 : Colors.grey.shade100),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: iconColor,
                  size: 24,
                ),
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
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: isDark ? Colors.grey.shade500 : Colors.grey.shade400,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// AppDrawer class
class AppDrawer extends StatefulWidget {
  final String appVersion;
  final ApiService apiService;
  
  const AppDrawer({
    super.key, 
    required this.appVersion,
    required this.apiService,
  });

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  int _versionTapCount = 0;
  DateTime? _lastTapTime;

  void _handleVersionTap() {
    final now = DateTime.now();
    
    if (_lastTapTime != null && now.difference(_lastTapTime!).inSeconds > 2) {
      _versionTapCount = 0;
    }
    
    _lastTapTime = now;
    _versionTapCount++;
    
    if (_versionTapCount >= 3) {
      _versionTapCount = 0;
      Navigator.pop(context);
      
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => const InteractionStatsWidget(),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    final user = authProvider.user;
    final userName = user?['name'] ?? 'User';
    final userEmail = user?['email'] ?? '';
    final profileImage = user?['profile_image_url'] ?? '';

    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey.shade900 : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            spreadRadius: 2,
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade800 : Colors.grey.shade50,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundImage: profileImage.isNotEmpty 
                      ? NetworkImage(profileImage) 
                      : const AssetImage('assets/images/default_avatar.png') as ImageProvider,
                  onBackgroundImageError: (_, __) {},
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        userName,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        userEmail,
                        style: TextStyle(
                          fontSize: 14,
                          color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.schedule),
                  title: const Text('Scheduled Posts'),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ScheduledPostsScreen(
                          apiService: widget.apiService,
                        ),
                      ),
                    );
                  },
                ),
                _buildDrawerItem(
                  icon: Icons.person_outline,
                  title: 'My Profile',
                  subtitle: 'View and edit your profile',
                  onTap: () {
                    Navigator.pop(context);
                    final authProvider = Provider.of<AuthProvider>(context, listen: false);
                    final currentUserId = authProvider.user?['id']?.toString();
                    
                    if (currentUserId != null) {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => ProfileScreen(userId: currentUserId),
                        ),
                      );
                    }
                  },
                  isDark: isDark,
                ),
                _buildDrawerItem(
                  icon: themeProvider.isDarkMode ? Icons.light_mode : Icons.dark_mode,
                  title: themeProvider.isDarkMode ? 'Light Mode' : 'Dark Mode',
                  subtitle: themeProvider.isDarkMode ? 'Switch to light theme' : 'Switch to dark theme',
                  onTap: () {
                    themeProvider.toggleTheme();
                    Navigator.pop(context);
                  },
                  isDark: isDark,
                ),
                _buildDrawerItem(
                  icon: Icons.system_update,
                  title: 'Check for Updates',
                  subtitle: 'Get the latest version',
                  onTap: () {
                    Navigator.pop(context);
                    AppUpdateService.checkForUpdate(context, forceCheck: true);
                  },
                  isDark: isDark,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Divider(
                    color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                    height: 1,
                  ),
                ),
                _buildDrawerItem(
                  icon: Icons.logout,
                  title: 'Logout',
                  subtitle: 'Sign out of your account',
                  onTap: () {
                    Navigator.pop(context);
                    _showLogoutConfirmation(context, authProvider);
                  },
                  isDark: isDark,
                  isDestructive: true,
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: _handleVersionTap,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade800 : Colors.grey.shade50,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Mash Chat',
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.appVersion,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.grey.shade500 : Colors.grey.shade500,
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

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required bool isDark,
    bool isDestructive = false,
  }) {
    final color = isDestructive 
        ? Colors.red 
        : (isDark ? Colors.white : Colors.black87);
    
    final subtitleColor = isDestructive
        ? Colors.red.shade300
        : (isDark ? Colors.grey.shade400 : Colors.grey.shade600);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDestructive 
                      ? Colors.red.withOpacity(0.1)
                      : (isDark ? Colors.grey.shade800 : Colors.grey.shade100),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 20,
                ),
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
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: isDestructive 
                    ? Colors.red.shade300
                    : (isDark ? Colors.grey.shade500 : Colors.grey.shade400),
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLogoutConfirmation(BuildContext context, AuthProvider authProvider) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              authProvider.logout(context);
            },
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}


