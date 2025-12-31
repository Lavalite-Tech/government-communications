import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../services/notification_service.dart';
import '../models/notification_model.dart';
import '../services/api_service.dart';
import 'package:flutter/cupertino.dart';
import '../widgets/post_detail_bottom_sheet.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({Key? key}) : super(key: key);

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with WidgetsBindingObserver {
  final ScrollController _scrollController = ScrollController();
  bool _isFirstLoad = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeNotifications();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Refresh when app comes to foreground
    if (state == AppLifecycleState.resumed) {
      _refreshNotifications();
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= 
        _scrollController.position.maxScrollExtent - 200) {
      final notificationService = Provider.of<NotificationService>(
        context, 
        listen: false,
      );
      if (!notificationService.isLoading && notificationService.hasMore) {
        notificationService.loadNotifications();
      }
    }
  }

  Future<void> _initializeNotifications() async {
    final notificationService = Provider.of<NotificationService>(
      context,
      listen: false,
    );
    
    if (!notificationService.isInitialized) {
      await notificationService.initialize();
    } else {
      await _refreshNotifications();
    }
    
    setState(() {
      _isFirstLoad = false;
    });
  }

  Future<void> _refreshNotifications() async {
    final notificationService = Provider.of<NotificationService>(
      context,
      listen: false,
    );
    await notificationService.loadNotifications(refresh: true);
  }

  Future<void> _handleNotificationTap(NotificationModel notification) async {
    final notificationService = Provider.of<NotificationService>(
      context,
      listen: false,
    );

    // Mark as read immediately with visual feedback
    if (notification.isUnread) {
      // Optimistically update UI
      final index = notificationService.notifications.indexWhere((n) => n.id == notification.id);
      if (index != -1) {
        // Create a temporary updated notification for immediate UI feedback
        final updatedNotification = notification.copyWith(readAt: DateTime.now());
        
        // Replace in the list temporarily
        notificationService.notifications[index] = updatedNotification;
        notificationService.notifyListeners();
      }
      
      // Then call the API
      final success = await notificationService.markAsRead(notification.id);
      
      if (!success && mounted) {
        // Revert if failed
        final index = notificationService.notifications.indexWhere((n) => n.id == notification.id);
        if (index != -1) {
          notificationService.notifications[index] = notification;
          notificationService.notifyListeners();
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to mark notification as read'),
              backgroundColor: Colors.red.shade600,
            ),
          );
        }
      }
    }

    // Navigate based on notification type
    if (mounted) {
      await _navigateToNotificationDestination(notification);
    }
  }

  Future<void> _navigateToNotificationDestination(
    NotificationModel notification,
  ) async {
    switch (notification.type) {
      case 'comment':
      case 'reply':
      case 'mention':
      case 'like':
        // Navigate to post
        if (notification.postId != null) {
          await _showPostDetail(notification.postId!);
        }
        break;

      case 'follow':
        // Navigate to user profile
        final followerId = notification.data?['follower_id']?.toString();
        if (followerId != null) {
          // Navigate to profile screen
          // Navigator.push(context, MaterialPageRoute(...));
        }
        break;

      case 'message':
        // Navigate to conversation
        final conversationId = notification.conversationId;
        if (conversationId != null) {
          // Navigate to chat screen
          // Navigator.push(context, MaterialPageRoute(...));
        }
        break;

      default:
        print('Unknown notification type: ${notification.type}');
    }
  }

  Future<void> _showPostDetail(String postId) async {
    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      final result = await apiService.getPost(postId);

      if (result['status'] == 'success' && mounted) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (context) => PostDetailBottomSheet(
            postData: result['data'],
          ),
        );
      }
    } catch (e) {
      print('Error loading post: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load post: $e'),
            backgroundColor: Colors.red.shade600,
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
      backgroundColor: isDark ? Colors.black : Colors.white,
      appBar: AppBar(
        backgroundColor: isDark ? Colors.black : Colors.white,
        elevation: 0,
        title: Text(
          'Notifications',
          style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        actions: [
          Consumer<NotificationService>(
            builder: (context, notificationService, _) {
              if (notificationService.unreadCount > 0) {
                return TextButton.icon(
                  onPressed: () async {
                    final success = await notificationService.markAllAsRead();
                    if (success && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('All notifications marked as read'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    } else if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Failed to mark all as read'),
                          backgroundColor: Colors.red.shade600,
                        ),
                      );
                    }
                  },
                  icon: Icon(
                    Icons.done_all,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  label: Text(
                    'Mark all read',
                    style: TextStyle(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );
              }
              return const SizedBox.shrink();
            },
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Icon(Icons.refresh, color: theme.colorScheme.primary),
            onPressed: _refreshNotifications,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshNotifications,
        child: Consumer<NotificationService>(
          builder: (context, notificationService, _) {
            if (_isFirstLoad && notificationService.isLoading) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            // Filter out message notifications
            final filteredNotifications = notificationService.notifications
                .where((notification) => notification.type != 'message')
                .toList();

            if (filteredNotifications.isEmpty) {
              return _buildEmptyState(theme, isDark);
            }

            return ListView.separated(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(vertical: 0),
              itemCount: filteredNotifications.length + 
                  (notificationService.hasMore ? 1 : 0),
              separatorBuilder: (context, index) => Divider(
                height: 1,
                thickness: 1,
                color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
              ),
              itemBuilder: (context, index) {
                if (index == filteredNotifications.length) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    ),
                  );
                }

                final notification = filteredNotifications[index];
                return _buildNotificationItem(
                  notification,
                  theme,
                  isDark,
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, bool isDark) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.notifications_none,
            size: 80,
            color: isDark ? Colors.grey.shade700 : Colors.grey.shade400,
          ),
          const SizedBox(height: 16),
          Text(
            'No notifications yet',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'When you get notifications, they\'ll show up here',
            style: TextStyle(
              fontSize: 14,
              color: isDark ? Colors.grey.shade600 : Colors.grey.shade500,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _refreshNotifications,
            icon: Icon(Icons.refresh),
            label: Text('Refresh'),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationItem(
    NotificationModel notification,
    ThemeData theme,
    bool isDark,
  ) {
    return Dismissible(
      key: Key(notification.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red,
        child: const Icon(
          Icons.delete,
          color: Colors.white,
          size: 28,
        ),
      ),
      onDismissed: (direction) async {
        final notificationService = Provider.of<NotificationService>(
          context,
          listen: false,
        );
        
        // Store the notification for potential undo
        final dismissedNotification = notification;
        
        await notificationService.deleteNotification(notification.id);
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Notification deleted'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () {
                  // Reload notifications to restore
                  notificationService.loadNotifications(refresh: true);
                },
              ),
            ),
          );
        }
      },
      child: InkWell(
        onTap: () => _handleNotificationTap(notification),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: notification.isUnread
              ? (isDark ? Colors.blue.shade900.withOpacity(0.15) : Colors.blue.shade50.withOpacity(0.5))
              : Colors.transparent,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildNotificationIcon(notification, isDark),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: notification.isUnread
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        if (notification.isUnread)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(left: 8),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade600,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.message,
                      style: TextStyle(
                        fontSize: 14,
                        color: isDark
                            ? Colors.grey.shade400
                            : Colors.grey.shade700,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      timeago.format(notification.sentAt),
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? Colors.grey.shade600
                            : Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationIcon(NotificationModel notification, bool isDark) {
    IconData iconData;
    Color iconColor;

    switch (notification.type) {
      case 'comment':
        iconData = Icons.comment;
        iconColor = Colors.blue;
        break;
      case 'reply':
        iconData = Icons.reply;
        iconColor = Colors.green;
        break;
      case 'like':
        iconData = Icons.favorite;
        iconColor = Colors.red;
        break;
      case 'mention':
        iconData = Icons.alternate_email;
        iconColor = Colors.purple;
        break;
      case 'follow':
        iconData = Icons.person_add;
        iconColor = Colors.orange;
        break;
      case 'message':
        iconData = Icons.message;
        iconColor = Colors.teal;
        break;
      default:
        iconData = Icons.notifications;
        iconColor = Colors.grey;
    }

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: iconColor.withOpacity(0.1),
        shape: BoxShape.circle,
      ),
      child: Icon(
        iconData,
        color: iconColor,
        size: 22,
      ),
    );
  }
}