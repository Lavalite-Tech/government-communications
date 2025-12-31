// services/multi_media_service.dart
import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as path;
import 'package:http_parser/http_parser.dart';

class MultiMediaService {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  String? _token;

  Future<void> _loadToken() async {
    _token = await _storage.read(key: "auth_token");
  }

  Map<String, String> get _headers => {
        "Accept": "application/json",
        if (_token != null && _token!.isNotEmpty)
          "Authorization": "Bearer $_token",
      };

  /// Create post with multiple media (up to 4 images/videos)
Future<Map<String, dynamic>> createMultiMediaPost({
  required String content,
  List<File>? mediaFiles,
  List<String>? mediaTypes,
  String? pollQuestion,
  List<String>? pollOptions,
  DateTime? scheduledAt,
}) async {
  await _loadToken();

  if (content.length > 500) {
    throw Exception('Content exceeds 500 character limit');
  }

  if (mediaFiles != null && mediaFiles.length > 4) {
    throw Exception('Maximum 4 media items allowed');
  }

  var request = http.MultipartRequest(
    "POST",
    Uri.parse("$baseUrl/posts/multi-media"),
  );

  request.headers.addAll(_headers);

  // Add text content
  request.fields["content"] = content;

  // Add media files - FIXED VERSION with MIME type
  if (mediaFiles != null && mediaFiles.isNotEmpty) {
    for (int i = 0; i < mediaFiles.length; i++) {
      final file = mediaFiles[i];
      final fileBytes = await file.readAsBytes();
      final fileName = path.basename(file.path);
      final mediaType = mediaTypes?[i] ?? 'image';

      // ✅ Get proper MIME type based on file extension
      final extension = path.extension(fileName).toLowerCase();
      String contentType;
      
      if (mediaType == 'video') {
        contentType = _getVideoMimeType(extension);
      } else {
        contentType = _getImageMimeType(extension);
      }

      print('📎 Adding file: $fileName (type: $contentType)');

      // ✅ CRITICAL FIX: Use 'media[]' with proper contentType
      request.files.add(
        http.MultipartFile.fromBytes(
          'media[]', // Laravel array notation
          fileBytes,
          filename: fileName,
          contentType: MediaType.parse(contentType), // ⭐ This is crucial!
        ),
      );

      // Also send media types in correct format
      request.fields['media_types[$i]'] = mediaType;
    }
  }

  // Add poll data
  if (pollQuestion != null) {
    request.fields["poll_question"] = pollQuestion;
    if (pollOptions != null) {
      for (int i = 0; i < pollOptions.length; i++) {
        request.fields["poll_options[$i]"] = pollOptions[i];
      }
    }
  }

  // Add scheduling
  if (scheduledAt != null) {
    final utcDate = scheduledAt.toUtc().toIso8601String();
    request.fields["scheduled_at"] = utcDate;
  }

  try {
    print('📤 Sending multi-media post...');
    print('Content length: ${content.length}');
    print('Media count: ${mediaFiles?.length ?? 0}');
    print('Request fields: ${request.fields}');
    print('Request files: ${request.files.map((f) => '${f.field}: ${f.filename}')}');

    var streamedResponse = await request.send();
    var response = await http.Response.fromStream(streamedResponse);

    print('📥 Response status: ${response.statusCode}');
    print('📥 Response body: ${response.body}');

    if (response.statusCode == 201 || response.statusCode == 200) {
      final data = json.decode(response.body);
      return {
        'success': true,
        'data': data['data'],
        'message': data['message'] ?? 'Post created successfully',
      };
    } else {
      final errorData = json.decode(response.body);
      throw Exception(errorData['message'] ?? 'Failed to create post');
    }
  } catch (e) {
    print('❌ Error creating multi-media post: $e');
    rethrow;
  }
}


// Helper method to get image MIME type
String _getImageMimeType(String extension) {
  switch (extension) {
    case '.jpg':
    case '.jpeg':
      return 'image/jpeg';
    case '.png':
      return 'image/png';
    case '.gif':
      return 'image/gif';
    case '.webp':
      return 'image/webp';
    case '.bmp':
      return 'image/bmp';
    default:
      return 'image/jpeg'; // Default fallback
  }
}

// Helper method to get video MIME type
String _getVideoMimeType(String extension) {
  switch (extension) {
    case '.mp4':
      return 'video/mp4';
    case '.mov':
      return 'video/quicktime';
    case '.avi':
      return 'video/x-msvideo';
    case '.mkv':
      return 'video/x-matroska';
    case '.webm':
      return 'video/webm';
    default:
      return 'video/mp4'; // Default fallback
  }
}

  /// Update existing post (including media changes)
  Future<Map<String, dynamic>> updatePost({
    required String postId,
    String? content,
    List<File>? newMediaFiles,
    List<String>? newMediaTypes,
    List<String>? keepExistingMediaUrls, // URLs of media to keep
    String? pollQuestion,
    List<String>? pollOptions,
  }) async {
    await _loadToken();

    if (content != null && content.length > 500) {
      throw Exception('Content exceeds 500 character limit');
    }

    var request = http.MultipartRequest(
      "POST", // Laravel accepts POST for file uploads
      Uri.parse("$baseUrl/posts/$postId/update-media"),
    );

    request.headers.addAll(_headers);

    // Add updated content
    if (content != null) {
      request.fields["content"] = content;
    }

    // Add existing media to keep
    if (keepExistingMediaUrls != null) {
      for (int i = 0; i < keepExistingMediaUrls.length; i++) {
        request.fields['keep_media[$i]'] = keepExistingMediaUrls[i];
      }
    }

    // Add new media files
    if (newMediaFiles != null && newMediaFiles.isNotEmpty) {
      for (int i = 0; i < newMediaFiles.length; i++) {
        final file = newMediaFiles[i];
        final fileBytes = await file.readAsBytes();
        final fileName = path.basename(file.path);
        final mediaType = newMediaTypes?[i] ?? 'image';

        request.files.add(
          http.MultipartFile.fromBytes(
            'new_media[$i]',
            fileBytes,
            filename: fileName,
          ),
        );

        request.fields['new_media_types[$i]'] = mediaType;
      }
    }

    // Update poll
    if (pollQuestion != null) {
      request.fields["poll_question"] = pollQuestion;
      if (pollOptions != null) {
        for (int i = 0; i < pollOptions.length; i++) {
          request.fields["poll_options[$i]"] = pollOptions[i];
        }
      }
    }

    try {
      print('📤 Updating post...');
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      print('📥 Update response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'data': data['data'],
          'message': data['message'] ?? 'Post updated successfully',
        };
      } else {
        final errorData = json.decode(response.body);
        throw Exception(errorData['message'] ?? 'Failed to update post');
      }
    } catch (e) {
      print('❌ Error updating post: $e');
      rethrow;
    }
  }

  /// Delete specific media from post
  Future<Map<String, dynamic>> deletePostMedia({
    required String postId,
    required String mediaUrl,
  }) async {
    await _loadToken();

    try {
      final response = await http.delete(
        Uri.parse('$baseUrl/posts/$postId/media'),
        headers: {
          ..._headers,
          'Content-Type': 'application/json',
        },
        body: json.encode({'media_url': mediaUrl}),
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return {
          'success': true,
          'message': data['message'] ?? 'Media deleted successfully',
        };
      } else {
        final errorData = json.decode(response.body);
        throw Exception(errorData['message'] ?? 'Failed to delete media');
      }
    } catch (e) {
      print('❌ Error deleting media: $e');
      rethrow;
    }
  }
}