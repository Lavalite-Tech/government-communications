// services/reel_editor_service.dart
import 'dart:io';
import 'dart:convert';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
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

  /// Trim video on server
  static Future<Map<String, dynamic>> trimVideo({
    required File videoFile,
    required double trimStart,
    required double trimEnd,
    required Function(double) onProgress,
  }) async {
    return await _processVideo(
      videoFile: videoFile,
      operation: 'trim',
      parameters: {
        'trim_start': trimStart.toString(),
        'trim_end': trimEnd.toString(),
      },
      onProgress: onProgress,
    );
  }

  /// Add audio to video on server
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
    // Validate files exist and are readable
    if (!await videoFile.exists()) {
      return {
        'success': false,
        'message': 'Video file does not exist',
      };
    }
    
    if (!await audioFile.exists()) {
      return {
        'success': false,
        'message': 'Audio file does not exist',
      };
    }

    // Get video duration to ensure audio doesn't exceed it
    final videoDuration = await _getVideoDuration(videoFile);
    final audioDuration = await _getAudioDuration(audioFile);
    
    print('📊 Durations - Video: ${videoDuration}s, Audio: ${audioDuration}s');
    
    // Validate and adjust audio timing
    double adjustedStartTime = startTime;
    double adjustedEndTime = endTime;
    
    // Ensure start time is not negative
    if (adjustedStartTime < 0) adjustedStartTime = 0;
    
    // Ensure end time doesn't exceed audio duration
    if (adjustedEndTime > audioDuration) {
      adjustedEndTime = audioDuration;
      print('⚠️ Adjusted audio end time to match audio duration: $adjustedEndTime');
    }
    
    // Ensure audio doesn't exceed video duration
    if (adjustedEndTime > videoDuration) {
      adjustedEndTime = videoDuration;
      print('⚠️ Adjusted audio end time to match video duration: $adjustedEndTime');
    }
    
    // Ensure end time is greater than start time
    if (adjustedEndTime <= adjustedStartTime) {
      adjustedEndTime = adjustedStartTime + 1.0; // Add 1 second minimum
      print('⚠️ Adjusted audio end time to be after start time: $adjustedEndTime');
    }
    
    // Calculate actual audio duration for trim
    final audioTrimDuration = adjustedEndTime - adjustedStartTime;
    
    print('🎵 Final audio parameters:');
    print('   Start time: $adjustedStartTime');
    print('   End time: $adjustedEndTime');
    print('   Trim duration: $audioTrimDuration');
    print('   Volume: $volume');
    print('   Fade in: $fadeInAudio');
    print('   Fade out: $fadeOutAudio');

    return await _processVideo(
      videoFile: videoFile,
      operation: 'audio',
      parameters: {
        'audio_volume': volume.toString(),
        'audio_start_time': adjustedStartTime.toString(),
        'audio_end_time': adjustedEndTime.toString(),
        'fade_in_audio': fadeInAudio ? '1' : '0',
        'fade_out_audio': fadeOutAudio ? '1' : '0',
      },
      audioFile: audioFile,
      onProgress: onProgress,
    );
  } catch (e) {
    print('❌ Audio overlay setup error: $e');
    return {
      'success': false,
      'message': 'Audio setup failed: $e',
    };
  }
}

// Helper method to get video duration
static Future<double> _getVideoDuration(File videoFile) async {
  try {
    final controller = VideoPlayerController.file(videoFile);
    await controller.initialize();
    final duration = controller.value.duration.inSeconds.toDouble();
    await controller.dispose();
    return duration;
  } catch (e) {
    print('❌ Could not get video duration: $e');
    return 60.0; // Default fallback duration
  }
}

// Helper method to get audio duration (simplified - you might need a proper audio package)
static Future<double> _getAudioDuration(File audioFile) async {
  try {
    // For now, return a default duration or implement proper audio duration detection
    // You might want to use a package like just_audio or audio_service for this
    print('⚠️ Audio duration detection not implemented, using default');
    return 30.0; // Default fallback
  } catch (e) {
    print('❌ Could not get audio duration: $e');
    return 30.0; // Default fallback
  }
}

  /// Apply filters on server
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
      operation: 'filters',
      parameters: {
        'brightness': brightness.toString(),
        'contrast': contrast.toString(),
        'saturation': saturation.toString(),
        'grayscale': grayscale.toString(),
      },
      onProgress: onProgress,
    );
  }

  /// Add text overlay on server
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
      operation: 'text',
      parameters: {
        'text': text,
        'text_color': textColor,
        'text_size': textSize.toString(),
        'text_position': textPosition,
      },
      onProgress: onProgress,
    );
  }

  /// Adjust video speed on server
  static Future<Map<String, dynamic>> adjustSpeed({
    required File videoFile,
    required double speed,
    required Function(double) onProgress,
  }) async {
    return await _processVideo(
      videoFile: videoFile,
      operation: 'speed',
      parameters: {
        'speed': speed.toString(),
      },
      onProgress: onProgress,
    );
  }

  /// Generic video processing method
  static Future<Map<String, dynamic>> _processVideo({
    required File videoFile,
    required String operation,
    required Map<String, String> parameters,
    File? audioFile,
    required Function(double) onProgress,
  }) async {
    try {
      final headers = await _getHeaders();

      print('🎬 Processing reel: $operation on server...');

      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/reels/process'),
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

      // Add operation type
      request.fields['operation'] = operation;

      // Add all parameters
      request.fields.addAll(parameters);

      print('📤 Sending request to server...');

      // Send request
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
            'video_url': data['data']['video_url'],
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

  // Crop video
static Future<Map<String, dynamic>> cropVideo({
  required File videoFile,
  required double cropX,
  required double cropY,
  required double cropWidth,
  required double cropHeight,
  required String aspectRatio,
  Function(double)? onProgress,
}) async {
  try {
    final headers = await _getHeaders();
    final uri = Uri.parse('$baseUrl/reels/crop');
    final request = http.MultipartRequest('POST', uri);

    request.headers.addAll(headers);
    request.files.add(await http.MultipartFile.fromPath('video', videoFile.path));
    
    request.fields['crop_x'] = cropX.toString();
    request.fields['crop_y'] = cropY.toString();
    request.fields['crop_width'] = cropWidth.toString();
    request.fields['crop_height'] = cropHeight.toString();
    request.fields['aspect_ratio'] = aspectRatio;

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = json.decode(response.body);
      
      if (data['task_id'] != null) {
        return await _pollTaskStatus(data['task_id'], onProgress);
      }
      
      return data;
    } else {
      throw Exception('Crop failed: ${response.body}');
    }
  } catch (e) {
    print('❌ Crop error: $e');
    return {'success': false, 'message': e.toString()};
  }
}

// Rotate video
static Future<Map<String, dynamic>> rotateVideo({
  required File videoFile,
  required int rotation,
  Function(double)? onProgress,
}) async {
  try {
    final headers = await _getHeaders();
    final uri = Uri.parse('$baseUrl/reels/rotate');
    final request = http.MultipartRequest('POST', uri);

    request.headers.addAll(headers);
    request.files.add(await http.MultipartFile.fromPath('video', videoFile.path));
    
    request.fields['rotation'] = rotation.toString();

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = json.decode(response.body);
      
      if (data['task_id'] != null) {
        return await _pollTaskStatus(data['task_id'], onProgress);
      }
      
      return data;
    } else {
      throw Exception('Rotation failed: ${response.body}');
    }
  } catch (e) {
    print('❌ Rotation error: $e');
    return {'success': false, 'message': e.toString()};
  }
}

// Apply effects
static Future<Map<String, dynamic>> applyEffects({
  required File videoFile,
  double? blur,
  double? sharpen,
  bool noiseReduction = false,
  bool stabilization = false,
  double? vignette,
  Function(double)? onProgress,
}) async {
  try {
    final headers = await _getHeaders();
    final uri = Uri.parse('$baseUrl/reels/effects');
    final request = http.MultipartRequest('POST', uri);

    request.headers.addAll(headers);
    request.files.add(await http.MultipartFile.fromPath('video', videoFile.path));
    
    if (blur != null) request.fields['blur'] = blur.toString();
    if (sharpen != null) request.fields['sharpen'] = sharpen.toString();
    if (vignette != null) request.fields['vignette'] = vignette.toString();
    request.fields['noise_reduction'] = noiseReduction.toString();
    request.fields['stabilization'] = stabilization.toString();

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = json.decode(response.body);
      
      if (data['task_id'] != null) {
        return await _pollTaskStatus(data['task_id'], onProgress);
      }
      
      return data;
    } else {
      throw Exception('Effects failed: ${response.body}');
    }
  } catch (e) {
    print('❌ Effects error: $e');
    return {'success': false, 'message': e.toString()};
  }
}

// Helper method for polling task status
static Future<Map<String, dynamic>> _pollTaskStatus(
  String taskId,
  Function(double)? onProgress,
) async {
  const maxAttempts = 60; // 5 minutes max (5 second intervals)
  int attempts = 0;

  while (attempts < maxAttempts) {
    await Future.delayed(const Duration(seconds: 5));
    
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/reels/task/$taskId'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final status = data['status'];
        
        if (onProgress != null && data['progress'] != null) {
          onProgress(data['progress'] / 100.0);
        }

        if (status == 'completed') {
          return {
            'success': true,
            'video_url': data['video_url'],
            'message': 'Processing completed'
          };
        } else if (status == 'failed') {
          return {
            'success': false,
            'message': data['error'] ?? 'Processing failed'
          };
        }
      }
    } catch (e) {
      print('❌ Poll error: $e');
    }
    
    attempts++;
  }

  return {'success': false, 'message': 'Processing timeout'};
}

// ==================== NEW LOCAL FFmpeg PROCESSING METHODS ====================

  /// Local FFmpeg trim (no server needed)
  static Future<File?> trimVideoLocal({
    required File videoFile,
    required double trimStart,
    required double trimEnd,
    required Function(double) onProgress,
  }) async {
    try {
      final outputPath = await _getOutputPath('trimmed_${DateTime.now().millisecondsSinceEpoch}.mp4');
      
      final duration = trimEnd - trimStart;
      
      final command = '-i "${videoFile.path}" -ss $trimStart -t $duration '
          '-c:v libx264 -crf 23 -preset ultrafast '
          '-c:a aac -b:a 128k '
          '-y "$outputPath"';

      print('🎬 Trimming video locally: $trimStart to $trimEnd');
      
      await FFmpegKit.executeAsync(command, (session) async {
        final returnCode = await session.getReturnCode();
        if (ReturnCode.isSuccess(returnCode)) {
          print('✅ Video trimmed successfully');
        }
      }, null, (statistics) {
        if (statistics != null) {
          final timeMs = statistics.getTime();
          final totalMs = (trimEnd - trimStart) * 1000;
          final progress = (timeMs / totalMs).clamp(0.0, 1.0);
          onProgress(progress);
        }
      });

      // Wait for processing
      await Future.delayed(Duration(seconds: (duration * 0.5).ceil()));
      
      final outputFile = File(outputPath);
      if (await outputFile.exists()) {
        return outputFile;
      }
      return null;
    } catch (e) {
      print('❌ Trim error: $e');
      return null;
    }
  }

  /// Add music/audio overlay locally
  static Future<File?> addAudioLocal({
  required File videoFile,
  required File audioFile,
  double videoVolume = 0.3,
  double audioVolume = 1.0,
  double startTime = 0.0,     // Audio trim start
  double endTime = 60.0,      // Audio trim end
  bool fadeIn = false,
  bool fadeOut = false,
  bool replaceOriginalAudio = false,
  required Function(double) onProgress,
}) async {
  try {
    final outputPath = await _getOutputPath('audio_mix_${DateTime.now().millisecondsSinceEpoch}.mp4');
    
    print('🎵 Adding audio with trim: $startTime to $endTime seconds');
    
    // Calculate the actual duration of the trimmed audio
    final trimDuration = endTime - startTime;
    
    // Build audio filter with trimming
    String audioFilter = '[1:a]';
    
    // 1. Trim audio first (CRITICAL)
    audioFilter += 'atrim=start=$startTime:end=$endTime,';
    
    // 2. Reset timestamps after trim
    audioFilter += 'asetpts=PTS-STARTPTS,';
    
    // 3. Apply volume
    audioFilter += 'volume=$audioVolume';
    
    // 4. Apply fade effects if requested
    if (fadeIn) {
      audioFilter += ',afade=t=in:st=0:d=1';
    }
    if (fadeOut) {
      final fadeStart = trimDuration - 1;
      if (fadeStart > 0) {
        audioFilter += ',afade=t=out:st=$fadeStart:d=1';
      }
    }
    
    audioFilter += '[a1]';
    
    String command;
    if (replaceOriginalAudio) {
      // Replace original audio with new audio
      command = '-i "${videoFile.path}" -i "${audioFile.path}" '
          '-filter_complex "$audioFilter" '
          '-map 0:v -map "[a1]" '
          '-c:v copy -shortest '
          '-c:a aac -b:a 128k -ar 44100 '
          '-y "$outputPath"';
    } else {
      // Mix both audios
      command = '-i "${videoFile.path}" -i "${audioFile.path}" '
          '-filter_complex "'
          '[0:a]volume=$videoVolume[a0];'
          '$audioFilter;'
          '[a0][a1]amix=inputs=2:duration=first[aout]" '
          '-map 0:v -map "[aout]" '
          '-c:v copy -shortest '
          '-c:a aac -b:a 128k -ar 44100 '
          '-y "$outputPath"';
    }

    print('🎵 FFmpeg command: $command');
    print('🎵 Audio trim duration: ${trimDuration}s');
    
    await FFmpegKit.executeAsync(command, (session) async {
      final returnCode = await session.getReturnCode();
      if (ReturnCode.isSuccess(returnCode)) {
        print('✅ Audio added successfully');
      } else {
        print('❌ FFmpeg failed with return code: $returnCode');
      }
    }, (log) {
      print('FFmpeg log: ${log.getMessage()}');
    }, (statistics) {
      if (statistics != null) {
        final timeMs = statistics.getTime();
        final progress = (timeMs / (trimDuration * 1000)).clamp(0.0, 0.9);
        onProgress(progress);
      }
    });

    // Wait for processing to complete
    await Future.delayed(Duration(seconds: (trimDuration * 0.3).ceil() + 2));
    
    final outputFile = File(outputPath);
    if (await outputFile.exists()) {
      final fileSize = await outputFile.length();
      print('✅ Output file created: ${fileSize} bytes');
      onProgress(1.0);
      return outputFile;
    } else {
      print('❌ Output file not created');
      return null;
    }
  } catch (e, stackTrace) {
    print('❌ Audio overlay error: $e');
    print('Stack trace: $stackTrace');
    return null;
  }
}

  /// Apply video filters (brightness, contrast, saturation)
  static Future<File?> applyFiltersLocal({
    required File videoFile,
    double brightness = 0.0,
    double contrast = 1.0,
    double saturation = 1.0,
    bool grayscale = false,
    required Function(double) onProgress,
  }) async {
    try {
      final outputPath = await _getOutputPath('filtered_${DateTime.now().millisecondsSinceEpoch}.mp4');
      
      String videoFilter = 'eq=brightness=$brightness:contrast=$contrast:saturation=$saturation';
      
      if (grayscale) {
        videoFilter += ',hue=s=0';
      }
      
      final command = '-i "${videoFile.path}" '
          '-vf "$videoFilter" '
          '-c:a copy -preset ultrafast '
          '-y "$outputPath"';

      print('🎨 Applying filters locally');
      
      await FFmpegKit.executeAsync(command, null, null, (statistics) {
        if (statistics != null) {
          final progress = (statistics.getTime() / 100000.0).clamp(0.0, 0.9);
          onProgress(progress);
        }
      });

      await Future.delayed(const Duration(seconds: 2));
      
      final outputFile = File(outputPath);
      if (await outputFile.exists()) {
        onProgress(1.0);
        return outputFile;
      }
      return null;
    } catch (e) {
      print('❌ Filter error: $e');
      return null;
    }
  }

  /// Adjust video speed
  static Future<File?> adjustSpeedLocal({
    required File videoFile,
    required double speed, // 0.5 = slow, 2.0 = fast
    required Function(double) onProgress,
  }) async {
    try {
      final outputPath = await _getOutputPath('speed_${DateTime.now().millisecondsSinceEpoch}.mp4');
      
      final videoSpeed = 1.0 / speed;
      final audioSpeed = speed;
      
      final command = '-i "${videoFile.path}" '
          '-filter_complex "[0:v]setpts=$videoSpeed*PTS[v];[0:a]atempo=$audioSpeed[a]" '
          '-map "[v]" -map "[a]" '
          '-c:v libx264 -preset ultrafast -crf 23 '
          '-y "$outputPath"';

      print('⚡ Adjusting speed locally: ${speed}x');
      
      await FFmpegKit.executeAsync(command, null, null, (statistics) {
        if (statistics != null) {
          final progress = (statistics.getTime() / 100000.0).clamp(0.0, 0.9);
          onProgress(progress);
        }
      });

      await Future.delayed(const Duration(seconds: 3));
      
      final outputFile = File(outputPath);
      if (await outputFile.exists()) {
        onProgress(1.0);
        return outputFile;
      }
      return null;
    } catch (e) {
      print('❌ Speed adjustment error: $e');
      return null;
    }
  }

  /// Add text overlay
  static Future<File?> addTextOverlayLocal({
    required File videoFile,
    required String text,
    String fontColor = 'white',
    int fontSize = 40,
    String position = 'center', // top, center, bottom
    required Function(double) onProgress,
  }) async {
    try {
      final outputPath = await _getOutputPath('text_${DateTime.now().millisecondsSinceEpoch}.mp4');
      
      String textPosition;
      switch (position) {
        case 'top':
          textPosition = '(w-text_w)/2:50';
          break;
        case 'bottom':
          textPosition = '(w-text_w)/2:h-100';
          break;
        default:
          textPosition = '(w-text_w)/2:(h-text_h)/2';
      }
      
      // Escape text for FFmpeg
      final escapedText = text.replaceAll("'", "'\\\\\\''").replaceAll(":", "\\:");
      
      final command = '-i "${videoFile.path}" '
          '-vf "drawtext=text=\'$escapedText\':fontcolor=$fontColor:fontsize=$fontSize:'
          'x=$textPosition:borderw=2:bordercolor=black" '
          '-c:a copy -preset ultrafast '
          '-y "$outputPath"';

      print('📝 Adding text overlay locally');
      
      await FFmpegKit.executeAsync(command, null, null, (statistics) {
        if (statistics != null) {
          final progress = (statistics.getTime() / 100000.0).clamp(0.0, 0.9);
          onProgress(progress);
        }
      });

      await Future.delayed(const Duration(seconds: 2));
      
      final outputFile = File(outputPath);
      if (await outputFile.exists()) {
        onProgress(1.0);
        return outputFile;
      }
      return null;
    } catch (e) {
      print('❌ Text overlay error: $e');
      return null;
    }
  }

  /// Rotate video
  static Future<File?> rotateVideoLocal({
    required File videoFile,
    required int rotation, // 90, 180, 270
    required Function(double) onProgress,
  }) async {
    try {
      final outputPath = await _getOutputPath('rotated_${DateTime.now().millisecondsSinceEpoch}.mp4');
      
      String transposeValue;
      switch (rotation) {
        case 90:
          transposeValue = '1'; // clockwise
          break;
        case 180:
          transposeValue = '2,transpose=2'; // flip twice
          break;
        case 270:
          transposeValue = '2'; // counter-clockwise
          break;
        default:
          transposeValue = '0';
      }
      
      final command = '-i "${videoFile.path}" '
          '-vf "transpose=$transposeValue" '
          '-c:a copy -preset ultrafast '
          '-y "$outputPath"';

      print('🔄 Rotating video locally: $rotation°');
      
      await FFmpegKit.executeAsync(command, null, null, (statistics) {
        if (statistics != null) {
          final progress = (statistics.getTime() / 100000.0).clamp(0.0, 0.9);
          onProgress(progress);
        }
      });

      await Future.delayed(const Duration(seconds: 2));
      
      final outputFile = File(outputPath);
      if (await outputFile.exists()) {
        onProgress(1.0);
        return outputFile;
      }
      return null;
    } catch (e) {
      print('❌ Rotation error: $e');
      return null;
    }
  }

  /// Crop video to aspect ratio (9:16, 1:1, 16:9)
  static Future<File?> cropVideoLocal({
    required File videoFile,
    required String aspectRatio, // '9:16', '1:1', '16:9'
    required Function(double) onProgress,
  }) async {
    try {
      final outputPath = await _getOutputPath('cropped_${DateTime.now().millisecondsSinceEpoch}.mp4');
      
      String cropFilter;
      switch (aspectRatio) {
        case '9:16':
          cropFilter = 'crop=ih*9/16:ih'; // Vertical
          break;
        case '1:1':
          cropFilter = 'crop=min(iw\\,ih):min(iw\\,ih)'; // Square
          break;
        case '16:9':
          cropFilter = 'crop=iw:iw*9/16'; // Horizontal
          break;
        default:
          cropFilter = 'crop=ih*9/16:ih';
      }
      
      final command = '-i "${videoFile.path}" '
          '-vf "$cropFilter" '
          '-c:a copy -preset ultrafast '
          '-y "$outputPath"';

      print('✂️ Cropping video locally: $aspectRatio');
      
      await FFmpegKit.executeAsync(command, null, null, (statistics) {
        if (statistics != null) {
          final progress = (statistics.getTime() / 100000.0).clamp(0.0, 0.9);
          onProgress(progress);
        }
      });

      await Future.delayed(const Duration(seconds: 2));
      
      final outputFile = File(outputPath);
      if (await outputFile.exists()) {
        onProgress(1.0);
        return outputFile;
      }
      return null;
    } catch (e) {
      print('❌ Crop error: $e');
      return null;
    }
  }

  /// Merge multiple videos
  static Future<File?> mergeVideosLocal({
    required List<File> videoFiles,
    required Function(double) onProgress,
  }) async {
    try {
      if (videoFiles.length < 2) {
        throw Exception('Need at least 2 videos to merge');
      }

      final outputPath = await _getOutputPath('merged_${DateTime.now().millisecondsSinceEpoch}.mp4');
      
      // Create concat file
      final tempDir = await getTemporaryDirectory();
      final concatFile = File('${tempDir.path}/concat_${DateTime.now().millisecondsSinceEpoch}.txt');
      
      final concatContent = videoFiles.map((f) => "file '${f.path}'").join('\n');
      await concatFile.writeAsString(concatContent);
      
      final command = '-f concat -safe 0 -i "${concatFile.path}" '
          '-c copy '
          '-y "$outputPath"';

      print('🎬 Merging ${videoFiles.length} videos locally');
      
      await FFmpegKit.executeAsync(command, null, null, (statistics) {
        if (statistics != null) {
          final progress = (statistics.getTime() / 100000.0).clamp(0.0, 0.9);
          onProgress(progress);
        }
      });

      await Future.delayed(const Duration(seconds: 3));
      
      // Clean up concat file
      await concatFile.delete();
      
      final outputFile = File(outputPath);
      if (await outputFile.exists()) {
        onProgress(1.0);
        return outputFile;
      }
      return null;
    } catch (e) {
      print('❌ Merge error: $e');
      return null;
    }
  }

  /// Add blur effect
  static Future<File?> addBlurEffectLocal({
    required File videoFile,
    double blurAmount = 5.0, // 1-20
    required Function(double) onProgress,
  }) async {
    try {
      final outputPath = await _getOutputPath('blur_${DateTime.now().millisecondsSinceEpoch}.mp4');
      
      final command = '-i "${videoFile.path}" '
          '-vf "boxblur=$blurAmount:1" '
          '-c:a copy -preset ultrafast '
          '-y "$outputPath"';

      print('🌫️ Adding blur effect locally');
      
      await FFmpegKit.executeAsync(command, null, null, (statistics) {
        if (statistics != null) {
          final progress = (statistics.getTime() / 100000.0).clamp(0.0, 0.9);
          onProgress(progress);
        }
      });

      await Future.delayed(const Duration(seconds: 2));
      
      final outputFile = File(outputPath);
      if (await outputFile.exists()) {
        onProgress(1.0);
        return outputFile;
      }
      return null;
    } catch (e) {
      print('❌ Blur effect error: $e');
      return null;
    }
  }

  /// Reverse video
  static Future<File?> reverseVideoLocal({
    required File videoFile,
    required Function(double) onProgress,
  }) async {
    try {
      final outputPath = await _getOutputPath('reverse_${DateTime.now().millisecondsSinceEpoch}.mp4');
      
      final command = '-i "${videoFile.path}" '
          '-vf "reverse" -af "areverse" '
          '-preset ultrafast '
          '-y "$outputPath"';

      print('⏪ Reversing video locally');
      
      await FFmpegKit.executeAsync(command, null, null, (statistics) {
        if (statistics != null) {
          final progress = (statistics.getTime() / 100000.0).clamp(0.0, 0.9);
          onProgress(progress);
        }
      });

      await Future.delayed(const Duration(seconds: 3));
      
      final outputFile = File(outputPath);
      if (await outputFile.exists()) {
        onProgress(1.0);
        return outputFile;
      }
      return null;
    } catch (e) {
      print('❌ Reverse error: $e');
      return null;
    }
  }

  /// Extract audio from video
  static Future<File?> extractAudioLocal({
    required File videoFile,
    String format = 'mp3', // mp3, aac, wav
    required Function(double) onProgress,
  }) async {
    try {
      final outputPath = await _getOutputPath('audio_${DateTime.now().millisecondsSinceEpoch}.$format');
      
      final command = '-i "${videoFile.path}" '
          '-vn -acodec ${format == 'mp3' ? 'libmp3lame' : format} '
          '-y "$outputPath"';

      print('🎵 Extracting audio locally');
      
      await FFmpegKit.executeAsync(command, null, null, (statistics) {
        if (statistics != null) {
          final progress = (statistics.getTime() / 100000.0).clamp(0.0, 0.9);
          onProgress(progress);
        }
      });

      await Future.delayed(const Duration(seconds: 2));
      
      final outputFile = File(outputPath);
      if (await outputFile.exists()) {
        onProgress(1.0);
        return outputFile;
      }
      return null;
    } catch (e) {
      print('❌ Audio extraction error: $e');
      return null;
    }
  }

  /// Add video transition between clips
  static Future<File?> addTransitionLocal({
    required File video1,
    required File video2,
    String transition = 'fade', // fade, wipe, slide
    double duration = 1.0,
    required Function(double) onProgress,
  }) async {
    try {
      final outputPath = await _getOutputPath('transition_${DateTime.now().millisecondsSinceEpoch}.mp4');
      
      String transitionFilter;
      switch (transition) {
        case 'fade':
          transitionFilter = 'xfade=transition=fade:duration=$duration:offset=0';
          break;
        case 'wipe':
          transitionFilter = 'xfade=transition=wipeleft:duration=$duration:offset=0';
          break;
        case 'slide':
          transitionFilter = 'xfade=transition=slideleft:duration=$duration:offset=0';
          break;
        default:
          transitionFilter = 'xfade=transition=fade:duration=$duration:offset=0';
      }
      
      final command = '-i "${video1.path}" -i "${video2.path}" '
          '-filter_complex "$transitionFilter" '
          '-c:v libx264 -preset ultrafast '
          '-y "$outputPath"';

      print('🎬 Adding transition locally');
      
      await FFmpegKit.executeAsync(command, null, null, (statistics) {
        if (statistics != null) {
          final progress = (statistics.getTime() / 100000.0).clamp(0.0, 0.9);
          onProgress(progress);
        }
      });

      await Future.delayed(const Duration(seconds: 3));
      
      final outputFile = File(outputPath);
      if (await outputFile.exists()) {
        onProgress(1.0);
        return outputFile;
      }
      return null;
    } catch (e) {
      print('❌ Transition error: $e');
      return null;
    }
  }

  // Helper method to get output path
  static Future<String> _getOutputPath(String filename) async {
    final tempDir = await getTemporaryDirectory();
    return '${tempDir.path}/$filename';
  }
}