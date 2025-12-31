// screens/chat_list_screen.dart
// Updated with professional design: rounded square avatars, removed dividers

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/chat_provider.dart';
import '../providers/auth_provider.dart';
import 'chat_screen.dart';
import 'user_search_screen.dart';
import 'dart:async';

class ChatListScreen extends StatefulWidget {
  const ChatListScreen({super.key});

  @override
  _ChatListScreenState createState() => _ChatListScreenState();
}

class _ChatListScreenState extends State<ChatListScreen> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _onlineStatusTimer;
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadConversations();
      _startOnlineStatusPolling();
    });
  }

  void _startOnlineStatusPolling() {
    _updateAllOnlineStatuses();
    
    _onlineStatusTimer = Timer.periodic(
      const Duration(seconds: 15),
      (timer) {
        if (mounted) {
          _updateAllOnlineStatuses();
        }
      },
    );
  }

  Future<void> _updateAllOnlineStatuses() async {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    
    for (var conversation in chatProvider.conversations) {
      try {
        await chatProvider.checkUserOnlineStatus(conversation.otherUser.id);
      } catch (e) {
        print('Error updating online status for ${conversation.otherUser.name}: $e');
      }
    }
  }

  Future<void> _loadConversations() async {
    await Provider.of<ChatProvider>(context, listen: false).loadConversations();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _onlineStatusTimer?.cancel();
    super.dispose();
  }

  String _getProfileImageUrl(String? profileImage) {
    if (profileImage == null || profileImage.isEmpty) {
      return 'https://lavalite.co.za/workspace/index.php/apps/files_sharing/publicpreview/AoHJkoqYrbC4zQX?file=/&fileId=782&x=1440&y=900&a=true&etag=139a02e8121d8a04c128988378a3f91a';
    }

    if (profileImage.startsWith('http')) {
      return profileImage;
    }

    if (!profileImage.startsWith('http') && !profileImage.contains('unsplash')) {
      return 'https://mash.lethuhambo.co.za/storage/$profileImage';
    }

    return profileImage.isNotEmpty ? profileImage : 'https://lavalite.co.za/workspace/index.php/apps/files_sharing/publicpreview/AoHJkoqYrbC4zQX?file=/&fileId=782&x=1440&y=900&a=true&etag=139a02e8121d8a04c128988378a3f91a';
  }

  String _formatLastMessageTime(DateTime? time) {
    if (time == null) return '';
    
    final now = DateTime.now();
    final difference = now.difference(time);
    
    if (difference.inDays > 7) {
      return '${time.day}/${time.month}/${time.year}';
    } else if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final currentUserId = authProvider.user?['id']?.toString();

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Row(
          children: [
            Image.asset(
              'assets/images/name.png',
              height: 24,
            ),
            const SizedBox(width: 12),
            const Text('Messages'),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search, size: 26),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const UserSearchScreen(),
                ),
              );
            },
            tooltip: 'Search',
          ),
        ],
      ),
      body: Consumer<ChatProvider>(
        builder: (context, chatProvider, child) {
          return RefreshIndicator(
            onRefresh: () async {
              await chatProvider.loadConversations();
              await _updateAllOnlineStatuses();
            },
            child: chatProvider.isLoading
                ? const Center(child: CircularProgressIndicator())
                : chatProvider.conversations.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.message_outlined,
                              size: 80,
                              color: Colors.grey[400],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No messages yet',
                              style: TextStyle(
                                fontSize: 18,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Start a conversation with someone!',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[500],
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: chatProvider.conversations.length,
                        itemBuilder: (context, index) {
                          final conversation = chatProvider.conversations[index];
                          final isUnread = conversation.unreadCount > 0;
                          final isOnline = chatProvider.isUserOnline(conversation.otherUser.id);
                          
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            leading: Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(
                                    _getProfileImageUrl(conversation.otherUser.profileImage),
                                    width: 56,
                                    height: 56,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Container(
                                        width: 56,
                                        height: 56,
                                        decoration: BoxDecoration(
                                          color: Colors.grey[300],
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Icon(
                                          Icons.person,
                                          color: Colors.grey[600],
                                          size: 32,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                                if (isOnline)
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 16,
                                      height: 16,
                                      decoration: BoxDecoration(
                                        color: Colors.green,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Theme.of(context).scaffoldBackgroundColor,
                                          width: 2.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.green.withOpacity(0.4),
                                            blurRadius: 4,
                                            spreadRadius: 1,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            title: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          conversation.otherUser.name,
                                          style: TextStyle(
                                            fontWeight: isUnread
                                                ? FontWeight.bold
                                                : FontWeight.normal,
                                            fontSize: 16,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (isOnline) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.green.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: Colors.green,
                                              width: 0.5,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 6,
                                                height: 6,
                                                decoration: const BoxDecoration(
                                                  color: Colors.green,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              const Text(
                                                'Online',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  color: Colors.green,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (conversation.lastMessage != null)
                                  Text(
                                    _formatLastMessageTime(
                                      conversation.lastMessage!.createdAt,
                                    ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isUnread
                                          ? Theme.of(context).primaryColor
                                          : Colors.grey[600],
                                    ),
                                  ),
                              ],
                            ),
                            subtitle: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    conversation.lastMessage != null
                                        ? conversation.lastMessage!.displayText
                                        : 'Start a conversation',
                                    style: TextStyle(
                                      color: isUnread
                                          ? Colors.black87
                                          : Colors.grey[600],
                                      fontWeight: isUnread
                                          ? FontWeight.w500
                                          : FontWeight.normal,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (conversation.unreadCount > 0)
                                  Container(
                                    margin: const EdgeInsets.only(left: 8),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).primaryColor,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      conversation.unreadCount.toString(),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ChatScreen(
                                    conversation: conversation,
                                  ),
                                ),
                              );
                              
                              if (mounted) {
                                await chatProvider.loadConversations();
                                await _updateAllOnlineStatuses();
                              }
                            },
                          );
                        },
                      ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const UserSearchScreen(),
            ),
          );
        },
        child: const Icon(Icons.search),
        tooltip: 'Search Users',
      ),
    );
  }
}