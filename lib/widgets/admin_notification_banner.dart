// lib/widgets/admin_notification_banner.dart

import 'package:flutter/material.dart';
import '../models/admin_notification_model.dart';
import '../services/admin_notification_service.dart';

class AdminNotificationBanner extends StatefulWidget {
  final AdminNotificationModel notification;
  final VoidCallback onDismissed;

  const AdminNotificationBanner({
    Key? key,
    required this.notification,
    required this.onDismissed,
  }) : super(key: key);

  @override
  State<AdminNotificationBanner> createState() => _AdminNotificationBannerState();
}

class _AdminNotificationBannerState extends State<AdminNotificationBanner> 
    with SingleTickerProviderStateMixin {
  final AdminNotificationService _notificationService = AdminNotificationService();
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeIn,
    );
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _dismissNotification() async {
    if (_isDismissing) return;

    setState(() => _isDismissing = true);

    // Animate out
    await _animationController.reverse();

    // Dismiss on server
    final success = await _notificationService.dismissNotification(
      widget.notification.id,
    );

    if (success) {
      widget.onDismissed();
    } else {
      // Animate back in if failed
      if (mounted) {
        await _animationController.forward();
        setState(() => _isDismissing = false);
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to dismiss notification'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final priorityColor = widget.notification.getPriorityColor();

    return FadeTransition(
      opacity: _fadeAnimation,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              priorityColor.withOpacity(0.15),
              priorityColor.withOpacity(0.05),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: priorityColor.withOpacity(0.3),
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: priorityColor.withOpacity(0.2),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: widget.notification.actionUrl != null
                ? () {
                    // Handle action URL navigation
                    print('Navigate to: ${widget.notification.actionUrl}');
                  }
                : null,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header
                  Row(
                    children: [
                      // Priority icon
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: priorityColor.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          widget.notification.getPriorityIcon(),
                          color: priorityColor,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      
                      // Title
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.notification.title,
                              style: TextStyle(
                                color: isDark ? Colors.white : Colors.black87,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.notification.type == 'broadcast' 
                                  ? 'System Announcement' 
                                  : 'Direct Message',
                              style: TextStyle(
                                color: priorityColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      
                      // Dismiss button
                      if (widget.notification.isDismissible)
                        IconButton(
                          icon: Icon(
                            Icons.close,
                            color: isDark ? Colors.white70 : Colors.black54,
                            size: 20,
                          ),
                          onPressed: _isDismissing ? null : _dismissNotification,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                    ],
                  ),
                  
                  const SizedBox(height: 12),
                  
                  // Message
                  Text(
                    widget.notification.message,
                    style: TextStyle(
                      color: isDark ? Colors.white70 : Colors.black87,
                      fontSize: 14,
                      height: 1.4,
                    ),
                  ),
                  
                  // Action button
                  if (widget.notification.actionText != null &&
                      widget.notification.actionUrl != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: ElevatedButton.icon(
                        onPressed: () {
                          // Handle action
                          print('Action: ${widget.notification.actionUrl}');
                        },
                        icon: const Icon(Icons.arrow_forward, size: 16),
                        label: Text(widget.notification.actionText!),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: priorityColor,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ),
                  
                  // Timestamp and expiry
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 12,
                          color: isDark ? Colors.white54 : Colors.black45,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _formatTimestamp(widget.notification.createdAt),
                          style: TextStyle(
                            color: isDark ? Colors.white54 : Colors.black45,
                            fontSize: 11,
                          ),
                        ),
                        if (widget.notification.expiresAt != null) ...[
                          const SizedBox(width: 12),
                          Icon(
                            Icons.schedule,
                            size: 12,
                            color: Colors.orange,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Expires ${_formatTimestamp(widget.notification.expiresAt!)}',
                            style: const TextStyle(
                              color: Colors.orange,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _formatTimestamp(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inDays < 1) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
    }
  }
}