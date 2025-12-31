import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import '../models/story_model.dart';
import 'audio_processor_service.dart'; // Make sure this import is correct for your project structure

class StoryService extends ChangeNotifier {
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

  Future<List<UserStories>> getStories() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/stories'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          final List<dynamic> storiesData = data['data'] ?? [];
          return storiesData
              .map((storyData) => UserStories.fromJson(storyData))
              .toList();
        }
      }
      
      throw Exception('Failed to load stories: ${response.statusCode}');
    } catch (e) {
      print('Error fetching stories: $e');
      throw Exception('Error fetching stories: $e');
    }
  }

  Future<void> viewStory(String storyId) async {
    try {
      final headers = await _getHeaders(isJson: true);
      final response = await http.post(
        Uri.parse('$baseUrl/stories/$storyId/view'),
        headers: headers,
      );

      if (response.statusCode != 200) {
        print('Failed to mark story as viewed: ${response.statusCode}');
      }
    } catch (e) {
      print('Error marking story as viewed: $e');
    }
  }

  /// NEW: Create story with CLIENT-SIDE audio processing
  Future<Map<String, dynamic>> createStoryWithAudio({
    required File mediaFile,
    required String mediaType,
    required File audioFile,
    required double volume,
    required double startTime,
    required double endTime,
    String? caption,
    required Function(String, double) onProgress,
  }) async {
    File? processedVideo;
    
    try {
      // Step 1: Process video CLIENT-SIDE (0.0 - 0.8)
      onProgress('Processing on your device...', 0.0);
      
      processedVideo = await AudioProcessorService.processStoryWithAudio(
        mediaFile: mediaFile,
        mediaType: mediaType,
        audioFile: audioFile,
        startTime: startTime,
        endTime: endTime,
        volume: volume,
        onProgress: (status, progress) {
          // Map 0.0-1.0 to 0.0-0.8
          onProgress(status, progress * 0.8);
        },
      );
      
      if (processedVideo == null || !await processedVideo.exists()) {
        throw Exception('Failed to process video on device');
      }
      
      print('✅ Video processed successfully: ${await processedVideo.length()} bytes');
      
      // Step 2: Upload processed video (0.8 - 1.0)
      onProgress('Uploading to server...', 0.85);
      
      final result = await createStory(
        mediaFile: processedVideo,
        mediaType: 'video', // Always video after processing
        caption: caption,
      );
      
      // Cleanup processed video
      if (await processedVideo.exists()) {
        await processedVideo.delete();
      }
      
      onProgress('Complete!', 1.0);
      return result;
      
    } catch (e, stackTrace) {
      print('❌ Client-side processing error: $e');
      print(stackTrace);
      
      // Cleanup on error
      if (processedVideo != null && await processedVideo.exists()) {
        try {
          await processedVideo.delete();
        } catch (deleteError) {
          print('Error deleting temp file: $deleteError');
        }
      }
      
      return {
        'success': false,
        'message': 'Processing failed: $e',
      };
    }
  }

  /// Original method for creating story without audio
  Future<Map<String, dynamic>> createStory({
    required File mediaFile,
    required String mediaType,
    String? caption,
  }) async {
    File? tempFile;
    try {
      final headers = await _getHeaders();
      
      final appDir = await getApplicationDocumentsDirectory();
      final fileName = path.basename(mediaFile.path);
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      tempFile = File('${appDir.path}/temp_$timestamp\_$fileName');
      
      await mediaFile.copy(tempFile.path);
      
      print("DEBUG: Uploading file: ${tempFile.path}");
      print("DEBUG: File size: ${await tempFile.length()} bytes");

      var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/stories'));
      request.headers.addAll(headers);

      request.files.add(
        await http.MultipartFile.fromPath(
          'media',
          tempFile.path,
          filename: fileName,
        ),
      );

      request.fields['media_type'] = mediaType;
      if (caption != null && caption.isNotEmpty) {
        request.fields['caption'] = caption;
      }

      print("DEBUG: Creating story with media type: $mediaType");

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      print("DEBUG: Response status code: ${response.statusCode}");
      print("DEBUG: Response body: ${response.body}");

      final data = jsonDecode(response.body);
      
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
      
      if (response.statusCode == 201) {
        notifyListeners();
        return {
          'success': true,
          'message': data['message'] ?? 'Story created successfully',
          'story': data['data'],
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to create story',
        };
      }
    } catch (e, stackTrace) {
      print("DEBUG: Exception in createStory: $e");
      print(stackTrace);
      
      if (tempFile != null && await tempFile.exists()) {
        try {
          await tempFile.delete();
        } catch (deleteError) {
          print("DEBUG: Error deleting temp file: $deleteError");
        }
      }
      
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  Future<Map<String, dynamic>> deleteStory(String storyId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse('$baseUrl/stories/$storyId'),
        headers: headers,
      );

      final data = jsonDecode(response.body);
      
      if (response.statusCode == 200) {
        notifyListeners();
        return {
          'success': true,
          'message': data['message'] ?? 'Story deleted successfully',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to delete story',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }
}