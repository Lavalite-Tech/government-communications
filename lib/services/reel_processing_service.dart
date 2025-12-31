// services/reel_editor_service.dart
import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as path;
import 'package:video_player/video_player.dart';

class ReelEditorService {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  static final FlutterSecureStorage _storage = const FlutterSecureStorage();

  static Future<Map<String, String>> _getHeaders() async {
    final token = await _storage.read(key: "auth_token");
    return {
      "Accept": "application/json",
      if (token != null) "Authorization": "Bearer $token",
    };
  }

  /// Crop video to specific dimensions
  static Future<Map<String, dynamic>> cropVideo({
    required File videoFile,
    required double cropX,
    required double cropY,
    required double cropWidth,
    required double cropHeight,
    String? aspectRatio,
    required Function(double) onProgress,
  }) async {
    return await _processVideo(
      videoFile: videoFile,
      endpoint: 'crop',
      parameters: {
        'crop_x': cropX.toString(),
        'crop_y': cropY.toString(),
        'crop_width': cropWidth.toString(),
        'crop_height': cropHeight.toString(),
        if (aspectRatio != null) 'aspect_ratio': aspectRatio,
      },
      onProgress: onProgress,
    );
  }

  /// Rotate video by degrees
  static Future<Map<String, dynamic>> rotateVideo({
    required File videoFile,
    required int rotation, // 90, 180, or 270
    required Function(double) onProgress,
  }) async {
    return await _processVideo(
      videoFile: videoFile,
      endpoint: 'rotate',
      parameters: {
        'rotation': rotation.toString(),
      },
      onProgress: onProgress,
    );
  }

  /// Add multiple audio tracks with mixing
  static Future<Map<String, dynamic>> addMultipleAudio({
    required File videoFile,
    required List<AudioTrack> audioTracks,
    bool keepOriginalAudio = true,
    double originalAudioVolume = 1.0,
    required Function(double) onProgress,
  }) async {
    try {
      final headers = await _getHeaders();

      print('🎵 Adding multiple audio tracks on server...');

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/reels/process/multi-audio'),
      );

      request.headers.addAll(headers);

      // Add video file
      request.files.add(
        await http.MultipartFile.fromPath(
          'video',
          videoFile.path,
          filename: path.basename(videoFile.path),
        ),
      );

      // Add audio files
      for (int i = 0; i < audioTracks.length; i++) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'audio_tracks[$i][file]',
            audioTracks[i].file.path,
            filename: path.basename(audioTracks[i].file.path),
          ),
        );
        
        request.fields['audio_tracks[$i][volume]'] = audioTracks[i].volume.toString();
        request.fields['audio_tracks[$i][start_time]'] = audioTracks[i].startTime.toString();
        request.fields['audio_tracks[$i][fade_in]'] = audioTracks[i].fadeIn ? '1' : '0';
        request.fields['audio_tracks[$i][fade_out]'] = audioTracks[i].fadeOut ? '1' : '0';
      }

      request.fields['keep_original_audio'] = keepOriginalAudio ? '1' : '0';
      request.fields['original_audio_volume'] = originalAudioVolume.toString();

      print('📤 Uploading for multi-audio processing...');

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      print('📥 Server response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['status'] == 'success') {
          onProgress(1.0);
          return {
            'success': true,
            'video_url': data['data']['media_url'],
            'duration': data['data']['duration'],
          };
        }
      }

      final errorData = jsonDecode(response.body);
      return {
        'success': false,
        'message': errorData['message'] ?? 'Server error: ${response.statusCode}',
      };
    } catch (e, stackTrace) {
      print('❌ Exception in addMultipleAudio: $e');
      print(stackTrace);
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Add transitions between multiple video clips
  static Future<Map<String, dynamic>> addTransitions({
    required List<File> videoFiles,
    required String transitionType, // fade, dissolve, wipe, slide
    double transitionDuration = 1.0,
    required Function(double) onProgress,
  }) async {
    try {
      final headers = await _getHeaders();

      print('🎬 Adding transitions on server...');

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/reels/process/transitions'),
      );

      request.headers.addAll(headers);

      // Add all video files
      for (int i = 0; i < videoFiles.length; i++) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'videos[]',
            videoFiles[i].path,
            filename: path.basename(videoFiles[i].path),
          ),
        );
      }

      request.fields['transition_type'] = transitionType;
      request.fields['transition_duration'] = transitionDuration.toString();

      print('📤 Uploading for transitions...');

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      print('📥 Server response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['status'] == 'success') {
          onProgress(1.0);
          return {
            'success': true,
            'video_url': data['data']['media_url'],
            'duration': data['data']['duration'],
          };
        }
      }

      final errorData = jsonDecode(response.body);
      return {
        'success': false,
        'message': errorData['message'] ?? 'Server error: ${response.statusCode}',
      };
    } catch (e) {
      print('❌ Exception in addTransitions: $e');
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Apply video effects (blur, sharpen, stabilization, etc.)
  static Future<Map<String, dynamic>> applyEffects({
    required File videoFile,
    double? blur,
    double? sharpen,
    bool noiseReduction = false,
    bool stabilization = false,
    double? vignette,
    required Function(double) onProgress,
  }) async {
    return await _processVideo(
      videoFile: videoFile,
      endpoint: 'effects',
      parameters: {
        if (blur != null) 'effects[blur]': blur.toString(),
        if (sharpen != null) 'effects[sharpen]': sharpen.toString(),
        if (noiseReduction) 'effects[noise_reduction]': '1',
        if (stabilization) 'effects[stabilization]': '1',
        if (vignette != null) 'effects[vignette]': vignette.toString(),
      },
      onProgress: onProgress,
    );
  }

  /// Extract audio from video
  static Future<Map<String, dynamic>> extractAudio({
    required File videoFile,
    String format = 'mp3', // mp3, wav, m4a
    required Function(double) onProgress,
  }) async {
    try {
      final headers = await _getHeaders();

      print('🎵 Extracting audio on server...');

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/reels/process/extract-audio'),
      );

      request.headers.addAll(headers);

      request.files.add(
        await http.MultipartFile.fromPath(
          'video',
          videoFile.path,
          filename: path.basename(videoFile.path),
        ),
      );

      request.fields['format'] = format;

      print('📤 Uploading for audio extraction...');

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      print('📥 Server response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['status'] == 'success') {
          onProgress(1.0);
          return {
            'success': true,
            'audio_url': data['data']['audio_url'],
            'format': data['data']['format'],
          };
        }
      }

      final errorData = jsonDecode(response.body);
      return {
        'success': false,
        'message': errorData['message'] ?? 'Server error: ${response.statusCode}',
      };
    } catch (e) {
      print('❌ Exception in extractAudio: $e');
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Existing methods remain the same (trimVideo, addAudioToVideo, applyFilters, etc.)
  
  static Future<Map<String, dynamic>> trimVideo({
    required File videoFile,
    required double trimStart,
    required double trimEnd,
    required Function(double) onProgress,
  }) async {
    return await _processVideo(
      videoFile: videoFile,
      endpoint: 'trim',
      parameters: {
        'trim_start': trimStart.toString(),
        'trim_end': trimEnd.toString(),
      },
      onProgress: onProgress,
    );
  }

  static Future<Map<String, dynamic>> addAudioToVideo({
    required File videoFile,
    required File audioFile,
    required double volume,
    required double startTime,
    required double endTime,
    bool fadeInAudio = false,
    bool fadeOutAudio = false,
    required Function(double) onProgress,
  }) async {
    try {
      final videoDuration = await _getVideoDuration(videoFile);
      final audioDuration = await _getAudioDuration(audioFile);

      double adjustedStartTime = startTime;
      double adjustedEndTime = endTime;

      if (adjustedStartTime < 0) adjustedStartTime = 0;
      if (adjustedEndTime > audioDuration) adjustedEndTime = audioDuration;
      if (adjustedEndTime > videoDuration) adjustedEndTime = videoDuration;
      if (adjustedEndTime <= adjustedStartTime) adjustedEndTime = adjustedStartTime + 1.0;

      return await _processVideo(
        videoFile: videoFile,
        audioFile: audioFile,
        endpoint: 'add-audio',
        parameters: {
          'audio_volume': volume.toString(),
          'audio_start_time': adjustedStartTime.toString(),
          'audio_end_time': adjustedEndTime.toString(),
          'fade_in_audio': fadeInAudio ? '1' : '0',
          'fade_out_audio': fadeOutAudio ? '1' : '0',
        },
        onProgress: onProgress,
      );
    } catch (e) {
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  static Future<Map<String, dynamic>> applyFilters({
    required File videoFile,
    required double brightness,
    required double contrast,
    required double saturation,
    required bool grayscale,
    required Function(double) onProgress,
  }) async {
    return await _processVideo(
      videoFile: videoFile,
      endpoint: 'filters',
      parameters: {
        'brightness': brightness.toString(),
        'contrast': contrast.toString(),
        'saturation': saturation.toString(),
        'grayscale': grayscale.toString(),
      },
      onProgress: onProgress,
    );
  }

  static Future<Map<String, dynamic>> addTextOverlay({
    required File videoFile,
    required String text,
    required String textColor,
    required double textSize,
    required String textPosition,
    required Function(double) onProgress,
  }) async {
    return await _processVideo(
      videoFile: videoFile,
      endpoint: 'text',
      parameters: {
        'text': text,
        'text_color': textColor,
        'text_size': textSize.toString(),
        'text_position': textPosition,
      },
      onProgress: onProgress,
    );
  }

  static Future<Map<String, dynamic>> adjustSpeed({
    required File videoFile,
    required double speed,
    required Function(double) onProgress,
  }) async {
    return await _processVideo(
      videoFile: videoFile,
      endpoint: 'speed',
      parameters: {
        'speed': speed.toString(),
      },
      onProgress: onProgress,
    );
  }

  /// Generic video processing method
  static Future<Map<String, dynamic>> _processVideo({
    required File videoFile,
    required String endpoint,
    required Map<String, String> parameters,
    File? audioFile,
    required Function(double) onProgress,
  }) async {
    try {
      final headers = await _getHeaders();

      print('🎬 Processing reel: $endpoint on server...');

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/reels/process/$endpoint'),
      );

      request.headers.addAll(headers);

      // Add video file
      request.files.add(
        await http.MultipartFile.fromPath(
          'video',
          videoFile.path,
          filename: path.basename(videoFile.path),
        ),
      );

      // Add audio file if provided
      if (audioFile != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'audio',
            audioFile.path,
            filename: path.basename(audioFile.path),
          ),
        );
      }

      // Add all parameters
      request.fields.addAll(parameters);

      print('📤 Sending request to server...');

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      print('📥 Server response status: ${response.statusCode}');
      print('📥 Server response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['status'] == 'success') {
          onProgress(1.0);

          return {
            'success': true,
            'video_url': data['data']['media_url'],
            'duration': data['data']['duration'],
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
      print('❌ Exception in _processVideo: $e');
      print(stackTrace);

      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Download processed video from server
  static Future<File?> downloadProcessedVideo(String videoUrl) async {
    try {
      final fullUrl = videoUrl.startsWith('http')
          ? videoUrl
          : 'https://mash.lethuhambo.co.za/storage/$videoUrl';

      print('📥 Downloading processed video: $fullUrl');

      final response = await http.get(Uri.parse(fullUrl));

      if (response.statusCode == 200) {
        final tempDir = Directory.systemTemp;
        final fileName = 'processed_${DateTime.now().millisecondsSinceEpoch}.mp4';
        final file = File('${tempDir.path}/$fileName');

        await file.writeAsBytes(response.bodyBytes);

        print('✅ Video downloaded: ${file.path}');
        return file;
      }

      print('❌ Download failed: ${response.statusCode}');
      return null;
    } catch (e) {
      print('❌ Download error: $e');
      return null;
    }
  }

  // Helper methods
  static Future<double> _getVideoDuration(File videoFile) async {
    try {
      final controller = VideoPlayerController.file(videoFile);
      await controller.initialize();
      final duration = controller.value.duration.inSeconds.toDouble();
      await controller.dispose();
      return duration;
    } catch (e) {
      print('❌ Could not get video duration: $e');
      return 60.0;
    }
  }

  static Future<double> _getAudioDuration(File audioFile) async {
    try {
      print('⚠️ Audio duration detection not implemented, using default');
      return 30.0;
    } catch (e) {
      print('❌ Could not get audio duration: $e');
      return 30.0;
    }
  }
}

/// Audio track model for multi-audio mixing
class AudioTrack {
  final File file;
  final double volume;
  final double startTime;
  final bool fadeIn;
  final bool fadeOut;

  AudioTrack({
    required this.file,
    this.volume = 1.0,
    this.startTime = 0.0,
    this.fadeIn = false,
    this.fadeOut = false,
  });
}