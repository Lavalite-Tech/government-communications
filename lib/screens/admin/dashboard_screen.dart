//lib/screens/admin/dashboard.dart

import 'package:flutter/material.dart';
import 'deleted_users_screen.dart';
import 'login_screen.dart';
import '../../services/admin_auth_service.dart';
import '../../services/admin_api_service.dart';
import 'notifications_management_screen.dart';
import 'users_screen.dart';
import 'posts_screen.dart';
import 'reports_screen.dart';
import 'analytics_screen.dart';
import 'settings_screen.dart';
import 'testing_screen.dart';
import 'verification_review_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  bool _isSidebarCollapsed = false;
  final AdminAuthService _authService = AdminAuthService();
  final AdminApiService _apiService = AdminApiService();
  
  Map<String, dynamic>? _stats;
  bool _isLoadingStats = true;

  @override
  void initState() {
    super.initState();
    _loadDashboardStats();
  }

  Future<void> _loadDashboardStats() async {
    try {
      setState(() => _isLoadingStats = true);
      final stats = await _apiService.getDashboardStats();
      setState(() {
        _stats = stats['data'];
        _isLoadingStats = false;
      });
    } catch (e) {
      print('Error loading stats: $e');
      setState(() => _isLoadingStats = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;
    final isTablet = screenWidth >= 768 && screenWidth < 1024;

    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      drawer: isMobile ? _buildSidebar(isMobile: true) : null,
      body: SafeArea(
        child: Row(
          children: [
            // DESKTOP/TABLET SIDEBAR
            if (!isMobile)
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: _isSidebarCollapsed ? 80 : (isTablet ? 230 : 270),
                child: _buildSidebar(isMobile: false),
              ),

            // MAIN CONTENT
            Expanded(
              child: Column(
                children: [
                  _buildTopBar(isMobile),
                  Expanded(
                    child: Container(
                      color: const Color(0xFF121212),
                      child: _getSelectedScreen(),
                    ),
                  )
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // TOP BAR
  Widget _buildTopBar(bool isMobile) {
    return Container(
      height: 70,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        border: Border(
          bottom: BorderSide(
            color: Colors.white.withOpacity(0.08),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () {
              if (isMobile) {
                Scaffold.of(context).openDrawer();
              } else {
                setState(() {
                  _isSidebarCollapsed = !_isSidebarCollapsed;
                });
              }
            },
            icon: Icon(
              isMobile
                  ? Icons.menu
                  : (_isSidebarCollapsed ? Icons.menu_open : Icons.menu),
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 20),
          Text(
            _getScreenTitle(),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          IconButton(
            onPressed: _loadDashboardStats,
            icon: const Icon(Icons.refresh, color: Colors.white),
          ),
          const SizedBox(width: 10),
          CircleAvatar(
            radius: 18,
            backgroundColor: Colors.pinkAccent,
            child: const Text("A", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // SIDEBAR
  Widget _buildSidebar({required bool isMobile}) {
    final isCollapsed = _isSidebarCollapsed && !isMobile;

    return Container(
      color: const Color(0xFF1A1A1A),
      child: Column(
        children: [
          const SizedBox(height: 20),
          if (!isCollapsed)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _logo(),
                const SizedBox(width: 10),
                const Text(
                  "Admin Panel",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                )
              ],
            )
          else
            _logo(),
          const SizedBox(height: 30),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _menuItem(Icons.dashboard_outlined, "Overview", 0, isCollapsed),
                  _menuItem(Icons.people_outline, "Users", 1, isCollapsed),
                  _menuItem(Icons.post_add_outlined, "Posts", 2, isCollapsed),
                  _menuItem(Icons.report_outlined, "Reports", 3, isCollapsed),
                  _menuItem(Icons.analytics_outlined, "Analytics", 4, isCollapsed),
                  _menuItem(Icons.settings_outlined, "Settings", 5, isCollapsed),
                  _menuItem(Icons.delete_outline, "Deleted Users", 6, isCollapsed),
                  _menuItem(Icons.verified_user, "Verification", 7, isCollapsed),
                  _menuItem(Icons.settings_applications, "Testing", 8, isCollapsed),
                  _menuItem(Icons.notifications, "Notifications", 9, isCollapsed),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: _buildLogout(isCollapsed),
          ),
        ],
      ),
    );
  }

  Widget _logo() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE91E63), Color(0xFFAB47BC)],
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.shield, color: Colors.white),
    );
  }

  Widget _menuItem(IconData icon, String title, int index, bool collapsed) {
    final isSelected = _selectedIndex == index;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedIndex = index;
        });
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        padding: EdgeInsets.symmetric(
          vertical: 16,
          horizontal: collapsed ? 0 : 20,
        ),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  colors: [Color(0xFFE91E63), Color(0xFFAB47BC)])
              : null,
          borderRadius: BorderRadius.circular(12),
        ),
        child: collapsed
            ? Center(
                child: Icon(icon,
                    color: isSelected ? Colors.white : Colors.grey))
            : Row(
                children: [
                  Icon(icon,
                      color: isSelected ? Colors.white : Colors.grey, size: 24),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      title,
                      style: TextStyle(
                        color: isSelected ? Colors.white : Colors.grey,
                        fontSize: 16,
                      ),
                    ),
                  )
                ],
              ),
      ),
    );
  }

  Widget _buildLogout(bool collapsed) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: const Color(0xFFE91E63).withOpacity(0.5)),
      ),
      child: collapsed
          ? IconButton(
              icon: const Icon(Icons.logout, color: Color(0xFFE91E63)),
              onPressed: _handleLogout,
            )
          : TextButton.icon(
              onPressed: _handleLogout,
              icon: const Icon(Icons.logout, color: Color(0xFFE91E63)),
              label: const Text("Logout",
                  style: TextStyle(color: Color(0xFFE91E63))),
            ),
    );
  }

  void _handleLogout() async {
    await _authService.logout();
    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  Widget _getSelectedScreen() {
    switch (_selectedIndex) {
      case 0:
        return _buildOverviewScreen();
      case 1:
        return const UsersScreen();
      case 2:
        return const PostsScreen();
      case 3:
        return const ReportsScreen();
      case 4:
        return const AnalyticsScreen();
      case 5:
        return const SettingsScreen();
        case 6:
        return const DeletedUsersScreen();
        case 7:
        return const VerificationReviewScreen();
        case 8:
        return const TestingScreen();
        case 9:
        return const NotificationsManagementScreen();
      default:
        return _buildOverviewScreen();
    }
  }

  // OVERVIEW SCREEN WITH STATS
  Widget _buildOverviewScreen() {
    if (_isLoadingStats) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFE91E63)),
      );
    }

    if (_stats == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 48),
            const SizedBox(height: 16),
            const Text(
              'Failed to load statistics',
              style: TextStyle(color: Colors.white70, fontSize: 16),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadDashboardStats,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE91E63),
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Stats Cards
          GridView.count(
            crossAxisCount: MediaQuery.of(context).size.width > 768 ? 4 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            childAspectRatio: 1.5,
            children: [
              _buildStatCard(
                'Total Users',
                _stats!['total_users']?.toString() ?? '0',
                Icons.people,
                const Color(0xFF4CAF50),
              ),
              _buildStatCard(
                'Total Posts',
                _stats!['total_posts']?.toString() ?? '0',
                Icons.post_add,
                const Color(0xFF2196F3),
              ),
              _buildStatCard(
                'Active Users',
                _stats!['active_users']?.toString() ?? '0',
                Icons.person_outline,
                const Color(0xFFFF9800),
              ),
              _buildStatCard(
                'Reports',
                _stats!['total_reports']?.toString() ?? '0',
                Icons.report,
                const Color(0xFFF44336),
              ),
            ],
          ),
          const SizedBox(height: 32),
          
          // Recent Activity
          _buildSectionHeader('Recent Activity'),
          const SizedBox(height: 16),
          _buildActivityList(),
        ],
      ),
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
            ],
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _buildActivityList() {
  final recentUsers = _stats!['recent_users'] as List? ?? [];
  
  if (recentUsers.isEmpty) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Center(
        child: Text(
          'No recent activity',
          style: TextStyle(color: Colors.white70),
        ),
      ),
    );
  }

  return Container(
    decoration: BoxDecoration(
      color: const Color(0xFF1A1A1A),
      borderRadius: BorderRadius.circular(16),
    ),
    child: ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: recentUsers.length,
      separatorBuilder: (_, __) => Divider(
        color: Colors.white.withOpacity(0.08),
        height: 1,
      ),
      itemBuilder: (context, index) {
        final user = recentUsers[index];
        
        // Safe method to get initial
        String getInitial(String? name) {
          if (name == null || name.isEmpty) return 'U';
          try {
            return name[0].toUpperCase();
          } catch (e) {
            return 'U';
          }
        }

        return ListTile(
          leading: CircleAvatar(
            backgroundImage: user['profile_image'] != null
                ? NetworkImage(
                    'https://mash.lethuhambo.co.za/storage/${user['profile_image']}')
                : null,
            child: user['profile_image'] == null
                ? Text(getInitial(user['name']?.toString()))  // FIXED: Safe access
                : null,
          ),
          title: Text(
            user['name']?.toString() ?? 'Unknown',  // FIXED: Safe access
            style: const TextStyle(color: Colors.white),
          ),
          subtitle: Text(
            user['email']?.toString() ?? '',  // FIXED: Safe access
            style: const TextStyle(color: Colors.white70),
          ),
          trailing: Text(
            'Joined',
            style: TextStyle(
              color: Colors.green.shade300,
              fontSize: 12,
            ),
          ),
        );
      },
    ),
  );
}

  String _getScreenTitle() {
  final titles = [
    "Overview",
    "Users",
    "Posts", 
    "Reports",
    "Analytics",
    "Settings",
    "Deleted Users",
    "Verification",
    "Testing"
    "Notifications"
  ];
  
  if (_selectedIndex >= 0 && _selectedIndex < titles.length) {
    return titles[_selectedIndex];
  } else {
    return "Dashboard"; // Fallback title
  }
}
}