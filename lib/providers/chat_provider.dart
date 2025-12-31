import 'package:flutter/foundation.dart';
import 'dart:io';
import 'dart:async';
import '../services/chat_service.dart';
import '../models/conversation_model.dart';
import '../models/message_model.dart';

class ChatProvider with ChangeNotifier {
  final ChatService _chatService = ChatService();
  List<Conversation> _conversations = [];
  List<Message> _messages = [];
  bool _isLoading = false;
  bool _isConversationsLoading = false;
  bool _isMessagesLoading = false;
  bool _isSendingMedia = false;
  String? _currentConversationId;
  
  // Add these properties for background polling
  Timer? _backgroundPollingTimer;
  Map<String, DateTime> _lastMessageTimestamps = {};
  bool _isBackgroundPolling = false;
  
  // Typing status
  bool _isOtherUserTyping = false;
  String? _typingUserName;
  Timer? _typingTimer;
  Timer? _typingCheckTimer;
  
  // Online status
  Map<String, bool> _onlineStatuses = {};
  Map<String, DateTime?> _lastSeenTimes = {};
  Timer? _onlineStatusTimer;

  // ADD: Online status tracking for individual users
  Map<String, bool> _userOnlineStatuses = {};
  Map<String, DateTime?> _userLastSeenTimes = {};

  List<Conversation> get conversations => _conversations;
  List<Message> get messages => _messages;
  bool get isLoading => _isLoading;
  bool get isConversationsLoading => _isConversationsLoading;
  bool get isMessagesLoading => _isMessagesLoading;
  bool get isSendingMedia => _isSendingMedia;
  bool get isOtherUserTyping => _isOtherUserTyping;
  String? get typingUserName => _typingUserName;

  ChatProvider() {
    _startOnlineStatusPolling();
    _startBackgroundPolling(); // Start background polling when provider is created
  }

  // Start background polling for new messages
  void _startBackgroundPolling() {
    if (_backgroundPollingTimer != null) return;
    
    _backgroundPollingTimer = Timer.periodic(Duration(seconds: 5), (timer) async {
      if (_isBackgroundPolling) return;
      
      _isBackgroundPolling = true;
      try {
        await _syncAllConversations();
      } catch (e) {
        print('Background polling error: $e');
      } finally {
        _isBackgroundPolling = false;
      }
    });
  }

  // ADD: Method to check specific user's online status
  Future<void> checkUserOnlineStatus(String userId) async {
    try {
      final status = await _chatService.getOnlineStatus(userId);
      _userOnlineStatuses[userId] = status['is_online'] ?? false;
      
      if (status['last_seen_at'] != null) {
        _userLastSeenTimes[userId] = DateTime.parse(status['last_seen_at']);
      }
      
      // Update conversations with this user
      for (int i = 0; i < _conversations.length; i++) {
        if (_conversations[i].otherUser.id == userId) {
          _conversations[i] = _conversations[i].copyWith(
            isOtherUserOnline: _userOnlineStatuses[userId],
            otherUserLastSeen: _userLastSeenTimes[userId],
          );
        }
      }
      
      notifyListeners();
    } catch (e) {
      print('Error checking user online status: $e');
    }
  }
  
  // ADD: Get online status for a user
  bool isUserOnline(String userId) {
    return _userOnlineStatuses[userId] ?? false;
  }
  
  // ADD: Get last seen time for a user
  DateTime? getUserLastSeen(String userId) {
    return _userLastSeenTimes[userId];
  }

  Future<void> _syncAllConversations() async {
    try {
      // Reload conversations to get latest messages
      final newConversations = await _chatService.getConversations();
      
      // Check if any conversation has new messages
      bool hasUpdates = false;
      
      for (final conversation in newConversations) {
        final lastMessageTime = conversation.lastMessage?.createdAt;
        final cachedTime = _lastMessageTimestamps[conversation.id];
        
        if (lastMessageTime != null && 
            (cachedTime == null || lastMessageTime.isAfter(cachedTime))) {
          hasUpdates = true;
          _lastMessageTimestamps[conversation.id] = lastMessageTime;
          
          // If this is the current conversation, reload messages
          if (_currentConversationId == conversation.id) {
            await loadMessages(conversation.id);
          }
        }
      }
      
      if (hasUpdates) {
        _conversations = newConversations;
        notifyListeners();
      }
    } catch (e) {
      print('Error syncing conversations: $e');
    }
  }

  @override
  void dispose() {
    _backgroundPollingTimer?.cancel();
    _typingTimer?.cancel();
    _typingCheckTimer?.cancel();
    _onlineStatusTimer?.cancel();
    super.dispose();
  }

  // Online status methods
  void _startOnlineStatusPolling() {
    _onlineStatusTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _updateOnlineStatuses(),
    );
  }

  Future<void> _updateOnlineStatuses() async {
    for (var conversation in _conversations) {
      final userId = conversation.otherUser.id;
      try {
        final status = await _chatService.getOnlineStatus(userId);
        _onlineStatuses[userId] = status['is_online'] ?? false;
        if (status['last_seen_at'] != null) {
          _lastSeenTimes[userId] = DateTime.parse(status['last_seen_at']);
        }
      } catch (e) {
        print('Error updating online status for user $userId: $e');
      }
    }
    notifyListeners();
  }

  Future<void> setOnlineStatus(bool isOnline) async {
    try {
      await _chatService.updateOnlineStatus(isOnline);
    } catch (e) {
      print('Error setting online status: $e');
    }
  }


  // Typing indicator methods
  void startTyping(String conversationId) {
    _typingTimer?.cancel();
    
    // Send typing status immediately
    _chatService.setTypingStatus(conversationId, true);
    
    // Reset typing status after 5 seconds of no activity
    _typingTimer = Timer(const Duration(seconds: 5), () {
      stopTyping(conversationId);
    });
  }

  void stopTyping(String conversationId) {
    _typingTimer?.cancel();
    _chatService.setTypingStatus(conversationId, false);
  }

  void _startTypingCheck(String conversationId) {
    _typingCheckTimer?.cancel();
    _typingCheckTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _checkTypingStatus(conversationId),
    );
  }

  void _stopTypingCheck() {
    _typingCheckTimer?.cancel();
    _isOtherUserTyping = false;
    _typingUserName = null;
    notifyListeners();
  }

  Future<void> _checkTypingStatus(String conversationId) async {
    try {
      final status = await _chatService.getTypingStatus(conversationId);
      if (status != null) {
        final wasTyping = _isOtherUserTyping;
        _isOtherUserTyping = status['is_typing'] ?? false;
        _typingUserName = status['user']?['name'];
        
        if (wasTyping != _isOtherUserTyping) {
          notifyListeners();
        }
      } else {
        if (_isOtherUserTyping) {
          _isOtherUserTyping = false;
          _typingUserName = null;
          notifyListeners();
        }
      }
    } catch (e) {
      print('Error checking typing status: $e');
    }
  }

  Future<void> loadConversations() async {
    _isConversationsLoading = true;
    _isLoading = true;
    notifyListeners();

    try {
      final newConversations = await _chatService.getConversations();
      _conversations = newConversations;
      
      // Update last message timestamps
      for (final conversation in newConversations) {
        if (conversation.lastMessage != null) {
          _lastMessageTimestamps[conversation.id] = conversation.lastMessage!.createdAt;
        }
      }
      
      // Update online statuses
      await _updateOnlineStatuses();
      
      print('Loaded ${_conversations.length} conversations');
    } catch (e) {
      print('Error loading conversations: $e');
      rethrow;
    } finally {
      _isConversationsLoading = false;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMessages(String conversationId) async {
    _isMessagesLoading = true;
    _isLoading = true;
    
    if (_currentConversationId != conversationId) {
      _messages = [];
      _stopTypingCheck();
    }
    
    _currentConversationId = conversationId;
    notifyListeners();

    try {
      final newMessages = await _chatService.getMessages(conversationId);
      if (_currentConversationId == conversationId) {
        _messages = newMessages;
        
        // Update last message timestamp
        if (newMessages.isNotEmpty) {
          _lastMessageTimestamps[conversationId] = newMessages.last.createdAt;
        }
        
        print('Loaded ${_messages.length} messages for conversation $conversationId');
        
        // Mark messages as read and delivered
        await markConversationAsRead(conversationId);
        await _chatService.markMessagesAsDelivered(conversationId);
        
        // Start checking for typing status
        _startTypingCheck(conversationId);
      }
    } catch (e) {
      print('Error loading messages: $e');
      if (_messages.isEmpty) {
        _messages = [];
      }
      rethrow;
    } finally {
      _isMessagesLoading = false;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> markConversationAsRead(String conversationId) async {
    try {
      await _chatService.markMessagesAsRead(conversationId);
      
      final conversationIndex = _conversations.indexWhere(
        (c) => c.id == conversationId
      );
      
      if (conversationIndex >= 0) {
        final conversation = _conversations[conversationIndex];
        final updatedConversation = conversation.copyWith(
          unreadCount: 0,
        );
        
        _conversations[conversationIndex] = updatedConversation;
        
        // Update message read statuses in current view
        for (int i = 0; i < _messages.length; i++) {
          if (_messages[i].senderId != conversationId && 
              _messages[i].readAt == null) {
            _messages[i] = _messages[i].copyWith(readAt: DateTime.now());
          }
        }
        
        notifyListeners();
        print('Marked conversation $conversationId as read');
      }
    } catch (e) {
      print('Error marking conversation as read: $e');
    }
  }

  Future<Message> sendMessage(String conversationId, String message) async {
    try {
      // Stop typing indicator before sending
      stopTyping(conversationId);
      
      final newMessage = await _chatService.sendMessage(conversationId, message);
      
      if (_currentConversationId == newMessage.conversationId) {
        _messages = List.of(_messages)..add(newMessage); // Create new list to trigger rebuild
        notifyListeners(); // Force UI update
      }
      
      _updateConversationWithNewMessage(newMessage);
      return newMessage;
    } catch (e) {
      print('Error sending message: $e');
      rethrow;
    }
  }

  Future<Message> sendMediaMessage({
    required String conversationId,
    String? message,
    File? mediaFile,
    required MediaType mediaType,
  }) async {
    _isSendingMedia = true;
    notifyListeners();

    try {
      final newMessage = await _chatService.sendMediaMessage(
        conversationId: conversationId,
        message: message,
        mediaFile: mediaFile,
        mediaType: mediaType,
      );
      
      if (_currentConversationId == newMessage.conversationId) {
        _messages = List.of(_messages)..add(newMessage);
        notifyListeners();
      }
      
      _updateConversationWithNewMessage(newMessage);
      return newMessage;
    } catch (e) {
      print('Error sending media message: $e');
      rethrow;
    } finally {
      _isSendingMedia = false;
      notifyListeners();
    }
  }

  Future<Message> sendVoiceNote({
    required String conversationId,
    required File voiceFile,
    required int duration,
  }) async {
    _isSendingMedia = true;
    notifyListeners();

    try {
      final newMessage = await _chatService.sendVoiceNote(
        conversationId: conversationId,
        voiceFile: voiceFile,
        duration: duration,
      );
      
      if (_currentConversationId == newMessage.conversationId) {
        _messages = List.of(_messages)..add(newMessage);
        notifyListeners();
      }
      
      _updateConversationWithNewMessage(newMessage);
      return newMessage;
    } catch (e) {
      print('Error sending voice note: $e');
      rethrow;
    } finally {
      _isSendingMedia = false;
      notifyListeners();
    }
  }

  Future<Conversation> startConversation(String userId) async {
    try {
      final conversation = await _chatService.startConversation(userId);
      
      final existingIndex = _conversations.indexWhere((c) => c.id == conversation.id);
      if (existingIndex >= 0) {
        _conversations[existingIndex] = conversation;
      } else {
        _conversations.insert(0, conversation);
      }
      
      notifyListeners();
      return conversation;
    } catch (e) {
      print('Error starting conversation: $e');
      rethrow;
    }
  }

  void _updateConversationWithNewMessage(Message message) {
    final conversationIndex = _conversations.indexWhere(
      (c) => c.id == message.conversationId
    );
    
    if (conversationIndex >= 0) {
      final conversation = _conversations[conversationIndex];
      final updatedConversation = conversation.copyWith(
        lastMessage: message,
        updatedAt: message.createdAt,
      );
      
      _conversations.removeAt(conversationIndex);
      _conversations.insert(0, updatedConversation);
    }
  }

  void clearMessages() {
    _messages = [];
    _currentConversationId = null;
    _stopTypingCheck();
    notifyListeners();
  }

  void clearConversations() {
    _conversations = [];
    notifyListeners();
  }

  Future<void> refreshConversationsQuietly() async {
    try {
      final newConversations = await _chatService.getConversations();
      _conversations = newConversations;
      await _updateOnlineStatuses();
      notifyListeners();
    } catch (e) {
      print('Error refreshing conversations: $e');
    }
  }

  void setMediaUploadProgress(double progress) {
    notifyListeners();
  }

  Future<void> cancelMediaUpload() async {
    _isSendingMedia = false;
    notifyListeners();
  }

  Future<void> sendSticker(String conversationId, String stickerId) async {
    try {
      final message = await _chatService.sendMessage(
        conversationId,
        'Sticker',
        stickerId: stickerId,
      );
      
      _messages = List.of(_messages)..add(message);
      notifyListeners();
    } catch (e) {
      print('Error sending sticker: $e');
      rethrow;
    }
  }

  // NEW: Send reply message
  Future<void> sendReplyMessage(
    String conversationId,
    String message,
    String replyToMessageId,
  ) async {
    try {
      final newMessage = await _chatService.sendReplyMessage(
        conversationId: conversationId,
        message: message,
        replyToMessageId: replyToMessageId,
      );
      
      _messages.add(newMessage);
      notifyListeners();
      
      // Reload to get full reply data
      await loadMessages(conversationId);
    } catch (e) {
      print('Error sending reply message: $e');
      rethrow;
    }
  }
  
  // NEW: Add reaction to message
  Future<void> addReaction(String messageId, String emoji) async {
    try {
      await _chatService.addReaction(
        messageId: messageId,
        emoji: emoji,
      );
      notifyListeners();
    } catch (e) {
      print('Error adding reaction: $e');
      rethrow;
    }
  }
  
  // NEW: Remove reaction from message
  Future<void> removeReaction(String messageId, String reactionId) async {
    try {
      await _chatService.removeReaction(
        messageId: messageId,
        reactionId: reactionId,
      );
      notifyListeners();
    } catch (e) {
      print('Error removing reaction: $e');
      rethrow;
    }
  }
  
  // NEW: Pin message
  Future<void> pinMessage(String messageId) async {
    try {
      await _chatService.pinMessage(messageId);
      
      // Update local message
      final messageIndex = _messages.indexWhere((m) => m.id == messageId);
      if (messageIndex != -1) {
        // Note: You'll need to add a copyWith method to your Message model
        // or reload messages to get updated pin status
      }
      
      notifyListeners();
    } catch (e) {
      print('Error pinning message: $e');
      rethrow;
    }
  }
  
  // NEW: Unpin message
  Future<void> unpinMessage(String messageId) async {
    try {
      await _chatService.unpinMessage(messageId);
      notifyListeners();
    } catch (e) {
      print('Error unpinning message: $e');
      rethrow;
    }
  }
  
  // NEW: Delete message
  Future<void> deleteMessage(String messageId, {required bool deleteForEveryone}) async {
    try {
      await _chatService.deleteMessage(
        messageId,
        deleteForEveryone: deleteForEveryone,
      );
      
      // Remove from local list
      _messages.removeWhere((m) => m.id == messageId);
      notifyListeners();
    } catch (e) {
      print('Error deleting message: $e');
      rethrow;
    }
  }
  
  // NEW: Search messages
  Future<List<Message>> searchMessages(String conversationId, String query) async {
    try {
      final results = await _chatService.searchMessages(
        conversationId: conversationId,
        query: query,
      );
      return results;
    } catch (e) {
      print('Error searching messages: $e');
      rethrow;
    }
  }
}