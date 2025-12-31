// services/comments_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:mime/mime.dart';
import 'package:http_parser/http_parser.dart';
import '../models/comment_model.dart';

class CommentsService with ChangeNotifier {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String? _token;

  /// Get headers with authentication token
  Future<Map<String, String>> _getHeaders() async {
    if (_token == null) {
      _token = await _storage.read(key: "auth_token");
    }
    
    print('🔐 CommentsService: Token present: ${_token != null}');
    if (_token != null) {
      print('🔐 CommentsService: Token (first 20 chars): ${_token!.substring(0, _token!.length > 20 ? 20 : _token!.length)}...');
    }
    
    return {
      "Accept": "application/json",
      "Content-Type": "application/json",
      if (_token != null) "Authorization": "Bearer $_token",
    };
  }

  /// Set token manually (called by provider)
  void setToken(String token) {
    _token = token;
    print('CommentsService: Token set via setter');
    notifyListeners();
  }

  /// Get comments for a post with pagination
  Future<Map<String, dynamic>> getComments(String postId, {int page = 1}) async {
    try {
      print('💬 CommentsService: Fetching comments for post $postId - page $page');
      
      final headers = await _getHeaders();
      final url = '$baseUrl/posts/$postId/comments?page=$page';
      
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      );

      print('💬 CommentsService: Response status: ${response.statusCode}');
      print('💬 CommentsService: Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['status'] == 'success') {
          final commentsData = data['data']['data'] as List? ?? [];
          final pagination = data['data'];
          
          final comments = commentsData
              .map((json) => CommentModel.fromJson(json))
              .toList();
          
          return {
            'success': true,
            'comments': comments,
            'hasMore': pagination['next_page_url'] != null,
            'currentPage': pagination['current_page'] ?? page,
            'total': pagination['total'] ?? comments.length,
          };
        } else {
          throw Exception('API error: ${data['message']}');
        }
      } else if (response.statusCode == 401) {
        throw Exception('Session expired');
      } else {
        throw Exception('Failed to load comments: ${response.statusCode}');
      }
    } catch (e, stackTrace) {
      print('❌ CommentsService: Error in getComments: $e');
      print('❌ CommentsService: Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Add a text comment to a post
  Future<Map<String, dynamic>> addComment(
    String postId,
    String content, {
    String? parentId,
  }) async {
    try {
      print('💬 CommentsService: Adding comment to post $postId');
      
      final headers = await _getHeaders();
      final body = {
        'content': content,
        if (parentId != null) 'parent_id': parentId,
      };
      
      final response = await http.post(
        Uri.parse('$baseUrl/posts/$postId/comments'),
        headers: headers,
        body: json.encode(body),
      );

      print('💬 CommentsService: Add comment response status: ${response.statusCode}');
      print('💬 CommentsService: Add comment response body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'message': data['message'] ?? 'Comment added successfully',
          'data': data['data'],
        };
      } else if (response.statusCode == 401) {
        throw Exception('Session expired');
      } else {
        final errorData = json.decode(response.body);
        return {
          'success': false,
          'message': errorData['message'] ?? 'Failed to add comment',
        };
      }
    } catch (e) {
      print('❌ CommentsService: Error adding comment: $e');
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Add a comment with voice note
  Future<Map<String, dynamic>> addCommentWithVoiceNote(
    String postId,
    String filePath,
    int duration, {
    String? parentId,
  }) async {
    try {
      print('🎤 CommentsService: Starting voice note upload for post...');
      print('🎤 File path: $filePath');
      print('🎤 Duration: $duration seconds');

      // Verify file exists
      final file = File(filePath);
      if (!await file.exists()) {
        throw Exception('Voice note file not found: $filePath');
      }

      final fileSize = await file.length();
      if (fileSize == 0) {
        throw Exception('Voice note file is empty');
      }

      print('✅ File verified - Size: ${fileSize ~/ 1024} KB');

      // Create multipart request
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/posts/$postId/comments'),
      );

      // Add headers
      final headers = await _getHeaders();
      if (headers.containsKey('Authorization')) {
        request.headers['Authorization'] = headers['Authorization']!;
      }
      request.headers['Accept'] = 'application/json';

      // Detect MIME type properly
      final mimeType = lookupMimeType(filePath) ?? 'audio/mp4';
      final parts = mimeType.split('/');
      final contentType = MediaType(parts[0], parts[1]);
      print('📤 Detected MIME type: $mimeType');

      // Add voice note file
      final multipartFile = await http.MultipartFile.fromPath(
        'voice_note',
        filePath,
        contentType: contentType,
      );

      print('📤 File info:');
      print('   - Field name: voice_note');
      print('   - File name: ${multipartFile.filename}');
      print('   - Content type: ${multipartFile.contentType}');
      print('   - Length: ${multipartFile.length} bytes');

      request.files.add(multipartFile);

      // Add additional fields
      request.fields['voice_note_duration'] = duration.toString();
      if (parentId != null) {
        request.fields['parent_id'] = parentId;
      }

      print('📤 Uploading voice note to post...');
      print('📤 URL: ${request.url}');
      print('📤 Fields: ${request.fields}');

      // Send the request
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      print('📤 Response status: ${response.statusCode}');
      print('📤 Response body: ${response.body}');

      if (response.statusCode == 201 || response.statusCode == 200) {
        final result = json.decode(response.body);
        print('✅ Voice note uploaded successfully to post');

        return {
          'success': true,
          'message': result['message'] ?? 'Voice note sent successfully',
          'data': result['data'],
        };
      } else {
        String errorMessage = 'Failed to upload voice note';
        dynamic errors;

        try {
          final error = json.decode(response.body);
          errorMessage = error['message'] ?? errorMessage;
          errors = error['errors'];
        } catch (_) {
          errorMessage = response.body;
        }

        print('❌ Upload failed: $errorMessage');
        if (errors != null) print('   - Errors: $errors');

        return {
          'success': false,
          'message': errorMessage,
          'errors': errors,
        };
      }
    } catch (e) {
      print('❌ CommentsService: Voice note upload error: $e');
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }

  /// Toggle like on a comment
  Future<void> toggleCommentLike(String commentId) async {
    try {
      final headers = await _getHeaders();
      
      print('❤️ CommentsService: Toggling like for comment: $commentId');
      
      final response = await http.post(
        Uri.parse('$baseUrl/comments/$commentId/like'),
        headers: headers,
      );

      print('❤️ CommentsService: Toggle comment like response status: ${response.statusCode}');
      print('❤️ CommentsService: Toggle comment like response body: ${response.body}');

      if (response.statusCode != 200) {
        throw Exception('Failed to toggle comment like: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ CommentsService: Error toggling comment like: $e');
      rethrow;
    }
  }

  /// Delete a comment
  Future<Map<String, dynamic>> deleteComment(String commentId) async {
    try {
      print('🗑️ CommentsService: Deleting comment: $commentId');
      
      // Ensure we have a valid token
      final headers = await _getHeaders();
      
      if (!headers.containsKey('Authorization')) {
        throw Exception('Not authenticated. Please login again.');
      }
      
      print('🗑️ CommentsService: Auth header present: ${headers.containsKey('Authorization')}');
      
      final response = await http.delete(
        Uri.parse('$baseUrl/comments/$commentId'),
        headers: headers,
      );

      print('🗑️ CommentsService: Delete response status: ${response.statusCode}');
      print('🗑️ CommentsService: Delete response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'message': data['message'] ?? 'Comment deleted successfully',
        };
      } else if (response.statusCode == 403) {
        final errorData = json.decode(response.body);
        return {
          'success': false,
          'message': errorData['message'] ?? 'You don\'t have permission to delete this comment',
        };
      } else if (response.statusCode == 401) {
        throw Exception('Session expired. Please login again.');
      } else if (response.statusCode == 404) {
        return {
          'success': false,
          'message': 'Comment not found or already deleted',
        };
      } else {
        final errorData = json.decode(response.body);
        return {
          'success': false,
          'message': errorData['message'] ?? 'Failed to delete comment',
        };
      }
    } catch (e) {
      print('❌ CommentsService: Error deleting comment: $e');
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Helper method to ensure proper data types
  int _ensureInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }
}