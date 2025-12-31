// widgets/profile_header.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../services/notification_service.dart';
import '../screens/chat_list_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/trending_hashtags_screen.dart';
import '../utils/image_helper.dart'; // ADD THIS IMPORT

class ProfileHeader extends StatefulWidget {
  final UserModel user;
  final VoidCallback? onAddStory;

  const ProfileHeader({
    super.key, 
    required this.user,
    this.onAddStory,
  });

  @override
  State<ProfileHeader> createState() => _ProfileHeaderState();
}

class _ProfileHeaderState extends State<ProfileHeader> with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    )..repeat(reverse: true);
    
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _navigateToNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const NotificationsScreen(),
      ),
    );
  }

  void _navigateToTrendingHashtags() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const TrendingHashtagsScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    
    // Get and format the profile image URL properly
    final profileImagePath = auth.user?['profile_image_url'] ?? 
                            auth.user?['profile_image'] ?? 
                            widget.user.profileImage;
    final formattedProfileImage = ImageHelper.getProfileImageUrl(
      profileImagePath?.toString()
    );
    
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          // Profile Image with Story Add Button
          GestureDetector(
            onTap: widget.onAddStory,
            child: Stack(
              children: [
                _buildProfileAvatar(formattedProfileImage),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        width: 2,
                      ),
                    ),
                    child: const Icon(
                      Icons.add,
                      color: Colors.white,
                      size: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          
          // User Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => ProfileScreen(
                          userId: auth.user?['id'].toString() ?? '1',
                        ),
                      ),
                    );
                  },
                  child: Text(
                    auth.user?['name'] ?? widget.user.name,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                // Text(
                //   auth.user?['username'] ?? auth.user?['email'] ?? widget.user.username,
                //   style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                //     color: Colors.grey[600],
                //   ),
                // ),
              ],
            ),
          ),
          
          // Trending Hashtags Button
          IconButton(
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  Icons.tag,
                  size: 24,
                  color: Theme.of(context).colorScheme.primary,
                ),
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.red.shade500,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            onPressed: _navigateToTrendingHashtags,
            tooltip: 'Trending Hashtags',
          ),
          
          // Notification Bell with Badge and Animation
          Consumer<NotificationService>(
            builder: (context, notificationService, _) {
              final hasUnread = notificationService.unreadCount > 0;
              
              return IconButton(
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    hasUnread
                        ? AnimatedBuilder(
                            animation: _scaleAnimation,
                            builder: (context, child) {
                              return Transform.scale(
                                scale: _scaleAnimation.value,
                                child: Icon(
                                  Icons.notifications,
                                  size: 24,
                                  color: Colors.orange.shade600,
                                ),
                              );
                            },
                          )
                        : const Icon(Icons.notifications_outlined, size: 24),
                    if (hasUnread)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: Colors.red.shade600,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context).scaffoldBackgroundColor,
                              width: 2,
                            ),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 18,
                            minHeight: 18,
                          ),
                          child: Text(
                            notificationService.unreadCount > 99
                                ? '99+'
                                : notificationService.unreadCount.toString(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
                onPressed: _navigateToNotifications,
                tooltip: 'Notifications',
              );
            },
          ),
          
          // Messages Icon
          IconButton(
            icon: const Icon(Icons.message_outlined),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const ChatListScreen(),
                ),
              );
            },
            tooltip: 'Messages',
          ),
        ],
      ),
    );
  }

  Widget _buildProfileAvatar(String imageUrl) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.transparent,
        border: Border.all(
          color: Colors.grey.shade300,
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: _buildProfileImage(imageUrl),
      ),
    );
  }

  Widget _buildProfileImage(String imageUrl) {
    // Now we can trust the URL since it's been formatted by ImageHelper
    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Container(
          color: Colors.grey.shade200,
          child: Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                value: loadingProgress.expectedTotalBytes != null
                    ? loadingProgress.cumulativeBytesLoaded /
                        loadingProgress.expectedTotalBytes!
                    : null,
                color: Colors.grey.shade400,
              ),
            ),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        print('❌ Error loading profile image in header: $error');
        print('❌ Image URL: $imageUrl');
        return _buildFallbackAvatar();
      },
    );
  }

  Widget _buildFallbackAvatar() {
    return Container(
      color: Colors.grey.shade300,
      child: Center(
        child: Icon(
          Icons.person,
          size: 24,
          color: Colors.grey.shade600,
        ),
      ),
    );
  }
}