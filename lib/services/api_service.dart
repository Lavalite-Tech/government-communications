import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/http.dart' as _dio;
import 'package:mash_social_media/models/reel_model.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import '../models/post_model.dart';
import 'package:path/path.dart' as path;
import 'package:path/path.dart' as path_lib;
import 'package:path/path.dart' as path_helper;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:path/path.dart' as path;
import '../providers/auth_provider.dart';
import 'package:flutter/services.dart';

class ApiService extends ChangeNotifier {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  static const MethodChannel _mediaStoreChannel = 
      MethodChannel('com.lavalite.mash_social_media/mediastore');

  String? _token;
  bool _isInitialized = false;

  bool get isAuthenticated => _token != null && _token!.isNotEmpty;
  bool get isInitialized => _isInitialized;

  ApiService() {
    _initializeService();
  }

  Future<void> _initializeService() async {
    await _loadToken();
    _isInitialized = true;
    notifyListeners();
  }

  void setToken(String? token) {
    _token = token?.isEmpty == true ? null : token;
    print('ApiService token set: ${_token != null ? "Present" : "Missing"}');
    notifyListeners();
  }

  Map<String, String> get _headers => {
        "Accept": "application/json",
        "Content-Type": "application/json",
        if (_token != null && _token!.isNotEmpty)
          "Authorization": "Bearer $_token",
      };

  Future<void> _loadToken() async {
    try {
      _token = await _storage.read(key: "auth_token");
      print('ApiService loaded token: ${_token != null ? "Present" : "Missing"}');
    } catch (e) {
      print('Error loading token in ApiService: $e');
      _token = null;
    }
  }

  // Method to sync token with storage (called by AuthProvider)
  Future<void> syncToken() async {
    await _loadToken();
  }

  Future<Map<String, dynamic>> recordPostView(String postId) async {
  try {
    print('🌐 Sending view record request for post: $postId');
    
    final response = await http.post(
      Uri.parse('$baseUrl/posts/$postId/record-view'),
      headers: _headers, // Use the existing _headers getter, not _getHeaders()
    );

    print('🌐 Response status code: ${response.statusCode}');
    print('🌐 Response body: ${response.body}');

    if (response.statusCode == 200) {
      final jsonResponse = json.decode(response.body);
      return jsonResponse;
    } else {
      throw Exception('Failed to record view. Status: ${response.statusCode}');
    }
  } catch (e) {
    print('🌐 Network error: $e');
    rethrow;
  }
}

  

  Future<List<PostModel>> getPosts({int page = 1}) async {
    // Ensure we have the latest token
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    try {
      final response = await http.get(
        Uri.parse("$baseUrl/posts?page=$page"), 
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        
        // Add this debugging
        print('=== API RESPONSE DEBUG ===');
        print('Raw response: ${response.body}');
        print('Parsed data: $data');
        if (data['data'] != null && data['data']['data'] != null) {
          print('First post data: ${data['data']['data'].isNotEmpty ? data['data']['data'][0] : 'No posts'}');
        }
        print('=========================');
        
        if (data['status'] == 'success') {
          return (data['data']['data'] as List)
              .map((postData) => PostModel.fromJson(postData))
              .toList();
        }
      } else if (response.statusCode == 401) {
        // Token might be expired, clear it
        _token = null;
        await _storage.delete(key: "auth_token");
        throw Exception("Session expired");
      }

      throw Exception("Failed to load posts: ${response.statusCode}");
    } catch (e) {
      print('GetPosts error: $e');
      rethrow;
    }
  }

  

  // IMPORTANT: Update your createPost method to use path_helper instead of path
Future<PostModel> createPost({
  String? content,
  String? mediaPath,
  List<int>? mediaBytes,
  String? mediaFileName,
  String? mediaType,
  String? pollQuestion,
  List<String>? pollOptions,
}) async {
  // Ensure we have the latest token
  if (!_isInitialized) {
    await _initializeService();
  }

  if (!isAuthenticated) {
    throw Exception("User not authenticated");
  }

  var request = http.MultipartRequest("POST", Uri.parse("$baseUrl/posts"));
  
  // Add headers (excluding Content-Type as it's set automatically for multipart)
  Map<String, String> headers = {
    "Accept": "application/json",
    if (_token != null && _token!.isNotEmpty)
      "Authorization": "Bearer $_token",
  };
  request.headers.addAll(headers);

  if (content != null) request.fields["content"] = content;
  if (mediaType != null) request.fields["media_type"] = mediaType;
  if (pollQuestion != null) request.fields["poll_question"] = pollQuestion;

  if (pollOptions != null) {
    for (int i = 0; i < pollOptions.length; i++) {
      request.fields["poll_options[$i]"] = pollOptions[i];
    }
  }
  
  // Handle media upload using bytes (preferred method)
  if (mediaBytes != null && mediaFileName != null) {
    try {
      print('=== FILE PROCESSING DEBUG (BYTES) ===');
      print('Media bytes length: ${mediaBytes.length}');
      print('Media filename: $mediaFileName');

      var multipartFile = http.MultipartFile.fromBytes(
        "media",
        mediaBytes,
        filename: mediaFileName,
      );
      
      request.files.add(multipartFile);
      print('Successfully added multipart file from bytes');
      print('====================================');
      
    } catch (e, stackTrace) {
      print('=== FILE PROCESSING ERROR (BYTES) ===');
      print('Error: $e');
      print('Stack trace: $stackTrace');
      print('====================================');
      throw Exception("Failed to process media bytes: $e");
    }
  }
  // Fallback to path-based approach (legacy support)
  else if (mediaPath != null && mediaPath.isNotEmpty) {
    try {
      print('=== FILE PROCESSING DEBUG (PATH - FALLBACK) ===');
      print('Original media path: $mediaPath');
      
      File originalFile = File(mediaPath);
      bool originalExists = await originalFile.exists();
      print('Original file exists: $originalExists');
      
      if (!originalExists) {
        print('ERROR: Original file does not exist!');
        throw Exception("Selected file no longer exists at: $mediaPath");
      }

      List<int> fileBytes = await originalFile.readAsBytes();
      print('Successfully read ${fileBytes.length} bytes');

      // USE path_helper HERE instead of path
      String fileName = path_helper.basename(mediaPath);
      print('File name: $fileName');

      var multipartFile = http.MultipartFile.fromBytes(
        "media",
        fileBytes,
        filename: fileName,
      );
      
      request.files.add(multipartFile);
      print('Successfully added multipart file');
      print('=============================================');
      
    } catch (e, stackTrace) {
      print('=== FILE PROCESSING ERROR (PATH) ===');
      print('Error: $e');
      print('Stack trace: $stackTrace');
      print('===================================');
      throw Exception("Failed to process media file: $e");
    }
  }

  try {
    print('=== HTTP REQUEST DEBUG ===');
    print('Request URL: ${request.url}');
    print('Request headers: ${request.headers}');
    print('Request fields: ${request.fields}');
    print('Request files: ${request.files.map((f) => '${f.field}: ${f.filename}')}');
    
    var streamedResponse = await request.send();
    var response = await http.Response.fromStream(streamedResponse);
    
    print('Response status: ${response.statusCode}');
    print('Response body: ${response.body}');
    print('==========================');

    if (response.statusCode == 201) {
      final data = jsonDecode(response.body);
      if (data["status"] == "success") {
        return PostModel.fromJson(data["data"]);
      }
    } else if (response.statusCode == 401) {
      // Token might be expired, clear it
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    }

    throw Exception("Failed to create post: ${response.body}");
    
  } catch (e) {
    print('=== HTTP REQUEST ERROR ===');
    print('Error: $e');
    print('==========================');
    rethrow;
  }
}

  

  Future<Map<String, dynamic>> getUserProfile(String userId) async {
  try {
    print('🌐 Fetching user profile for ID: $userId');
    
    final response = await http.get(
      Uri.parse('$baseUrl/users/$userId'),
      headers: _headers, // Use the existing _headers getter
    );

    print('🌐 User profile response status: ${response.statusCode}');
    print('🌐 User profile response body: ${response.body}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to load user profile: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error fetching user profile: $e');
    rethrow;
  }
}

Future<Map<String, dynamic>> getUserPosts(String userId, {int page = 1}) async {
  try {
    print('🌐 Fetching user posts for ID: $userId, page: $page');
    
    final response = await http.get(
      Uri.parse('$baseUrl/users/$userId/posts?page=$page'),
      headers: _headers, // Use the existing _headers getter
    );

    print('🌐 User posts response status: ${response.statusCode}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to load user posts: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error fetching user posts: $e');
    rethrow;
  }
}

Future<Map<String, dynamic>> toggleFollow(String userId) async {
  try {
    print('🌐 Toggling follow for user ID: $userId');
    
    final response = await http.post(
      Uri.parse('$baseUrl/users/$userId/follow'),
      headers: _headers, // Use the existing _headers getter
    );

    print('🌐 Toggle follow response status: ${response.statusCode}');
    print('🌐 Toggle follow response body: ${response.body}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to toggle follow: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error toggling follow: $e');
    rethrow;
  }
}

Future<Map<String, dynamic>> getFollowers(String userId, {int page = 1}) async {
  try {
    final response = await http.get(
      Uri.parse('$baseUrl/users/$userId/followers?page=$page'),
      headers: _headers, // Use the existing _headers getter
    );

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to load followers: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error fetching followers: $e');
    rethrow;
  }
}

Future<Map<String, dynamic>> getFollowing(String userId, {int page = 1}) async {
  try {
    final response = await http.get(
      Uri.parse('$baseUrl/users/$userId/following?page=$page'),
      headers: _headers, // Use the existing _headers getter
    );

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to load following: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error fetching following: $e');
    rethrow;
  }
}

// Update your voteOnPoll method in ApiService

Future<Map<String, dynamic>> voteOnPoll(String postId, String optionId) async {
  try {
    final response = await http.post(
      Uri.parse('$baseUrl/posts/$postId/vote/$optionId'),
      headers: _headers,
    );

    print('Vote response status: ${response.statusCode}');
    print('Vote response body: ${response.body}');

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return {
        'success': data['status'] == 'success',
        'message': data['message'],
        'data': data['data'], // Include the poll data
      };
    } else if (response.statusCode == 422) {
      // Handle already voted case
      final data = jsonDecode(response.body);
      return {
        'success': false,
        'message': data['message'] ?? 'You have already voted on this poll',
      };
    } else {
      return {
        'success': false,
        'message': 'Failed to vote. Status: ${response.statusCode}',
      };
    }
  } catch (e) {
    print('Vote error: $e');
    return {
      'success': false,
      'message': 'Error: $e',
    };
  }
}

  Future<void> clearToken() async {
    _token = null;
    await _storage.delete(key: "auth_token");
    notifyListeners();
  }

  



Future<Map<String, dynamic>> searchUsers(String query) async {
  try {
    final response = await http.get(
      Uri.parse('$baseUrl/users/search?q=${Uri.encodeComponent(query)}'),
      headers: _headers, // Use the existing _headers getter
    );

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to search users: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error searching users: $e');
    rethrow;
  }
}

Future<Map<String, dynamic>> getFollowStatus(String userId) async {
  try {
    final response = await http.get(
      Uri.parse('$baseUrl/users/$userId/follow-status'),
      headers: _headers, // Use the existing _headers getter
    );

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to get follow status: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error getting follow status: $e');
    rethrow;
  }
}

// Update profile
Future<Map<String, dynamic>> updateProfile({
  String? name,
  String? surname,
  String? username,
  String? bio,
  String? phoneNumber,
  String? gender,
  int? age,
  List<int>? profileImageBytes,
  String? profileImageFileName,
  List<int>? coverImageBytes,
  String? coverImageFileName,
}) async {
  try {
    var request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/profile/update'),
    );

    // Add headers (excluding Content-Type for multipart)
    Map<String, String> headers = {
      "Accept": "application/json",
      if (_token != null && _token!.isNotEmpty)
        "Authorization": "Bearer $_token",
    };
    request.headers.addAll(headers);

    // Add text fields
    if (name != null) request.fields['name'] = name;
    if (surname != null) request.fields['surname'] = surname;
    if (username != null) request.fields['username'] = username;
    if (bio != null) request.fields['bio'] = bio;
    if (phoneNumber != null) request.fields['phone_number'] = phoneNumber;
    if (gender != null) request.fields['gender'] = gender;
    if (age != null) request.fields['age'] = age.toString();

    // Add profile image
    if (profileImageBytes != null && profileImageFileName != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'profile_image',
          profileImageBytes,
          filename: profileImageFileName,
        ),
      );
    }

    // Add cover image
    if (coverImageBytes != null && coverImageFileName != null) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'cover_image',
          coverImageBytes,
          filename: coverImageFileName,
        ),
      );
    }

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    print('🌐 Update profile response status: ${response.statusCode}');
    print('🌐 Update profile response body: ${response.body}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to update profile: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error updating profile: $e');
    rethrow;
  }
}

Future<bool> _verifyToken() async {
  try {
    if (_token == null || _token!.isEmpty) {
      print('🔐 Token is null or empty');
      return false;
    }

    // Try to make a simple request to verify token
    final response = await http.get(
      Uri.parse('$baseUrl/me'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      print('🔐 Token is valid');
      return true;
    } else {
      print('🔐 Token verification failed: ${response.statusCode}');
      return false;
    }
  } catch (e) {
    print('🔐 Token verification error: $e');
    return false;
  }
}

  Future<Map<String, dynamic>> deletePost(String postId) async {
  try {
    print('🗑️ Starting delete process for post: $postId');
    
    // Ensure service is initialized
    if (!_isInitialized) {
      await _initializeService();
    }
    
    if (!isAuthenticated) {
      throw Exception("User not authenticated - no token available");
    }

    // Verify token with a simple test request
    final testResponse = await http.get(
      Uri.parse('$baseUrl/me'),
      headers: _headers,
    );

    if (testResponse.statusCode != 200) {
      print('🔐 Token verification failed: ${testResponse.statusCode}');
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired. Please login again.");
    }

    print('🗑️ Sending delete request for post: $postId');
    
    final response = await http.delete(
      Uri.parse('$baseUrl/posts/$postId'),
      headers: _headers,
    );

    print('🗑️ Delete response status: ${response.statusCode}');
    print('🗑️ Delete response body: ${response.body}');

    if (response.statusCode == 200) {
      final jsonResponse = json.decode(response.body);
      return jsonResponse;
    } else if (response.statusCode == 401) {
      print('🔐 Token expired - clearing token');
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired. Please login again.");
    } else if (response.statusCode == 403) {
      final errorResponse = json.decode(response.body);
      throw Exception("Access denied: ${errorResponse['message'] ?? 'You do not have permission to delete this post'}");
    } else if (response.statusCode == 404) {
      throw Exception("Post not found or already deleted");
    } else {
      final errorResponse = json.decode(response.body);
      throw Exception(errorResponse['message'] ?? 'Failed to delete post: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error deleting post: $e');
    rethrow;
  }

}

/// Add a reply to a comment
Future<Map<String, dynamic>> addCommentReply(String commentId, String content) async {
  try {
    print('💬 Adding reply to comment: $commentId');
    
    // Ensure we have the latest token
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.post(
      Uri.parse('$baseUrl/comments/$commentId/replies'),
      headers: _headers,
      body: json.encode({'content': content}),
    );

    print('💬 Add reply response status: ${response.statusCode}');
    print('💬 Add reply response body: ${response.body}');

    if (response.statusCode == 201 || response.statusCode == 200) {
      final data = json.decode(response.body);
      return {
        'status': 'success',
        'data': data['data'],
        'message': data['message'] ?? 'Reply added successfully',
      };
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      final errorData = json.decode(response.body);
      throw Exception(errorData['message'] ?? 'Failed to add reply');
    }
  } catch (e) {
    print('❌ Error adding reply: $e');
    rethrow;
  }
}

/// Toggle like on a comment
Future<Map<String, dynamic>> toggleCommentLike(String commentId) async {
  try {
    print('❤️ Toggling like for comment: $commentId');
    
    // Ensure we have the latest token
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.post(
      Uri.parse('$baseUrl/comments/$commentId/like'),
      headers: _headers,
    );

    print('❤️ Toggle comment like response status: ${response.statusCode}');
    print('❤️ Toggle comment like response body: ${response.body}');

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return {
        'status': 'success',
        'data': data['data'],
        'message': data['message'] ?? 'Like toggled successfully',
      };
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      final errorData = json.decode(response.body);
      throw Exception(errorData['message'] ?? 'Failed to toggle like');
    }
  } catch (e) {
    print('❌ Error toggling comment like: $e');
    rethrow;
  }
}

/// Get comment details with replies
Future<Map<String, dynamic>> getCommentDetails(String commentId) async {
  try {
    print('💬 Fetching comment details: $commentId');
    
    // Ensure we have the latest token
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.get(
      Uri.parse('$baseUrl/comments/$commentId'),
      headers: _headers,
    );

    print('💬 Comment details response status: ${response.statusCode}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to fetch comment details: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error fetching comment details: $e');
    rethrow;
  }
}

/// Delete a comment
Future<Map<String, dynamic>> deleteComment(String commentId) async {
  try {
    print('🗑️ Deleting comment: $commentId');
    
    // Ensure we have the latest token
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.delete(
      Uri.parse('$baseUrl/comments/$commentId'),
      headers: _headers,
    );

    print('🗑️ Delete comment response status: ${response.statusCode}');

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return {
        'status': 'success',
        'message': data['message'] ?? 'Comment deleted successfully',
      };
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else if (response.statusCode == 403) {
      throw Exception("You don't have permission to delete this comment");
    } else {
      final errorData = json.decode(response.body);
      throw Exception(errorData['message'] ?? 'Failed to delete comment');
    }
  } catch (e) {
    print('❌ Error deleting comment: $e');
    rethrow;
  }
}

Future<Map<String, dynamic>> checkFollowStatus(String userId) async {
  try {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.get(
      Uri.parse('$baseUrl/users/$userId/follow-status'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to check follow status: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error checking follow status: $e');
    rethrow;
  }
}

// Download media file
Future<String> downloadMedia(String mediaUrl, String fileName) async {
    try {
      print('📥 Starting download: $mediaUrl');
      print('📥 Target filename: $fileName');
      
      // Step 1: Download the file content
      final response = await http.get(Uri.parse(mediaUrl));
      
      if (response.statusCode != 200) {
        throw Exception('Failed to download media: ${response.statusCode}');
      }
      
      final bytes = response.bodyBytes;
      print('✅ Downloaded ${bytes.length} bytes');
      
      // Step 2: Save to temporary location first
      final Directory tempDir = await getTemporaryDirectory();
      final String tempPath = '${tempDir.path}/$fileName';
      final File tempFile = File(tempPath);
      
      await tempFile.writeAsBytes(bytes);
      print('✅ Temporary file created: $tempPath');
      
      // Verify temp file exists
      if (!await tempFile.exists()) {
        throw Exception('Failed to create temporary file');
      }
      
      // Step 3: Determine media type and MIME type
      final extension = path.extension(fileName).toLowerCase();
      final Map<String, String> typeInfo = _getMediaTypeInfo(extension);
      
      print('📂 Media type: ${typeInfo['type']}');
      print('📂 MIME type: ${typeInfo['mimeType']}');
      
      // Step 4: Use MediaStore helper to save properly
      final String savedUri = await _saveToMediaStore(
        tempPath,
        fileName,
        typeInfo['type']!,
        typeInfo['mimeType']!,
      );
      
      // Step 5: Clean up temporary file
      try {
        await tempFile.delete();
        print('🗑️ Temporary file deleted');
      } catch (e) {
        print('⚠️ Could not delete temp file: $e');
      }
      
      print('✅ Media saved successfully: $savedUri');
      return savedUri;
      
    } catch (e) {
      print('❌ Error downloading media: $e');
      rethrow;
    }
  }

  Map<String, String> _getMediaTypeInfo(String extension) {
    switch (extension) {
      // Images
      case '.jpg':
      case '.jpeg':
        return {'type': 'image', 'mimeType': 'image/jpeg'};
      case '.png':
        return {'type': 'image', 'mimeType': 'image/png'};
      case '.gif':
        return {'type': 'image', 'mimeType': 'image/gif'};
      case '.webp':
        return {'type': 'image', 'mimeType': 'image/webp'};
      
      // Videos
      case '.mp4':
        return {'type': 'video', 'mimeType': 'video/mp4'};
      case '.mov':
        return {'type': 'video', 'mimeType': 'video/quicktime'};
      case '.avi':
        return {'type': 'video', 'mimeType': 'video/x-msvideo'};
      case '.mkv':
        return {'type': 'video', 'mimeType': 'video/x-matroska'};
      case '.webm':
        return {'type': 'video', 'mimeType': 'video/webm'};
      
      // Audio
      case '.mp3':
        return {'type': 'audio', 'mimeType': 'audio/mpeg'};
      case '.m4a':
        return {'type': 'audio', 'mimeType': 'audio/mp4'};
      case '.wav':
        return {'type': 'audio', 'mimeType': 'audio/wav'};
      case '.aac':
        return {'type': 'audio', 'mimeType': 'audio/aac'};
      
      default:
        return {'type': 'file', 'mimeType': 'application/octet-stream'};
    }
  }

/// Determine media type from file extension
String _getMediaTypeFromExtension(String extension) {
  switch (extension) {
    // Images
    case '.jpg':
    case '.jpeg':
    case '.png':
    case '.gif':
    case '.webp':
    case '.bmp':
      return 'image';
    
    // Videos
    case '.mp4':
    case '.mov':
    case '.avi':
    case '.mkv':
    case '.webm':
    case '.3gp':
      return 'video';
    
    // Audio
    case '.mp3':
    case '.m4a':
    case '.wav':
    case '.aac':
    case '.ogg':
    case '.flac':
      return 'audio';
    
    default:
      return 'file';
  }
}

/// Save file using MediaStore API (Android 10+)
/// ✅ This is Google Play compliant
Future<String> _saveToMediaStore(
    String filePath,
    String fileName,
    String mediaType,
    String mimeType,
  ) async {
    try {
      print('📱 Calling MediaStore helper...');
      print('📱 File: $filePath');
      print('📱 Type: $mediaType');
      print('📱 MIME: $mimeType');
      
      if (!Platform.isAndroid) {
        // For iOS, just return the file path
        print('📱 iOS detected - using file path');
        return filePath;
      }
      
      // Call the appropriate MediaStore method based on type
      final String methodName;
      switch (mediaType) {
        case 'image':
          methodName = 'saveImageToMediaStore';
          break;
        case 'video':
          methodName = 'saveVideoToMediaStore';
          break;
        case 'audio':
          methodName = 'saveAudioToMediaStore';
          break;
        default:
          throw Exception('Unsupported media type: $mediaType');
      }
      
      final result = await _mediaStoreChannel.invokeMethod(methodName, {
        'filePath': filePath,
        'fileName': fileName,
        'mimeType': mimeType,
      });
      
      if (result is String) {
        print('✅ MediaStore saved: $result');
        return result;
      } else {
        throw Exception('Invalid response from MediaStore helper');
      }
      
    } on PlatformException catch (e) {
      print('❌ MediaStore error: ${e.message}');
      throw Exception('Failed to save to MediaStore: ${e.message}');
    } catch (e) {
      print('❌ Unexpected error: $e');
      rethrow;
    }
  }

/// Save file via MediaStore API (Android 10+)
/// This uses the ContentResolver and MediaStore APIs
Future<String> _saveViaMediaStore(
  List<int> bytes,
  String fileName,
  String mediaType,
) async {
  try {
    // For now, use a temporary file approach that's compatible with MediaStore
    // The actual MediaStore insertion happens at the native level
    
    final Directory appDir = await getApplicationDocumentsDirectory();
    final String tempPath = '${appDir.path}/$fileName';
    final File tempFile = File(tempPath);
    
    await tempFile.writeAsBytes(bytes);
    print('✅ Temporary file created: $tempPath');
    
    // Get the appropriate media directory based on type
    final String? mediaDir = await _getMediaDirectory(mediaType);
    
    if (mediaDir == null) {
      throw Exception('Could not determine media directory for type: $mediaType');
    }
    
    // Create final directory structure
    final Directory finalDir = Directory(mediaDir);
    if (!await finalDir.exists()) {
      await finalDir.create(recursive: true);
    }
    
    final String finalPath = '$mediaDir/$fileName';
    final File finalFile = File(finalPath);
    
    // Copy to final location (this will trigger MediaStore scanning)
    await tempFile.copy(finalPath);
    await tempFile.delete(); // Clean up temp file
    
    print('✅ Media saved to: $finalPath');
    
    // Trigger media scanner to add to MediaStore
    await _triggerMediaScanner(finalPath);
    
    return finalPath;
    
  } catch (e) {
    print('❌ Error in _saveViaMediaStore: $e');
    rethrow;
  }
}

/// Get appropriate media directory based on type
Future<String?> _getMediaDirectory(String mediaType) async {
  try {
    Directory? baseDir;
    String subFolder;
    
    switch (mediaType) {
      case 'image':
        baseDir = await getExternalStorageDirectory();
        subFolder = 'Pictures/Mash';
        break;
      case 'video':
        baseDir = await getExternalStorageDirectory();
        subFolder = 'Movies/Mash';
        break;
      case 'audio':
        baseDir = await getExternalStorageDirectory();
        subFolder = 'Music/Mash';
        break;
      default:
        baseDir = await getExternalStorageDirectory();
        subFolder = 'Download/Mash';
    }
    
    if (baseDir == null) return null;
    
    // Navigate to the public directory
    // /storage/emulated/0/Android/data/com.yourapp/files -> /storage/emulated/0/
    final String basePath = baseDir.path.split('Android')[0];
    return '$basePath$subFolder';
    
  } catch (e) {
    print('❌ Error getting media directory: $e');
    return null;
  }
}

/// Trigger Android's MediaScanner to index the file
/// This makes it visible in gallery/file manager apps
Future<void> _triggerMediaScanner(String filePath) async {
  try {
    // On Android, files saved to public directories are automatically scanned
    // But we can explicitly trigger it if needed using platform channels
    print('📡 Media scanner will automatically index: $filePath');
    
    // Note: If you need explicit scanning, you can implement a platform channel here
    // that calls MediaScannerConnection.scanFile() on the Android side
    
  } catch (e) {
    print('⚠️ Media scanner trigger warning: $e');
    // Non-critical error, file is still saved
  }
}

/// Legacy Android storage (Android 9 and below)
Future<String> _saveLegacyAndroid(
  List<int> bytes,
  String fileName,
  String mediaType,
) async {
  try {
    print('📱 Using legacy storage for Android 9 and below');
    
    final directory = await getExternalStorageDirectory();
    if (directory == null) {
      throw Exception('Could not access storage directory');
    }
    
    // Create app-specific folder
    String folderPath;
    switch (mediaType) {
      case 'image':
        folderPath = '${directory.path}/Pictures/Mash';
        break;
      case 'video':
        folderPath = '${directory.path}/Movies/Mash';
        break;
      case 'audio':
        folderPath = '${directory.path}/Music/Mash';
        break;
      default:
        folderPath = '${directory.path}/Download/Mash';
    }
    
    final folder = Directory(folderPath);
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    
    final filePath = '$folderPath/$fileName';
    final file = File(filePath);
    await file.writeAsBytes(bytes);
    
    print('✅ Legacy save complete: $filePath');
    return filePath;
    
  } catch (e) {
    print('❌ Error in legacy save: $e');
    rethrow;
  }
}

/// Save to iOS files
Future<String> _saveToIOSFiles(List<int> bytes, String fileName) async {
  try {
    print('📱 Saving for iOS');
    
    final directory = await getApplicationDocumentsDirectory();
    final filePath = '${directory.path}/$fileName';
    
    final file = File(filePath);
    await file.writeAsBytes(bytes);
    
    print('✅ iOS save complete: $filePath');
    return filePath;
    
  } catch (e) {
    print('❌ Error saving to iOS: $e');
    rethrow;
  }
}

// Get shareable post link
Future<Map<String, dynamic>> getPostShareLink(String postId) async {
  try {
    // Generate deep link for the post
    final shareLink = '$baseUrl/share/post/$postId';
    
    return {
      'success': true,
      'link': shareLink,
      'message': 'Share link generated successfully',
    };
  } catch (e) {
    print('❌ Error generating share link: $e');
    return {
      'success': false,
      'message': 'Failed to generate share link: $e',
    };
  }
}

// Get list of users to share with (followers/following)
Future<Map<String, dynamic>> getUsersToShareWith() async {
  try {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    // Get current user's following list
    final response = await http.get(
      Uri.parse('$baseUrl/me'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      final userData = json.decode(response.body);
      final userId = userData['id'].toString();
      
      // Get following list
      final followingResponse = await http.get(
        Uri.parse('$baseUrl/users/$userId/following'),
        headers: _headers,
      );
      
      if (followingResponse.statusCode == 200) {
        return json.decode(followingResponse.body) as Map<String, dynamic>;
      }
    }
    
    throw Exception('Failed to get users to share with');
  } catch (e) {
    print('❌ Error getting users to share with: $e');
    rethrow;
  }
}

// Add this to your ApiService class
Future<Map<String, dynamic>> getPost(String postId) async {
  try {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.get(
      Uri.parse('$baseUrl/posts/$postId'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to load post: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error fetching post: $e');
    rethrow;
  }
}

// Add this to your ApiService class

Future<Map<String, dynamic>> getLikedPosts({int page = 1}) async {
  try {
    print('🌐 Fetching liked posts for current user, page: $page');
    
    final response = await http.get(
      Uri.parse('$baseUrl/user/liked-posts?page=$page'),
      headers: _headers,
    );

    print('🌐 Liked posts response status: ${response.statusCode}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to load liked posts: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error fetching liked posts: $e');
    rethrow;
  }
}


String? _csrfToken;

Future<void> _ensureCsrfToken() async {
  if (_csrfToken == null) {
    await _refreshCsrfToken();
  }
}

Future<void> _refreshCsrfToken() async {
  try {
    print('🔄 Refreshing CSRF token...');
    
    // For Laravel Sanctum, get CSRF cookie from sanctum/csrf-cookie endpoint
    final response = await http.get(
      Uri.parse('$baseUrl/sanctum/csrf-cookie'),
      headers: {
        'Accept': 'application/json',
        'X-Requested-With': 'XMLHttpRequest',
      },
    );
    
    if (response.statusCode == 204) {
      // Extract CSRF token from cookies
      final cookies = response.headers['set-cookie'];
      if (cookies != null) {
        final match = RegExp(r'XSRF-TOKEN=([^;]+)').firstMatch(cookies);
        if (match != null) {
          _csrfToken = Uri.decodeComponent(match.group(1)!);
          print('✅ CSRF token refreshed: ${_csrfToken!.substring(0, 20)}...');
        }
      }
    }
    
    // If we still don't have a token, try alternative method
    if (_csrfToken == null) {
      await _getCsrfTokenFromApp();
    }
    
  } catch (e) {
    print('❌ Error refreshing CSRF token: $e');
    await _getCsrfTokenFromApp();
  }
}

Future<void> _getCsrfTokenFromApp() async {
  try {
    // Alternative: Get CSRF token from main app endpoint
    final response = await http.get(
      Uri.parse(baseUrl),
      headers: {
        'Accept': 'application/json',
        'X-Requested-With': 'XMLHttpRequest',
      },
    );
    
    if (response.statusCode == 200) {
      // Look for CSRF token in response headers or body
      final cookies = response.headers['set-cookie'];
      if (cookies != null) {
        final match = RegExp(r'XSRF-TOKEN=([^;]+)').firstMatch(cookies);
        if (match != null) {
          _csrfToken = Uri.decodeComponent(match.group(1)!);
          print('✅ CSRF token obtained from app: ${_csrfToken!.substring(0, 20)}...');
        }
      }
    }
  } catch (e) {
    print('❌ Error getting CSRF token from app: $e');
  }
}

  /// Get personalized feed (using algorithm)
Future<List<PostModel>> getPersonalizedFeed({int page = 1, int perPage = 20}) async {
  try {
    final response = await http.get(
      Uri.parse('$baseUrl/feed/personalized?page=$page&per_page=$perPage'),
      headers: {
        'Authorization': 'Bearer $_token',
        'Accept': 'application/json',
      },
    );

    print('📊 Personalized Feed Response: ${response.statusCode}');

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      
      if (data['status'] == 'success') {
        final postsData = data['data']['posts'] as List;
        return postsData.map((json) => PostModel.fromJson(json)).toList();
      }
    }
    
    return [];
  } catch (e) {
    print('❌ Error getting personalized feed: $e');
    return [];
  }
}

/// Get personalized reels feed
Future<List<ReelModel>> getPersonalizedReels({int page = 1, int perPage = 20}) async {
  try {
    final response = await http.get(
      Uri.parse('$baseUrl/feed/personalized/reels?page=$page&per_page=$perPage'),
      headers: {
        'Authorization': 'Bearer $_token',
        'Accept': 'application/json',
      },
    );

    print('📊 Personalized Reels Response: ${response.statusCode}');

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      
      if (data['status'] == 'success') {
        final reelsData = data['data']['reels'] as List;
        return reelsData.map((json) => ReelModel.fromJson(json)).toList();
      }
    }
    
    return [];
  } catch (e) {
    print('❌ Error getting personalized reels: $e');
    return [];
  }
}

/// Get user's following IDs (for client-side algorithm backup)
Future<List<String>> getFollowingIds() async {
  try {
    final response = await http.get(
      Uri.parse('$baseUrl/feed/following-ids'),
      headers: {
        'Authorization': 'Bearer $_token',
        'Accept': 'application/json',
      },
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      
      if (data['status'] == 'success') {
        final ids = data['data'] as List;
        return ids.map((id) => id.toString()).toList();
      }
    }
    
    return [];
  } catch (e) {
    print('❌ Error getting following IDs: $e');
    return [];
  }
}

/// Get feed statistics
// Future<Map<String, dynamic>> getFeedStats() async {
//   try {
//     final response = await http.get(
//       Uri.parse('$baseUrl/feed/stats'),
//       headers: {
//         'Authorization': 'Bearer $_token',
//         'Accept': 'application/json',
//       },
//     );

//     if (response.statusCode == 200) {
//       final data = json.decode(response.body);
      
//       if (data['status'] == 'success') {
//         return data['data'];
//       }
//     }
    
//     return {};
//   } catch (e) {
//     print('❌ Error getting feed stats: $e');
//     return {};
//   }
// }


  /// Get feed statistics and algorithm insights
  Future<Map<String, dynamic>> getFeedStats() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/feed/stats'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
      );

      print('📊 Feed Stats Response - Status: ${response.statusCode}');
      print('📊 Feed Stats Response - Body: ${response.body}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'stats': data['data'],
        };
      }
      
      return {
        'success': false,
        'error': 'Failed to load feed stats',
      };
    } catch (e) {
      print('❌ Error getting feed stats: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Get algorithm insights for transparency
  Future<Map<String, dynamic>> getAlgorithmInsights() async {
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/feed/insights'),
        headers: {
          'Authorization': 'Bearer $_token',
          'Accept': 'application/json',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'insights': data['data'],
        };
      }
      
      return {
        'success': false,
        'error': 'Failed to load insights',
      };
    } catch (e) {
      print('❌ Error getting algorithm insights: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Schedule a post for later publishing
Future<Map<String, dynamic>> schedulePost({
  String? content,
  List<int>? mediaBytes,
  String? mediaFileName,
  String? mediaType,
  String? pollQuestion,
  List<String>? pollOptions,
  required DateTime scheduledAt,
}) async {
  if (!_isInitialized) {
    await _initializeService();
  }

  if (!isAuthenticated) {
    throw Exception("User not authenticated");
  }

  var request = http.MultipartRequest(
    "POST",
    Uri.parse("$baseUrl/scheduled-posts"),
  );

  Map<String, String> headers = {
    "Accept": "application/json",
    if (_token != null && _token!.isNotEmpty)
      "Authorization": "Bearer $_token",
  };
  request.headers.addAll(headers);

  if (content != null) request.fields["content"] = content;
  if (mediaType != null) request.fields["media_type"] = mediaType;
  if (pollQuestion != null) request.fields["poll_question"] = pollQuestion;

  // 🔥 Convert to UTC (important)
  final utcDate = scheduledAt.toUtc().toIso8601String();

  print('🕐 Local selected: $scheduledAt');
  print('🌍 Sending UTC: $utcDate');
  print('🕒 Offset: ${scheduledAt.timeZoneOffset}');

  request.fields["scheduled_at"] = utcDate;

  // Poll options
  if (pollOptions != null) {
    for (int i = 0; i < pollOptions.length; i++) {
      request.fields["poll_options[$i]"] = pollOptions[i];
    }
  }

  // Media upload
  if (mediaBytes != null && mediaFileName != null) {
    try {
      var multipartFile = http.MultipartFile.fromBytes(
        "media",
        mediaBytes,
        filename: mediaFileName,
      );
      request.files.add(multipartFile);
    } catch (e) {
      throw Exception("Failed to process media: $e");
    }
  }

  try {
    print('📤 Sending schedule request...');
    var streamedResponse = await request.send();
    var response = await http.Response.fromStream(streamedResponse);

    print('📥 Response code: ${response.statusCode}');
    print('📥 Response body: ${response.body}');

    if (response.statusCode == 201) {
      return json.decode(response.body);
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      final errorData = json.decode(response.body);
      throw Exception(errorData['message'] ?? 'Failed to schedule post');
    }
  } catch (e) {
    print('❌ Error scheduling post: $e');
    rethrow;
  }
}


/// Get user's scheduled posts
Future<Map<String, dynamic>> getScheduledPosts({int page = 1}) async {
  try {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.get(
      Uri.parse('$baseUrl/scheduled-posts?page=$page'),
      headers: _headers,
    );

    print('Get scheduled posts response: ${response.statusCode}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to load scheduled posts');
    }
  } catch (e) {
    print('Error fetching scheduled posts: $e');
    rethrow;
  }
}

/// Update a scheduled post
Future<Map<String, dynamic>> updateScheduledPost(
  String postId, {
  String? content,
  DateTime? scheduledAt,
}) async {
  if (!_isInitialized) {
    await _initializeService();
  }

  if (!isAuthenticated) {
    throw Exception("User not authenticated");
  }

  Map<String, dynamic> body = {};

  if (content != null) body['content'] = content;

  if (scheduledAt != null) {
    final utcDate = scheduledAt.toUtc().toIso8601String();
    body['scheduled_at'] = utcDate;

    print("🕐 Update local: $scheduledAt");
    print("🌍 Update UTC sent: $utcDate");
  }

  try {
    final response = await http.put(
      Uri.parse('$baseUrl/scheduled-posts/$postId'),
      headers: _headers,
      body: json.encode(body),
    );

    print('📥 Update response: ${response.statusCode}');
    print('📥 Body: ${response.body}');

    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      final errorData = json.decode(response.body);
      throw Exception(errorData['message'] ?? 'Failed to update scheduled post');
    }
  } catch (e) {
    print('❌ Error updating scheduled post: $e');
    rethrow;
  }
}


/// Cancel a scheduled post
Future<Map<String, dynamic>> cancelScheduledPost(String postId) async {
  try {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.delete(
      Uri.parse('$baseUrl/scheduled-posts/$postId'),
      headers: _headers,
    );

    print('Cancel scheduled post response: ${response.statusCode}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      final errorData = json.decode(response.body);
      throw Exception(errorData['message'] ?? 'Failed to cancel scheduled post');
    }
  } catch (e) {
    print('Error canceling scheduled post: $e');
    rethrow;
  }
}

/// Get scheduling statistics
Future<Map<String, dynamic>> getSchedulingStats() async {
  try {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.get(
      Uri.parse('$baseUrl/scheduled-posts/stats'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to load scheduling stats');
    }
  } catch (e) {
    print('Error fetching scheduling stats: $e');
    rethrow;
  }
}


Future<Map<String, dynamic>> reportPost({
  required String postId,
  required String reason,
  String? additionalInfo,
}) async {
  try {
    print('📢 Reporting post: $postId for reason: $reason');
    
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.post(
      Uri.parse('$baseUrl/posts/$postId/report'),
      headers: _headers,
      body: json.encode({
        'reason': reason,
        if (additionalInfo != null && additionalInfo.isNotEmpty)
          'additional_info': additionalInfo,
      }),
    );

    print('📢 Report response status: ${response.statusCode}');
    print('📢 Report response body: ${response.body}');

    if (response.statusCode == 201 || response.statusCode == 200) {
      final data = json.decode(response.body);
      return {
        'status': 'success',
        'message': data['message'] ?? 'Report submitted successfully',
        'data': data['data'],
      };
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else if (response.statusCode == 422) {
      final errorData = json.decode(response.body);
      throw Exception(errorData['message'] ?? 'Invalid report data');
    } else {
      final errorData = json.decode(response.body);
      throw Exception(errorData['message'] ?? 'Failed to submit report');
    }
  } catch (e) {
    print('❌ Error reporting post: $e');
    rethrow;
  }
}

  // Get user's followers
Future<Map<String, dynamic>> getUserFollowers(String userId) async {
  try {
    // Ensure we have token
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final url = Uri.parse('$baseUrl/users/$userId/followers');
    
    print('📡 Fetching followers from: $url');
    print('🔐 Token present: ${_token != null}');
    
    final response = await http.get(
      url,
      headers: _headers,
    );

    print('📥 Followers response status: ${response.statusCode}');
    print('📥 Followers response body: ${response.body}');

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return data;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else if (response.statusCode == 404) {
      // The endpoint doesn't exist - check your routes
      throw Exception('Followers endpoint not found. Please check API routes.');
    } else {
      throw Exception('Failed to load followers: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error getting followers: $e');
    rethrow;
  }
}

// Get user's following
Future<Map<String, dynamic>> getUserFollowing(String userId) async {
  try {
    // Ensure we have token
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final url = Uri.parse('$baseUrl/users/$userId/following');
    
    print('📡 Fetching following from: $url');
    print('🔐 Token present: ${_token != null}');
    
    final response = await http.get(
      url,
      headers: _headers,
    );

    print('📥 Following response status: ${response.statusCode}');
    print('📥 Following response body: ${response.body}');

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return data;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else if (response.statusCode == 404) {
      // The endpoint doesn't exist - check your routes
      throw Exception('Following endpoint not found. Please check API routes.');
    } else {
      throw Exception('Failed to load following: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error getting following: $e');
    rethrow;
  }
}

  /// Get posts by hashtag with pagination
Future<Map<String, dynamic>> getHashtagPosts(String hashtag, {int page = 1, int perPage = 20}) async {
  try {
    print('📥 Fetching posts for hashtag: $hashtag, page: $page');
    
    // Ensure we have the latest token
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.get(
      Uri.parse('$baseUrl/hashtags/${Uri.encodeComponent(hashtag)}/posts?page=$page&per_page=$perPage'),
      headers: _headers,
    );

    print('📦 Hashtag posts response status: ${response.statusCode}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to load hashtag posts: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error fetching hashtag posts: $e');
    rethrow;
  }
}


/// Toggle follow/unfollow a hashtag
Future<Map<String, dynamic>> toggleHashtagFollow(String hashtagId) async {
  try {
    print('🔖 Toggling hashtag follow: $hashtagId');
    
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.post(
      Uri.parse('$baseUrl/hashtags/$hashtagId/follow'),
      headers: _headers,
    );

    print('🔖 Toggle hashtag follow response: ${response.statusCode}');
    print('🔖 Response body: ${response.body}');

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return {
        'status': 'success',
        'is_following': data['data']['is_following'],
        'message': data['data']['message'],
      };
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      final errorData = json.decode(response.body);
      throw Exception(errorData['message'] ?? 'Failed to toggle hashtag follow');
    }
  } catch (e) {
    print('❌ Error toggling hashtag follow: $e');
    rethrow;
  }
}

/// Get user's followed hashtags
Future<Map<String, dynamic>> getFollowedHashtags() async {
  try {
    print('📋 Fetching followed hashtags');
    
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.get(
      Uri.parse('$baseUrl/hashtags/followed'),
      headers: _headers,
    );

    print('📋 Followed hashtags response: ${response.statusCode}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to load followed hashtags: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error fetching followed hashtags: $e');
    rethrow;
  }
}

/// Check if user is following a specific hashtag
Future<Map<String, dynamic>> checkHashtagFollowStatus({
  String? hashtagId,
  String? hashtagName,
}) async {
  try {
    if (hashtagId == null && hashtagName == null) {
      throw Exception('Either hashtagId or hashtagName must be provided');
    }

    print('🔍 Checking hashtag follow status');
    
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final queryParams = <String, String>{};
    if (hashtagId != null) {
      queryParams['hashtag_id'] = hashtagId;
    } else if (hashtagName != null) {
      queryParams['hashtag_name'] = hashtagName;
    }

    final uri = Uri.parse('$baseUrl/hashtags/follow-status').replace(
      queryParameters: queryParams,
    );

    final response = await http.get(
      uri,
      headers: _headers,
    );

    print('🔍 Follow status response: ${response.statusCode}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to check follow status: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error checking hashtag follow status: $e');
    rethrow;
  }
}


/// Hide a post from user's feed
Future<Map<String, dynamic>> hidePost(String postId, {String? reason}) async {
  try {
    print('🙈 Hiding post: $postId');
    
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.post(
      Uri.parse('$baseUrl/posts/$postId/hide'),
      headers: _headers,
      body: json.encode({
        if (reason != null) 'reason': reason,
      }),
    );

    print('🙈 Hide post response: ${response.statusCode}');
    print('🙈 Response body: ${response.body}');

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return {
        'status': 'success',
        'is_hidden': data['data']['is_hidden'],
        'message': data['message'] ?? 'Post hidden successfully',
      };
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      final errorData = json.decode(response.body);
      throw Exception(errorData['message'] ?? 'Failed to hide post');
    }
  } catch (e) {
    print('❌ Error hiding post: $e');
    rethrow;
  }
}

/// Unhide a previously hidden post
Future<Map<String, dynamic>> unhidePost(String postId) async {
  try {
    print('👀 Unhiding post: $postId');
    
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.delete(
      Uri.parse('$baseUrl/posts/$postId/hide'),
      headers: _headers,
    );

    print('👀 Unhide post response: ${response.statusCode}');

    if (response.statusCode == 200) {
      final data = json.decode(response.body);
      return {
        'status': 'success',
        'is_hidden': false,
        'message': data['message'] ?? 'Post unhidden successfully',
      };
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      final errorData = json.decode(response.body);
      throw Exception(errorData['message'] ?? 'Failed to unhide post');
    }
  } catch (e) {
    print('❌ Error unhiding post: $e');
    rethrow;
  }
}

/// Check if a post is hidden
Future<Map<String, dynamic>> checkHideStatus(String postId) async {
  try {
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.get(
      Uri.parse('$baseUrl/posts/$postId/hide-status'),
      headers: _headers,
    );

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to check hide status: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error checking hide status: $e');
    rethrow;
  }
}

/// Get user's hidden posts
Future<Map<String, dynamic>> getHiddenPosts({int page = 1, int perPage = 20}) async {
  try {
    print('📋 Fetching hidden posts, page: $page');
    
    if (!_isInitialized) {
      await _initializeService();
    }

    if (!isAuthenticated) {
      throw Exception("User not authenticated");
    }

    final response = await http.get(
      Uri.parse('$baseUrl/posts/hidden?page=$page&per_page=$perPage'),
      headers: _headers,
    );

    print('📋 Hidden posts response: ${response.statusCode}');

    if (response.statusCode == 200) {
      return json.decode(response.body) as Map<String, dynamic>;
    } else if (response.statusCode == 401) {
      _token = null;
      await _storage.delete(key: "auth_token");
      throw Exception("Session expired");
    } else {
      throw Exception('Failed to load hidden posts: ${response.statusCode}');
    }
  } catch (e) {
    print('❌ Error fetching hidden posts: $e');
    rethrow;
  }
}


}