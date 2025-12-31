import 'dart:io';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit_config.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:path_provider/path_provider.dart';

class AudioProcessorService {
  /// Process story with audio client-side
  static Future<File?> processStoryWithAudio({
    required File mediaFile,
    required String mediaType,
    required File audioFile,
    required double startTime,
    required double endTime,
    required double volume,
    required Function(String, double) onProgress,
  }) async {
    try {
      onProgress('Starting processing...', 0.0);
      
      // Create temp directory
      final tempDir = await getTemporaryDirectory();
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      
      // Step 1: Trim audio (0.0 - 0.3)
      onProgress('Trimming audio...', 0.1);
      final trimmedAudio = await _trimAudio(
        audioFile: audioFile,
        startTime: startTime,
        endTime: endTime,
        outputDir: tempDir.path,
        timestamp: timestamp,
      );
      
      if (trimmedAudio == null) {
        throw Exception('Failed to trim audio');
      }
      
      onProgress('Audio trimmed successfully', 0.3);
      
      // Step 2: Create video with audio (0.3 - 1.0)
      File? outputVideo;
      if (mediaType == 'image') {
        onProgress('Creating video from image...', 0.5);
        outputVideo = await _createVideoFromImage(
          imageFile: mediaFile,
          audioFile: trimmedAudio,
          duration: endTime - startTime,
          volume: volume,
          outputDir: tempDir.path,
          timestamp: timestamp,
          onProgress: (progress) => onProgress('Creating video...', 0.5 + (progress * 0.4)),
        );
      } else {
        onProgress('Merging video with audio...', 0.5);
        outputVideo = await _mergeVideoWithAudio(
          videoFile: mediaFile,
          audioFile: trimmedAudio,
          volume: volume,
          outputDir: tempDir.path,
          timestamp: timestamp,
          onProgress: (progress) => onProgress('Merging...', 0.5 + (progress * 0.4)),
        );
      }
      
      // Cleanup trimmed audio
      if (await trimmedAudio.exists()) {
        await trimmedAudio.delete();
      }
      
      onProgress('Processing complete!', 1.0);
      return outputVideo;
      
    } catch (e) {
      print('❌ Processing error: $e');
      return null;
    }
  }
  
  /// Trim audio to specified time range
  static Future<File?> _trimAudio({
    required File audioFile,
    required double startTime,
    required double endTime,
    required String outputDir,
    required int timestamp,
  }) async {
    try {
      final duration = endTime - startTime;
      final outputPath = '$outputDir/trimmed_audio_$timestamp.aac';
      
      // FFmpeg command to trim audio
      final command = '-i "${audioFile.path}" -ss $startTime -t $duration -c:a aac -b:a 128k -ar 44100 -y "$outputPath"';
      
      print('🎵 Trimming audio: $command');
      
      final session = await FFmpegKit.execute(command);
      final returnCode = await session.getReturnCode();
      
      if (ReturnCode.isSuccess(returnCode)) {
        print('✅ Audio trimmed successfully');
        return File(outputPath);
      } else {
        print('❌ Audio trim failed: $returnCode');
        final logs = await session.getAllLogsAsString();
        print('Error output: $logs');
        return null;
      }
    } catch (e) {
      print('❌ Error trimming audio: $e');
      return null;
    }
  }
  
  /// Create video from static image with audio
  static Future<File?> _createVideoFromImage({
    required File imageFile,
    required File audioFile,
    required double duration,
    required double volume,
    required String outputDir,
    required int timestamp,
    required Function(double) onProgress,
  }) async {
    double currentProgress = 0.0;
    
    try {
      final outputPath = '$outputDir/story_video_$timestamp.mp4';
      final maxDuration = duration > 30 ? 30 : duration;
      
      // Setup statistics callback before executing
      FFmpegKitConfig.enableStatisticsCallback((statistics) {
        final time = statistics.getTime() / 1000.0; // Convert ms to seconds
        if (time > 0 && maxDuration > 0) {
          currentProgress = (time / maxDuration).clamp(0.0, 0.95);
          onProgress(currentProgress);
        }
      });
      
      // FFmpeg command - optimized for mobile
      final command = '-loop 1 -framerate 25 -t $maxDuration -i "${imageFile.path}" '
          '-i "${audioFile.path}" '
          '-vf "scale=480:854:force_original_aspect_ratio=decrease,pad=480:854:(ow-iw)/2:(oh-ih)/2,format=yuv420p" '
          '-af "volume=$volume" '
          '-c:v libx264 -preset ultrafast -crf 28 -tune stillimage '
          '-c:a aac -b:a 96k -ar 44100 '
          '-shortest -movflags +faststart '
          '-y "$outputPath"';
      
      print('🎬 Creating video from image...');
      
      final session = await FFmpegKit.execute(command);
      final returnCode = await session.getReturnCode();
      
      // Disable statistics callback
      FFmpegKitConfig.enableStatisticsCallback(null);
      
      if (ReturnCode.isSuccess(returnCode)) {
        print('✅ Video created successfully');
        onProgress(1.0);
        return File(outputPath);
      } else {
        print('❌ Video creation failed: $returnCode');
        final logs = await session.getAllLogsAsString();
        print('Error output: $logs');
        return null;
      }
    } catch (e) {
      print('❌ Error creating video: $e');
      FFmpegKitConfig.enableStatisticsCallback(null);
      return null;
    }
  }
  
  /// Merge video with audio
  static Future<File?> _mergeVideoWithAudio({
    required File videoFile,
    required File audioFile,
    required double volume,
    required String outputDir,
    required int timestamp,
    required Function(double) onProgress,
  }) async {
    double currentProgress = 0.0;
    
    try {
      final outputPath = '$outputDir/story_merged_$timestamp.mp4';
      
      // Setup statistics callback
      FFmpegKitConfig.enableStatisticsCallback((statistics) {
        final time = statistics.getTime() / 1000.0; // Convert ms to seconds
        if (time > 0) {
          // Estimate progress (assume max 30s video)
          currentProgress = (time / 30.0).clamp(0.0, 0.95);
          onProgress(currentProgress);
        }
      });
      
      // FFmpeg command - replace video audio with new audio
      final command = '-i "${videoFile.path}" -i "${audioFile.path}" '
          '-vf "scale=480:854:force_original_aspect_ratio=decrease,pad=480:854:(ow-iw)/2:(oh-ih)/2,format=yuv420p" '
          '-af "volume=$volume" '
          '-c:v libx264 -preset ultrafast -crf 28 '
          '-c:a aac -b:a 96k -ar 44100 '
          '-map 0:v:0 -map 1:a:0 '
          '-shortest -movflags +faststart '
          '-y "$outputPath"';
      
      print('🎬 Merging video with audio...');
      
      final session = await FFmpegKit.execute(command);
      final returnCode = await session.getReturnCode();
      
      // Disable statistics callback
      FFmpegKitConfig.enableStatisticsCallback(null);
      
      if (ReturnCode.isSuccess(returnCode)) {
        print('✅ Video merged successfully');
        onProgress(1.0);
        return File(outputPath);
      } else {
        print('❌ Video merge failed: $returnCode');
        final logs = await session.getAllLogsAsString();
        print('Error output: $logs');
        return null;
      }
    } catch (e) {
      print('❌ Error merging video: $e');
      FFmpegKitConfig.enableStatisticsCallback(null);
      return null;
    }
  }
  
  /// Get audio duration using FFprobe
  static Future<double?> getAudioDuration(File audioFile) async {
    try {
      final session = await FFmpegKit.execute(
        '-i "${audioFile.path}" -show_entries format=duration -v quiet -of csv="p=0"'
      );
      
      final output = await session.getOutput();
      
      if (output != null && output.isNotEmpty) {
        final duration = double.tryParse(output.trim());
        print('📊 Audio duration: ${duration}s');
        return duration;
      }
      return null;
    } catch (e) {
      print('❌ Error getting audio duration: $e');
      return null;
    }
  }
  
  /// Get video duration
  static Future<double?> getVideoDuration(File videoFile) async {
    try {
      final session = await FFmpegKit.execute(
        '-i "${videoFile.path}" -show_entries format=duration -v quiet -of csv="p=0"'
      );
      
      final output = await session.getOutput();
      
      if (output != null && output.isNotEmpty) {
        final duration = double.tryParse(output.trim());
        print('📊 Video duration: ${duration}s');
        return duration;
      }
      return null;
    } catch (e) {
      print('❌ Error getting video duration: $e');
      return null;
    }
  }
  
  /// Cancel all ongoing FFmpeg sessions
  static Future<void> cancelAllSessions() async {
    try {
      await FFmpegKit.cancel();
      print('🛑 All FFmpeg sessions cancelled');
    } catch (e) {
      print('❌ Error cancelling sessions: $e');
    }
  }
}