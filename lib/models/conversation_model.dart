import 'user_model.dart';
import 'message_model.dart';

class Conversation {
  final String id;
  final String user1Id;
  final String user2Id;
  final UserModel otherUser;
  final Message? lastMessage;
  final int unreadCount;
  final List<Message> messages;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool? isOtherUserOnline;
  final DateTime? otherUserLastSeen;

  Conversation({
    required this.id,
    required this.user1Id,
    required this.user2Id,
    required this.otherUser,
    this.lastMessage,
    this.unreadCount = 0,
    this.messages = const [],
    required this.createdAt,
    required this.updatedAt,
    this.isOtherUserOnline,
    this.otherUserLastSeen,
  });

  factory Conversation.fromJson(Map<String, dynamic> json) {
    List<Message> messagesList = [];
    if (json['messages'] != null && json['messages'] is List) {
      messagesList = (json['messages'] as List)
          .map((msg) => Message.fromJson(msg))
          .toList();
    }

    Message? lastMsg;
    if (messagesList.isNotEmpty) {
      lastMsg = messagesList.first;
    } else if (json['last_message'] != null) {
      lastMsg = Message.fromJson(json['last_message']);
    }

    UserModel otherUserModel;
    if (json['other_user'] != null) {
      final otherUserJson = json['other_user'] as Map<String, dynamic>;
      otherUserModel = UserModel.fromJson(otherUserJson);
      
      // Extract online status from other_user if available
      final isOnline = otherUserJson['is_online'] as bool?;
      final lastSeenStr = otherUserJson['last_seen_at'] as String?;
      
      return Conversation(
        id: json['id'].toString(),
        user1Id: json['user1_id'].toString(),
        user2Id: json['user2_id'].toString(),
        otherUser: otherUserModel,
        lastMessage: lastMsg,
        unreadCount: int.tryParse(json['unread_count']?.toString() ?? '0') ?? 0,
        messages: messagesList,
        createdAt: json['created_at'] != null 
            ? DateTime.parse(json['created_at'])
            : DateTime.now(),
        updatedAt: json['updated_at'] != null 
            ? DateTime.parse(json['updated_at'])
            : DateTime.now(),
        isOtherUserOnline: isOnline,
        otherUserLastSeen: lastSeenStr != null ? DateTime.parse(lastSeenStr) : null,
      );
    }

    otherUserModel = UserModel(
      id: '0',
      name: 'Unknown User',
      username: 'unknown',
      email: '',
      profileImage: 'https://via.placeholder.com/150',
    );

    return Conversation(
      id: json['id'].toString(),
      user1Id: json['user1_id'].toString(),
      user2Id: json['user2_id'].toString(),
      otherUser: otherUserModel,
      lastMessage: lastMsg,
      unreadCount: int.tryParse(json['unread_count']?.toString() ?? '0') ?? 0,
      messages: messagesList,
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      updatedAt: json['updated_at'] != null 
          ? DateTime.parse(json['updated_at'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user1_id': user1Id,
      'user2_id': user2Id,
      'other_user': otherUser.toJson(),
      'last_message': lastMessage?.toJson(),
      'unread_count': unreadCount,
      'messages': messages.map((m) => m.toJson()).toList(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'is_other_user_online': isOtherUserOnline,
      'other_user_last_seen': otherUserLastSeen?.toIso8601String(),
    };
  }

  String getOtherUserId(String currentUserId) {
    return user1Id == currentUserId ? user2Id : user1Id;
  }

  Conversation copyWith({
    String? id,
    String? user1Id,
    String? user2Id,
    UserModel? otherUser,
    Message? lastMessage,
    int? unreadCount,
    List<Message>? messages,
    DateTime? createdAt,
    DateTime? updatedAt,
    bool? isOtherUserOnline,
    DateTime? otherUserLastSeen,
  }) {
    return Conversation(
      id: id ?? this.id,
      user1Id: user1Id ?? this.user1Id,
      user2Id: user2Id ?? this.user2Id,
      otherUser: otherUser ?? this.otherUser,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      messages: messages ?? this.messages,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      isOtherUserOnline: isOtherUserOnline ?? this.isOtherUserOnline,
      otherUserLastSeen: otherUserLastSeen ?? this.otherUserLastSeen,
    );
  }
  
  String getLastSeenText() {
    if (isOtherUserOnline == true) {
      return 'Online';
    }
    
    if (otherUserLastSeen == null) {
      return 'Offline';
    }
    
    final now = DateTime.now();
    final difference = now.difference(otherUserLastSeen!);
    
    if (difference.inMinutes < 1) {
      return 'Active just now';
    } else if (difference.inMinutes < 60) {
      return 'Active ${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return 'Active ${difference.inHours}h ago';
    } else {
      return 'Active ${difference.inDays}d ago';
    }
  }
}