// lib/screens/admin/notifications_management_screen.dart

import 'package:flutter/material.dart';
import '../../services/admin_api_service.dart';
import 'broadcast_notification_screen.dart';

class NotificationsManagementScreen extends StatefulWidget {
  const NotificationsManagementScreen({Key? key}) : super(key: key);

  @override
  State<NotificationsManagementScreen> createState() => _NotificationsManagementScreenState();
}

class _NotificationsManagementScreenState extends State<NotificationsManagementScreen>
    with SingleTickerProviderStateMixin {
  final AdminApiService _apiService = AdminApiService();
  late TabController _tabController;

  List<Map<String, dynamic>> _broadcasts = [];
  List<Map<String, dynamic>> _directMessages = [];
  bool _isLoadingBroadcasts = true;
  bool _isLoadingDirectMessages = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadBroadcasts();
    _loadDirectMessages();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadBroadcasts() async {
    setState(() => _isLoadingBroadcasts = true);
    try {
      final result = await _apiService.getAllBroadcasts();
      if (mounted) {
        setState(() {
          _broadcasts = List<Map<String, dynamic>>.from(result['data']['data'] ?? []);
          _isLoadingBroadcasts = false;
        });
      }
    } catch (e) {
      print('Error loading broadcasts: $e');
      if (mounted) {
        setState(() => _isLoadingBroadcasts = false);
      }
    }
  }

  Future<void> _loadDirectMessages() async {
    setState(() => _isLoadingDirectMessages = true);
    try {
      final result = await _apiService.getAllDirectMessages();
      if (mounted) {
        setState(() {
          _directMessages = List<Map<String, dynamic>>.from(result['data']['data'] ?? []);
          _isLoadingDirectMessages = false;
        });
      }
    } catch (e) {
      print('Error loading direct messages: $e');
      if (mounted) {
        setState(() => _isLoadingDirectMessages = false);
      }
    }
  }

  Future<void> _toggleActive(String notificationId, bool currentStatus) async {
    try {
      await _apiService.toggleNotificationActive(notificationId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(currentStatus ? 'Notification deactivated' : 'Notification activated'),
          backgroundColor: Colors.green,
        ),
      );
      _loadBroadcasts();
      _loadDirectMessages();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to toggle status: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _deleteNotification(String notificationId, String type) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Delete Notification', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Are you sure you want to delete this notification?',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _apiService.deleteNotification(notificationId);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Notification deleted'),
            backgroundColor: Colors.green,
          ),
        );
        if (type == 'broadcast') {
          _loadBroadcasts();
        } else {
          _loadDirectMessages();
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1A1A1A),
        title: const Text('Admin Notifications'),
        elevation: 0,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFFE91E63),
          labelColor: const Color(0xFFE91E63),
          unselectedLabelColor: Colors.white70,
          tabs: [
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.campaign, size: 20),
                  const SizedBox(width: 8),
                  const Text('Broadcasts'),
                ],
              ),
            ),
            Tab(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.message, size: 20),
                  const SizedBox(width: 8),
                  const Text('Direct Messages'),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const BroadcastNotificationScreen(),
            ),
          );
          if (result == true) {
            _loadBroadcasts();
          }
        },
        backgroundColor: const Color(0xFFE91E63),
        icon: const Icon(Icons.add),
        label: const Text('New Broadcast'),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildBroadcastsTab(),
          _buildDirectMessagesTab(),
        ],
      ),
    );
  }

  Widget _buildBroadcastsTab() {
    if (_isLoadingBroadcasts) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFE91E63)),
      );
    }

    if (_broadcasts.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.campaign_outlined,
              size: 64,
              color: Colors.white.withOpacity(0.3),
            ),
            const SizedBox(height: 16),
            Text(
              'No broadcast notifications',
              style: TextStyle(
                color: Colors.white.withOpacity(0.5),
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const BroadcastNotificationScreen(),
                  ),
                );
                if (result == true) {
                  _loadBroadcasts();
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('Create Broadcast'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE91E63),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadBroadcasts,
      color: const Color(0xFFE91E63),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _broadcasts.length,
        itemBuilder: (context, index) {
          final broadcast = _broadcasts[index];
          return _buildNotificationCard(
            notification: broadcast,
            type: 'broadcast',
          );
        },
      ),
    );
  }

  Widget _buildDirectMessagesTab() {
    if (_isLoadingDirectMessages) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFE91E63)),
      );
    }

    if (_directMessages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.message_outlined,
              size: 64,
              color: Colors.white.withOpacity(0.3),
            ),
            const SizedBox(height: 16),
            Text(
              'No direct messages sent',
              style: TextStyle(
                color: Colors.white.withOpacity(0.5),
                fontSize: 16,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadDirectMessages,
      color: const Color(0xFFE91E63),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _directMessages.length,
        itemBuilder: (context, index) {
          final message = _directMessages[index];
          return _buildNotificationCard(
            notification: message,
            type: 'direct',
          );
        },
      ),
    );
  }

  Widget _buildNotificationCard({
    required Map<String, dynamic> notification,
    required String type,
  }) {
    final isActive = notification['is_active'] ?? false;
    final priority = notification['priority'] ?? 'normal';
    final title = notification['title'] ?? '';
    final message = notification['message'] ?? '';
    final createdAt = DateTime.parse(notification['created_at']);
    final readsCount = notification['reads_count'] ?? 0;
    
    Color priorityColor;
    switch (priority) {
      case 'urgent':
        priorityColor = Colors.red;
        break;
      case 'high':
        priorityColor = Colors.orange;
        break;
      case 'low':
        priorityColor = Colors.grey;
        break;
      default:
        priorityColor = Colors.blue;
    }

    return Card(
      color: const Color(0xFF1A1A1A),
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isActive ? priorityColor.withOpacity(0.3) : Colors.grey.withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                // Priority indicator
                Container(
                  width: 4,
                  height: 40,
                  decoration: BoxDecoration(
                    color: priorityColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 12),
                
                // Title and status
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isActive 
                                  ? Colors.green.withOpacity(0.2)
                                  : Colors.grey.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isActive ? 'ACTIVE' : 'INACTIVE',
                              style: TextStyle(
                                color: isActive ? Colors.green : Colors.grey,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: priorityColor.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              priority.toUpperCase(),
                              style: TextStyle(
                                color: priorityColor,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (type == 'broadcast')
                            Row(
                              children: [
                                Icon(Icons.visibility, size: 12, color: Colors.white54),
                                const SizedBox(width: 4),
                                Text(
                                  '$readsCount views',
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          if (type == 'direct' && notification['target_user'] != null)
                            Row(
                              children: [
                                Icon(Icons.person, size: 12, color: Colors.white54),
                                const SizedBox(width: 4),
                                Text(
                                  notification['target_user']['name'] ?? 'User',
                                  style: const TextStyle(
                                    color: Colors.white54,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Message
            Text(
              message,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 14,
                height: 1.4,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),

            const SizedBox(height: 12),

            // Footer
            Row(
              children: [
                Icon(
                  Icons.access_time,
                  size: 14,
                  color: Colors.white54,
                ),
                const SizedBox(width: 4),
                Text(
                  _formatDate(createdAt),
                  style: const TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                  ),
                ),
                const Spacer(),
                
                // Actions
                IconButton(
                  icon: Icon(
                    isActive ? Icons.visibility_off : Icons.visibility,
                    color: const Color(0xFFE91E63),
                    size: 20,
                  ),
                  onPressed: () => _toggleActive(
                    notification['id'].toString(),
                    isActive,
                  ),
                  tooltip: isActive ? 'Deactivate' : 'Activate',
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: Colors.red,
                    size: 20,
                  ),
                  onPressed: () => _deleteNotification(
                    notification['id'].toString(),
                    type,
                  ),
                  tooltip: 'Delete',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inDays < 1) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }
}