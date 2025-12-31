// services/reel_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:mime/mime.dart';
import 'package:http_parser/http_parser.dart';
import '../models/reel_model.dart';

class ReelService extends ChangeNotifier {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String? _token;

  void setToken(String token) {
    _token = token;
  }

  Future<Map<String, String>> _getHeaders({bool isJson = false}) async {
    final token = _token ?? await _storage.read(key: "auth_token");
    final headers = {
      "Accept": "application/json",
      if (token != null) "Authorization": "Bearer $token",
    };
    if (isJson) headers["Content-Type"] = "application/json";
    return headers;
  }

  /// Create reel with server-side processing
  Future<Map<String, dynamic>> createReel({
    required File videoFile,
    File? audioFile,
    String? caption,
    double musicVolume = 1.0,
    double originalAudioVolume = 1.0,
    double trimStart = 0.0,
    double trimEnd = 0.0,
    Map<String, dynamic>? filters,
    List<Map<String, dynamic>>? textOverlays,
    String aspectRatio = '9:16',
    required Function(double) onProgress,
  }) async {
    File? tempVideoFile;
    File? tempAudioFile;

    try {
      final headers = await _getHeaders();
      
      // Create persistent copies of files
      final appDir = await getApplicationDocumentsDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      
      tempVideoFile = File('${appDir.path}/temp_reel_video_$timestamp\_${path.basename(videoFile.path)}');
      if (audioFile != null) {
        tempAudioFile = File('${appDir.path}/temp_reel_audio_$timestamp\_${path.basename(audioFile.path)}');
      }
      
      await videoFile.copy(tempVideoFile.path);
      if (audioFile != null) {
        await audioFile.copy(tempAudioFile!.path);
      }
      
      print("📤 Uploading to server for reel processing...");
      print(" Video: ${tempVideoFile.path}");
      if (audioFile != null) print(" Audio: ${tempAudioFile!.path}");

      // Create multipart request
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/reels'),
      );
      
      request.headers.addAll(headers);

      // Add video file
      request.files.add(
        await http.MultipartFile.fromPath(
          'video',
          tempVideoFile.path,
          filename: path.basename(tempVideoFile.path),
        ),
      );

      // Add audio file if provided
      if (tempAudioFile != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'audio',
            tempAudioFile.path,
            filename: path.basename(tempAudioFile.path),
          ),
        );
      }

      // Add parameters
      if (caption != null && caption.isNotEmpty) {
        request.fields['caption'] = caption;
      }
      request.fields['music_volume'] = musicVolume.toString();
      request.fields['original_audio_volume'] = originalAudioVolume.toString();
      request.fields['trim_start'] = trimStart.toString();
      request.fields['trim_end'] = trimEnd.toString();
      request.fields['aspect_ratio'] = aspectRatio;
      
      if (filters != null) {
        request.fields['filters'] = jsonEncode(filters);
      }
      
      if (textOverlays != null) {
        request.fields['text_overlays'] = jsonEncode(textOverlays);
      }

      print("📤 Sending reel creation request to server...");

      // Send request
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      print("📥 Server response status: ${response.statusCode}");
      print("📥 Server response body: ${response.body}");

      // Clean up temp files
      if (await tempVideoFile.exists()) await tempVideoFile.delete();
      if (tempAudioFile != null && await tempAudioFile.exists()) await tempAudioFile.delete();

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        
        if (data['status'] == 'success') {
          notifyListeners();
          return {
            'success': true,
            'message': 'Reel created successfully',
            'reel': data['data'],
          };
        } else {
          return {
            'success': false,
            'message': data['message'] ?? 'Server processing failed',
          };
        }
      } else {
        final errorData = jsonDecode(response.body);
        return {
          'success': false,
          'message': errorData['message'] ?? 'Server error: ${response.statusCode}',
        };
      }
    } catch (e, stackTrace) {
      print("❌ Exception in createReel: $e");
      print(stackTrace);
      
      // Clean up temp files on error
      if (tempVideoFile != null && await tempVideoFile.exists()) {
        try {
          await tempVideoFile.delete();
        } catch (deleteError) {
          print("DEBUG: Error deleting temp video file: $deleteError");
        }
      }
      if (tempAudioFile != null && await tempAudioFile.exists()) {
        try {
          await tempAudioFile.delete();
        } catch (deleteError) {
          print("DEBUG: Error deleting temp audio file: $deleteError");
        }
      }
      
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Get reels for feed
  Future<Map<String, dynamic>> getReels({int page = 1, int perPage = 20}) async {
    try {
      final headers = await _getHeaders();
      
      final response = await http.get(
        Uri.parse('$baseUrl/reels?page=$page&per_page=$perPage'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'success': true,
          'reels': data['data']['data'] ?? [],
          'currentPage': data['data']['current_page'] ?? 1,
          'totalPages': data['data']['last_page'] ?? 1,
        };
      } else {
        return {
          'success': false,
          'message': 'Failed to load reels',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Get single reel
  Future<Map<String, dynamic>> getReel(String reelId) async {
    try {
      final headers = await _getHeaders();
      
      final response = await http.get(
        Uri.parse('$baseUrl/reels/$reelId'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'success': true,
          'reel': data['data'],
        };
      } else {
        return {
          'success': false,
          'message': 'Failed to load reel',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Delete reel
  Future<Map<String, dynamic>> deleteReel(String reelId) async {
    try {
      final headers = await _getHeaders();
      
      final response = await http.delete(
        Uri.parse('$baseUrl/reels/$reelId'),
        headers: headers,
      );

      final data = jsonDecode(response.body);
      
      if (response.statusCode == 200) {
        notifyListeners();
        return {
          'success': true,
          'message': data['message'] ?? 'Reel deleted successfully',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to delete reel',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Toggle like on reel
  Future<Map<String, dynamic>> toggleLike(String reelId) async {
    try {
      final headers = await _getHeaders(isJson: true);
      
      final response = await http.post(
        Uri.parse('$baseUrl/reels/$reelId/like'),
        headers: headers,
      );

      final data = jsonDecode(response.body);
      
      if (response.statusCode == 200) {
        notifyListeners();
        return {
          'success': true,
          'message': data['message'] ?? 'Like toggled successfully',
          'liked': data['data']['liked'] ?? false,
          'likeCount': data['data']['like_count'] ?? 0,
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to toggle like',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  // ========== MISSING METHODS COPIED FROM reels_service.dart ==========

  /// Get all video posts (reels) - ONLY VIDEOS
  Future<List<ReelModel>> getVideoPosts({int page = 1}) async {
    try {
      print('🎬 ReelService: Starting getVideoPosts() - page: $page');
      
      final headers = await _getHeaders();
      // Explicitly filter for video media type
      final url = '$baseUrl/posts?page=$page&media_type=video';
      
      print('🎬 ReelService: Request URL: $url');
      print('🎬 ReelService: Request headers: $headers');
      
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      );

      print('🎬 ReelService: Response status: ${response.statusCode}');
      print('🎬 ReelService: Response body length: ${response.body.length}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        print('🎬 ReelService: Decoded response - status: ${data['status']}');
        
        if (data['status'] == 'success') {
          print('🎬 ReelService: Data structure: ${data['data']?.keys}');
          
          final postsData = data['data']['data'] as List?;
          print('🎬 ReelService: Posts data type: ${postsData.runtimeType}');
          print('🎬 ReelService: Posts count: ${postsData?.length ?? 0}');
          
          if (postsData == null || postsData.isEmpty) {
            print('⚠️ ReelService: No video posts found in response');
            return [];
          }
          
          // Parse and FILTER to ensure only videos are returned
          final reels = postsData
              .where((post) {
                final mediaType = post['media_type']?.toString().toLowerCase();
                final hasVideo = mediaType == 'video';
                if (!hasVideo) {
                  print('🎬 ReelService: Filtering out non-video post: $mediaType');
                }
                return hasVideo;
              })
              .map((post) {
                try {
                  return ReelModel.fromJson(post);
                } catch (e) {
                  print('❌ ReelService: Error parsing reel: $e');
                  print('❌ ReelService: Problem post data: $post');
                  return null;
                }
              })
              .where((reel) => reel != null)
              .cast<ReelModel>()
              .toList();
          
          print('🎬 ReelService: Successfully parsed ${reels.length} video reels');
          return reels;
        } else {
          print('❌ ReelService: API returned error status');
          throw Exception("API returned error status: ${data['status']}");
        }
      } else if (response.statusCode == 401) {
        print('❌ ReelService: Authentication error (401)');
        throw Exception("Session expired");
      } else {
        print('❌ ReelService: HTTP error ${response.statusCode}');
        print('❌ ReelService: Response body: ${response.body}');
        throw Exception("Failed to load reels: Status ${response.statusCode}");
      }
    } catch (e, stackTrace) {
      print('❌ ReelService: Exception in getVideoPosts(): $e');
      print('❌ ReelService: Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Toggle reaction on a post
  Future<Map<String, dynamic>> toggleReaction(String postId, String reactionType) async {
    try {
      print('❤️ ReelService: Toggling reaction - postId: $postId, type: $reactionType');
      
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$baseUrl/posts/$postId/react'),
        headers: headers,
        body: json.encode({'reaction_type': reactionType}),
      );

      print('❤️ ReelService: Response status: ${response.statusCode}');
      print('❤️ ReelService: Response body: ${response.body}');

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = json.decode(response.body);
        
        final responseData = data['data'] as Map<String, dynamic>;
        
        return {
          'success': true,
          'isLiked': _safeParseBool(responseData['is_liked']),
          'userReaction': _cleanReactionType(responseData['user_reaction']),
          'likesCount': _safeParseInt(responseData['likes_count']),
          'reactionCounts': _parseReactionCounts(responseData['reaction_counts']),
          'message': data['message'] ?? 'Success',
        };
      } else {
        final errorData = json.decode(response.body);
        return {
          'success': false,
          'message': errorData['message'] ?? 'Failed to toggle reaction',
        };
      }
    } catch (e) {
      print('❌ Error toggling reaction: $e');
      return {
        'success': false,
        'message': 'Network error: $e',
      };
    }
  }

  /// Get reactions for a post
  Future<Map<String, dynamic>> getReactions(String postId, {int page = 1}) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/posts/$postId/reactions?page=$page'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'likes': data['data']['likes']['data'] ?? [],
          'reactionCounts': data['data']['reaction_counts'] ?? {},
          'hasMore': data['data']['likes']['current_page'] < 
                     data['data']['likes']['last_page'],
          'currentPage': data['data']['likes']['current_page'],
        };
      } else {
        return {
          'success': false,
          'message': 'Failed to fetch reactions',
          'likes': [],
          'reactionCounts': {},
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Network error: $e',
        'likes': [],
        'reactionCounts': {},
      };
    }
  }

  /// Get reactions filtered by type
  Future<Map<String, dynamic>> getReactionsByType(
    String postId,
    String reactionType, {
    int page = 1,
  }) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/posts/$postId/reactions/by-type?reaction_type=$reactionType&page=$page'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'likes': data['data']['data'] ?? [],
          'hasMore': data['data']['current_page'] < data['data']['last_page'],
          'currentPage': data['data']['current_page'],
        };
      } else {
        return {
          'success': false,
          'message': 'Failed to fetch reactions',
          'likes': [],
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Network error: $e',
        'likes': [],
      };
    }
  }

  /// Record post view
  Future<void> recordView(String postId) async {
    try {
      final headers = await _getHeaders();
      await http.post(
        Uri.parse('$baseUrl/posts/$postId/record-view'),
        headers: headers,
      );
    } catch (e) {
      print('❌ Error recording view: $e');
      // Don't rethrow - views are not critical
    }
  }

  /// Get comments for a post with pagination and nested replies
  Future<Map<String, dynamic>> getComments(String postId, {int page = 1}) async {
    try {
      print('ReelService: Fetching comments for post $postId - page $page');
      
      final headers = await _getHeaders();
      final url = '$baseUrl/posts/$postId/comments?page=$page';
      
      final response = await http.get(
        Uri.parse(url),
        headers: headers,
      );

      print('ReelService: Comments response status: ${response.statusCode}');
      print('ReelService: Comments response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['status'] == 'success') {
          final commentsData = data['data']['data'] as List? ?? [];
          final pagination = data['data']['pagination'] as Map<String, dynamic>? ?? {};
          
          final processedComments = _processComments(commentsData);
          final hasMore = _hasMorePages(pagination, page);
          final total = _getTotalFromPagination(pagination);

          return {
            'comments': processedComments,
            'hasMore': hasMore,
            'total': total,
            'currentPage': page,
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
      print('Error in getComments: $e');
      print('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Add comment to a post
  Future<void> addComment(String postId, String content, {String? parentId}) async {
    try {
      final headers = await _getHeaders();
      final response = await http.post(
        Uri.parse('$baseUrl/posts/$postId/comments'),
        headers: headers,
        body: json.encode({
          'content': content,
          if (parentId != null) 'parent_id': parentId,
        }),
      );

      print('💬 ReelService: Adding comment to post $postId');
      print('💬 ReelService: Add comment response status: ${response.statusCode}');
      print('💬 ReelService: Add comment response body: ${response.body}');

      if (response.statusCode != 200 && response.statusCode != 201) {
        throw Exception('Failed to add comment: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error adding comment to post: $e');
      rethrow;
    }
  }

  /// Toggle like on a comment
  Future<void> toggleCommentLike(String commentId) async {
    try {
      final headers = await _getHeaders();
      
      print('❤️ ReelService: Toggling like for comment: $commentId');
      
      final response = await http.post(
        Uri.parse('$baseUrl/comments/$commentId/like'),
        headers: headers,
      );

      print('❤️ ReelService: Toggle comment like response status: ${response.statusCode}');
      print('❤️ ReelService: Toggle comment like response body: ${response.body}');

      if (response.statusCode != 200) {
        throw Exception('Failed to toggle comment like: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error toggling comment like: $e');
      rethrow;
    }
  }

  /// Delete a comment
  Future<Map<String, dynamic>> deleteComment(String commentId) async {
    try {
      print('🗑️ ReelService: Deleting comment: $commentId');
      
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse('$baseUrl/comments/$commentId'),
        headers: headers,
      );

      print('🗑️ ReelService: Delete comment response status: ${response.statusCode}');
      print('🗑️ ReelService: Delete comment response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'message': data['message'] ?? 'Comment deleted successfully',
        };
      } else if (response.statusCode == 403) {
        return {
          'success': false,
          'message': 'You don\'t have permission to delete this comment',
        };
      } else if (response.statusCode == 401) {
        throw Exception('Session expired');
      } else {
        final errorData = json.decode(response.body);
        return {
          'success': false,
          'message': errorData['message'] ?? 'Failed to delete comment',
        };
      }
    } catch (e) {
      print('❌ ReelService: Error deleting comment: $e');
      return {
        'success': false,
        'message': 'Network error: $e',
      };
    }
  }

  /// Add comment with voice note
  Future<Map<String, dynamic>> addCommentWithVoiceNote(
    String postId,
    String filePath,
    int duration, {
    String? parentId,
  }) async {
    try {
      print('🎤 Starting voice note upload for post...');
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
      print('❌ Voice note upload error: $e');
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }

  /// Get total comment count for a post
  Future<int> getCommentCount(String postId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/posts/$postId'),
        headers: headers,
      );

      print('ReelService: Fetching comment count for post $postId');
      print('ReelService: Count response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        if (data['status'] == 'success' && data['data'] is Map) {
          final postData = data['data'];
          final count = _ensureInt(postData['comments_count'] ?? postData['comments']);
          print('ReelService: Found comments_count: $count');
          return count;
        }
      }
      
      print('ReelService: Count not found, returning 0');
      return 0;
    } catch (e) {
      print('Error fetching comment count: $e');
      return 0;
    }
  }

  // ========== HELPER METHODS ==========

  // Helper methods for safe type conversion
  int _safeParseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }

  bool _safeParseBool(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is String) return value.toLowerCase() == 'true' || value == '1';
    if (value is int) return value == 1;
    return false;
  }

  // Clean reaction type (remove double 'l' typo from backend)
  String? _cleanReactionType(dynamic value) {
    if (value == null) return null;
    String reactionType = value.toString();
    
    // Fix backend typo: "llike" -> "like"
    if (reactionType == 'llike') {
      return 'like';
    }
    
    return reactionType;
  }

  // Parse reaction counts with proper type conversion
  Map<String, int> _parseReactionCounts(dynamic reactionCountsData) {
    if (reactionCountsData == null) return {};
    
    final Map<String, int> result = {};
    
    if (reactionCountsData is Map) {
      reactionCountsData.forEach((key, value) {
        if (value != null) {
          // Clean the key (fix typo)
          String cleanKey = key.toString();
          if (cleanKey == 'llike') cleanKey = 'like';
          
          // Convert value to int
          result[cleanKey] = _safeParseInt(value);
        }
      });
    }
    
    return result;
  }

  int _ensureInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0;
    if (value is double) return value.toInt();
    return 0;
  }

  // Helper methods for pagination
  bool _hasMorePages(Map<String, dynamic> pagination, int currentPage) {
    if (pagination['current_page'] != null && pagination['last_page'] != null) {
      return pagination['current_page'] < pagination['last_page'];
    }
    
    if (pagination['next_page_url'] != null) {
      return pagination['next_page_url'] != null;
    }
    
    // Fallback: assume there are more pages if we got comments
    return false;
  }

  int _getTotalFromPagination(Map<String, dynamic> pagination) {
    return _ensureInt(pagination['total'] ?? pagination['total_comments'] ?? 0);
  }

  /// Process comments to build nested structure
  List<Map<String, dynamic>> _processComments(List<dynamic> commentsData) {
  try {
    print('💬 ReelService: Processing ${commentsData.length} comments');
    
    final comments = List<Map<String, dynamic>>.from(commentsData);
    
    // Debug: Check the structure of first comment
    if (comments.isNotEmpty) {
      print('💬 ReelService: First comment structure: ${comments.first.keys}');
      print('💬 ReelService: First comment ID type: ${comments.first['id'].runtimeType}');
      print('💬 ReelService: First comment parent_id: ${comments.first['parent_id']}');
    }

    // If API already returns nested structure with replies, return as-is
    final firstComment = comments.isNotEmpty ? comments.first : null;
    if (firstComment != null && firstComment['replies'] is List) {
      print('💬 ReelService: API returned nested comments structure');
      // Ensure all IDs are properly typed
      return comments.map(_ensureProperTypes).toList();
    }
    
    print('💬 ReelService: Building nested structure from flat list');
    
    // Create a map for quick lookup
    final commentMap = <String, Map<String, dynamic>>{};
    final rootComments = <Map<String, dynamic>>[];
    
    // First pass: store all comments in map and ensure proper types
    for (final comment in comments) {
      final processedComment = _ensureProperTypes(comment);
      final commentId = processedComment['id'].toString();
      commentMap[commentId] = processedComment;
      
      // Initialize replies list if not present
      if (commentMap[commentId]!['replies'] == null) {
        commentMap[commentId]!['replies'] = <Map<String, dynamic>>[];
      }
    }
    
    // Second pass: organize hierarchy
    for (final comment in comments) {
      final processedComment = _ensureProperTypes(comment);
      final commentId = processedComment['id'].toString();
      final parentId = processedComment['parent_id']?.toString();
      
      if (parentId == null) {
        // This is a root comment
        rootComments.add(commentMap[commentId]!);
      } else if (commentMap.containsKey(parentId)) {
        // This is a reply, add it to parent's replies
        commentMap[parentId]!['replies'].add(commentMap[commentId]!);
      } else {
        // Orphaned reply (parent not found), treat as root
        print('⚠️ ReelService: Orphaned reply $commentId with parent $parentId');
        rootComments.add(commentMap[commentId]!);
      }
    }
    
    print('💬 ReelService: Built ${rootComments.length} root comments with nesting');
    
    // Debug: Check if replies are properly nested
    for (final comment in rootComments.take(3)) {
      final replies = comment['replies'] as List;
      print('💬 ReelService: Comment ${comment['id']} has ${replies.length} replies');
    }
    
    return rootComments; // Added this return statement
  } catch (e, stackTrace) {
    print('❌ ReelService: Error in _processComments: $e');
    print('❌ ReelService: Stack trace: $stackTrace');
    return []; // Return empty list on error
  }
}

  /// Helper to ensure proper data types in comments
  Map<String, dynamic> _ensureProperTypes(Map<String, dynamic> comment) {
    final processed = Map<String, dynamic>.from(comment);
    
    // Convert ID to int
    if (processed['id'] is String) {
      processed['id'] = int.tryParse(processed['id']) ?? processed['id'];
    }
    
    // Convert parent_id to int
    if (processed['parent_id'] is String) {
      processed['parent_id'] = int.tryParse(processed['parent_id']);
    } else if (processed['parent_id'] == null) {
      processed['parent_id'] = null;
    }
    
    // Convert counts to int
    processed['likes_count'] = _ensureInt(processed['likes_count']);
    processed['replies_count'] = _ensureInt(processed['replies_count']);
    
    // Ensure user data is properly typed
    if (processed['user'] is Map) {
      final user = Map<String, dynamic>.from(processed['user']);
      if (user['id'] is String) {
        user['id'] = int.tryParse(user['id']) ?? user['id'];
      }
      processed['user'] = user;
    }
    
    // Process voice note data if present
    if (processed['voice_note_url'] != null) {
      processed['voice_note_url'] = processed['voice_note_url'].toString();
      processed['voice_note_duration'] = _ensureInt(processed['voice_note_duration']);
    }
    
    // Process replies if they exist (nested comments)
    if (processed['replies'] is List) {
      processed['replies'] = (processed['replies'] as List)
          .map((reply) => _ensureProperTypes(reply as Map<String, dynamic>))
          .toList();
    } else {
      processed['replies'] = [];
    }
    
    return processed;
  }
}