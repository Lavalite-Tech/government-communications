import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as path;
import 'package:mime/mime.dart';
import '../models/conversation_model.dart';
import '../models/message_model.dart';
import 'package:http_parser/http_parser.dart' as http_parser;

class ChatService {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<Map<String, String>> _getHeaders() async {
    final token = await _storage.read(key: "auth_token");
    return {
      "Accept": "application/json",
      "Content-Type": "application/json",
      if (token != null) "Authorization": "Bearer $token",
    };
  }

  Future<Map<String, String>> _getMultipartHeaders() async {
    final token = await _storage.read(key: "auth_token");
    return {
      "Accept": "application/json",
      if (token != null) "Authorization": "Bearer $token",
    };
  }

  // Online status methods
  Future<void> updateOnlineStatus(bool isOnline) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$baseUrl/user/online-status'),
        headers: headers,
        body: jsonEncode({'is_online': isOnline}),
      );

      if (response.statusCode == 200) {
        print('Online status updated: $isOnline');
      }
    } catch (e) {
      print('Error updating online status: $e');
    }
  }

  Future<Map<String, dynamic>> getOnlineStatus(String userId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/user/$userId/online-status'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['data'];
      }
    } catch (e) {
      print('Error getting online status: $e');
    }
    return {'is_online': false, 'last_seen_at': null};
  }

  // Typing indicator methods
  Future<void> setTypingStatus(String conversationId, bool isTyping) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$baseUrl/conversations/$conversationId/typing'),
        headers: headers,
        body: jsonEncode({'is_typing': isTyping}),
      );

      if (response.statusCode == 200) {
        print('Typing status updated: $isTyping');
      }
    } catch (e) {
      print('Error setting typing status: $e');
    }
  }

  Future<Map<String, dynamic>?> getTypingStatus(String conversationId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/conversations/$conversationId/typing'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['data'];
      }
    } catch (e) {
      print('Error getting typing status: $e');
    }
    return null;
  }

  // Message delivery methods
  Future<void> markMessagesAsDelivered(String conversationId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$baseUrl/conversations/$conversationId/mark-delivered'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        print('Messages marked as delivered');
      }
    } catch (e) {
      print('Error marking messages as delivered: $e');
    }
  }

  Future<List<Conversation>> getConversations() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/conversations'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return (data['data'] as List)
              .map((convData) => Conversation.fromJson(convData))
              .toList();
        }
      } else if (response.statusCode == 401) {
        throw Exception("Session expired");
      }
      throw Exception("Failed to load conversations");
    } catch (e) {
      print('Error in getConversations: $e');
      rethrow;
    }
  }

  Future<List<Message>> getMessages(String conversationId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/conversations/$conversationId/messages'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return (data['data'] as List)
              .map((msgData) => Message.fromJson(msgData))
              .toList();
        }
      } else if (response.statusCode == 401) {
        throw Exception("Session expired");
      }
      throw Exception("Failed to load messages");
    } catch (e) {
      print('Error in getMessages: $e');
      rethrow;
    }
  }

  Future<void> markMessagesAsRead(String conversationId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$baseUrl/conversations/$conversationId/mark-read'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          print('Messages marked as read successfully');
          return;
        }
      } else if (response.statusCode == 401) {
        throw Exception("Session expired");
      }
      
      print('Failed to mark messages as read');
    } catch (e) {
      print('Error in markMessagesAsRead: $e');
    }
  }

  Future<Message> sendMessage(
  String conversationId, 
  String message, {
  String? stickerId,  // ADD THIS PARAMETER
}) async {
  final headers = await _getHeaders();
    
    
    final body = jsonEncode({
      'conversation_id': conversationId,
      'message': message,
      if (stickerId != null) 'sticker_id': stickerId,
    });
    
    final response = await http.post(
      Uri.parse('$baseUrl/messages/send'),
      headers: headers,
      body: body,
    );

    if (response.statusCode == 201) {
      final data = jsonDecode(response.body);
      if (data['status'] == 'success') {
        return Message.fromJson(data['data']);
      }
    } else if (response.statusCode == 401) {
      throw Exception("Session expired");
    }

    final errorData = jsonDecode(response.body);
    throw Exception(errorData['message'] ?? 'Failed to send message');
  }

  Future<Message> sendMediaMessage({
    required String conversationId,
    String? message,
    File? mediaFile,
    required MediaType mediaType,
  }) async {
    try {
      final headers = await _getMultipartHeaders();
      
      var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/messages/send'));
      request.headers.addAll(headers);
      
      request.fields['conversation_id'] = conversationId;
      if (message != null && message.isNotEmpty) {
        request.fields['message'] = message;
      }
      
      String mediaTypeString = _mediaTypeToString(mediaType);
      request.fields['media_type'] = mediaTypeString;

      if (mediaFile != null) {
        final fileName = path.basename(mediaFile.path);
        final mimeType = lookupMimeType(mediaFile.path);
        
        var multipartFile = await http.MultipartFile.fromPath(
          'media',
          mediaFile.path,
          filename: fileName,
          contentType: mimeType != null ? http_parser.MediaType.parse(mimeType) : null,
        );
        
        request.files.add(multipartFile);
      }

      final streamedResponse = await request.send().timeout(
        const Duration(minutes: 5),
        onTimeout: () {
          throw Exception('Upload timeout - file may be too large');
        },
      );
      
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return Message.fromJson(data['data']);
        }
      } else if (response.statusCode == 401) {
        throw Exception("Session expired");
      } else if (response.statusCode == 413) {
        throw Exception("File too large");
      } else if (response.statusCode == 422) {
        final data = jsonDecode(response.body);
        if (data['errors'] != null) {
          final errors = data['errors'] as Map<String, dynamic>;
          final errorMessages = errors.values.expand((e) => e as List).join(', ');
          throw Exception("Validation error: $errorMessages");
        }
        throw Exception(data['message'] ?? 'Validation failed');
      }
      
      try {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['message'] ?? 'Failed to send media message');
      } catch (_) {
        throw Exception("Failed to send media message (Status: ${response.statusCode})");
      }
    } catch (e) {
      print('Error in sendMediaMessage: $e');
      rethrow;
    }
  }

  Future<Message> sendVoiceNote({
    required String conversationId,
    required File voiceFile,
    required int duration,
  }) async {
    try {
      final headers = await _getMultipartHeaders();
      
      var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/messages/send-voice-note'));
      request.headers.addAll(headers);
      
      request.fields['conversation_id'] = conversationId;
      request.fields['duration'] = duration.toString();

      final fileName = path.basename(voiceFile.path);
      final mimeType = lookupMimeType(voiceFile.path) ?? 'audio/mpeg';

      var multipartFile = await http.MultipartFile.fromPath(
        'voice_note',
        voiceFile.path,
        filename: fileName,
        contentType: http_parser.MediaType.parse(mimeType),
      );
      request.files.add(multipartFile);

      final streamedResponse = await request.send().timeout(
        const Duration(minutes: 2),
        onTimeout: () {
          throw Exception('Voice note upload timeout');
        },
      );
      
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return Message.fromJson(data['data']);
        }
      } else if (response.statusCode == 401) {
        throw Exception("Session expired");
      } else if (response.statusCode == 413) {
        throw Exception("Voice note file too large");
      } else if (response.statusCode == 422) {
        final data = jsonDecode(response.body);
        if (data['errors'] != null) {
          final errors = data['errors'] as Map<String, dynamic>;
          final errorMessages = errors.values.expand((e) => e as List).join(', ');
          throw Exception("Voice note validation error: $errorMessages");
        }
        throw Exception(data['message'] ?? 'Voice note validation failed');
      }
      
      try {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['message'] ?? 'Failed to send voice note');
      } catch (_) {
        throw Exception("Failed to send voice note (Status: ${response.statusCode})");
      }
    } catch (e) {
      print('Error in sendVoiceNote: $e');
      rethrow;
    }
  }

  Future<Conversation> startConversation(String userId) async {
    final headers = await _getHeaders();
    
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/conversations/start'),
        headers: headers,
        body: jsonEncode({
          'user_id': userId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return Conversation.fromJson(data['data']);
        } else {
          throw Exception(data['message'] ?? 'Failed to start conversation');
        }
      } else if (response.statusCode == 401) {
        throw Exception("Session expired");
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception(errorData['message'] ?? 'Failed to start conversation. Status: ${response.statusCode}');
      }
    } catch (e) {
      print('Error in startConversation: $e');
      rethrow;
    }
  }

  String _mediaTypeToString(MediaType mediaType) {
    switch (mediaType) {
      case MediaType.image:
        return 'image';
      case MediaType.video:
        return 'video';
      case MediaType.audio:
        return 'audio';
      case MediaType.voiceNote:
        return 'voice_note';
      case MediaType.document:
        return 'document';
    }
  }

  // Reply to message
  Future<Message> sendReplyMessage({
    required String conversationId,
    required String message,
    required String replyToMessageId,
  }) async {
    final headers = await _getHeaders();
    
    final body = jsonEncode({
      'conversation_id': conversationId,
      'message': message,
      'reply_to_message_id': replyToMessageId,
    });
    
    final response = await http.post(
      Uri.parse('$baseUrl/messages/send'),
      headers: headers,
      body: body,
    );

    if (response.statusCode == 201) {
      final data = jsonDecode(response.body);
      if (data['status'] == 'success') {
        return Message.fromJson(data['data']);
      }
    }
    throw Exception('Failed to send reply message');
  }

  // Add reaction to message
  Future<void> addReaction({
    required String messageId,
    required String emoji,
  }) async {
    final headers = await _getHeaders();
    
    final response = await http.post(
      Uri.parse('$baseUrl/messages/$messageId/reactions'),
      headers: headers,
      body: jsonEncode({'emoji': emoji}),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Failed to add reaction');
    }
  }

  // Remove reaction from message
  Future<void> removeReaction({
    required String messageId,
    required String reactionId,
  }) async {
    final headers = await _getHeaders();
    
    final response = await http.delete(
      Uri.parse('$baseUrl/messages/$messageId/reactions/$reactionId'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to remove reaction');
    }
  }

  // Pin message
  Future<void> pinMessage(String messageId) async {
    final headers = await _getHeaders();
    
    final response = await http.post(
      Uri.parse('$baseUrl/messages/$messageId/pin'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to pin message');
    }
  }

  // Unpin message
  Future<void> unpinMessage(String messageId) async {
    final headers = await _getHeaders();
    
    final response = await http.delete(
      Uri.parse('$baseUrl/messages/$messageId/pin'),
      headers: headers,
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to unpin message');
    }
  }

  // Delete message
  Future<void> deleteMessage(String messageId, {bool deleteForEveryone = false}) async {
    final headers = await _getHeaders();
    
    final response = await http.delete(
      Uri.parse('$baseUrl/messages/$messageId'),
      headers: headers,
      body: jsonEncode({'delete_for_everyone': deleteForEveryone}),
    );

    if (response.statusCode != 200) {
      throw Exception('Failed to delete message');
    }
  }

  // Search messages in conversation
  Future<List<Message>> searchMessages({
    required String conversationId,
    required String query,
  }) async {
    final headers = await _getHeaders();
    
    final response = await http.get(
      Uri.parse('$baseUrl/conversations/$conversationId/messages/search?q=$query'),
      headers: headers,
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data['status'] == 'success') {
        return (data['data'] as List)
            .map((msgData) => Message.fromJson(msgData))
            .toList();
      }
    }
    throw Exception('Failed to search messages');
  }
}