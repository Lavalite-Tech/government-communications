import 'dart:async';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:media_scanner/media_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;

/// ✅ GOOGLE PLAY COMPLIANT: Uses MediaStore API for Android 10+
class VideoProcessingService {
  /// Platform channel for MediaStore operations
  static const mediaStoreChannel = MethodChannel('com.lavalite.mash_social_media/mediastore');
  
  /// Platform channel for media scanning (legacy)
  static const mediaScannerChannel = MethodChannel('com.lavalite.mash_social_media/media_scanner');
  
  // =======================================================
  // ✅ CURRENT / ACTIVE FUNCTIONS (Google Play Compliant)
  // =======================================================

  /// Download video and save using MediaStore API (Android 10+)
  /// ✅ This is COMPLIANT with Google Play's requirements
  static Future<String> downloadVideoOnly({
    required String videoUrl,
    required String fileName,
    Function(double)? onProgress,
  }) async {
    try {
      print('🎬 VideoProcessingService: Starting MediaStore-compliant download');

      // 1. Download to temp directory first
      final tempDir = await getTemporaryDirectory();
      final tempFilePath = '${tempDir.path}/$fileName';
      
      print('🎬 Downloading to temp: $tempFilePath');
      await _downloadFile(videoUrl, tempFilePath, onProgress);
      
      // 2. ✅ Use MediaStore API on Android 10+ (Google Play Compliant)
      if (Platform.isAndroid) {
        try {
          print('🎬 Saving via MediaStore API...');
          final savedPath = await _saveVideoUsingMediaStore(tempFilePath, fileName);
          
          // Clean up temp file
          await File(tempFilePath).delete();
          
          print('✅ Video saved via MediaStore: $savedPath');
          return savedPath;
          
        } catch (e) {
          print('⚠️ MediaStore API failed, using fallback: $e');
          // Fallback to old method (still works on older devices)
          return await _fallbackDownload(tempFilePath, fileName);
        }
      } else {
        // iOS or other platforms
        return tempFilePath;
      }
      
    } catch (e) {
      print('❌ VideoProcessingService: Error downloading video: $e');
      rethrow;
    }
  }

  /// ✅ Save video using MediaStore API (Google Play Compliant)
  static Future<String> _saveVideoUsingMediaStore(String tempFilePath, String fileName) async {
    try {
      final savedPath = await mediaStoreChannel.invokeMethod('saveVideoToMediaStore', {
        'filePath': tempFilePath,
        'fileName': fileName,
        'mimeType': 'video/mp4',
      });
      
      return savedPath as String;
    } catch (e) {
      print('❌ MediaStore save failed: $e');
      rethrow;
    }
  }

  /// Fallback method for older Android versions or if MediaStore fails
  static Future<String> _fallbackDownload(String tempFilePath, String fileName) async {
    try {
      final downloadsDir = await getPublicDownloadsDirectory();
      
      if (!await downloadsDir.exists()) {
        await downloadsDir.create(recursive: true);
      }
      
      final finalPath = '${downloadsDir.path}/$fileName';
      
      // Copy from temp to downloads
      await File(tempFilePath).copy(finalPath);
      await File(tempFilePath).delete();
      
      // Scan the file
      await _scanMediaFile(finalPath);
      
      print('✅ Fallback download complete: $finalPath');
      return finalPath;
      
    } catch (e) {
      print('❌ Fallback download failed: $e');
      rethrow;
    }
  }

  /// Download file from URL with progress reporting
  static Future<File> _downloadFile(String url, String savePath, Function(double)? onProgress) async {
    final file = File(savePath);
    
    try {
      final request = http.Request('GET', Uri.parse(url));
      final response = await request.send();

      if (response.statusCode != 200) {
        throw Exception('Failed to download video: ${response.statusCode}');
      }
      
      final completer = Completer<File>();
      final contentLength = response.contentLength;
      var downloadedBytes = 0;
      final sink = file.openWrite();

      response.stream.listen(
        (List<int> chunk) {
          sink.add(chunk);
          downloadedBytes += chunk.length;

          if (contentLength != null) {
            final progress = downloadedBytes / contentLength;
            onProgress?.call(progress);
          }
        },
        onDone: () async {
          await sink.close();
          final fileSize = await file.length();
          print('✅ Downloaded file size: ${(fileSize / 1024 / 1024).toStringAsFixed(2)} MB');
          completer.complete(file);
        },
        onError: (e) {
          sink.close();
          completer.completeError(e);
        },
        cancelOnError: true,
      );

      return completer.future;

    } catch (e) {
      print('❌ VideoProcessingService: Error downloading file: $e');
      rethrow;
    }
  }
  
  /// Scan media file to make it visible in gallery (legacy method)
  static Future<void> _scanMediaFile(String filePath) async {
    if (Platform.isAndroid) {
      try {
        final file = File(filePath);
        if (!await file.exists()) {
          return;
        }
        
        // Use media_scanner plugin
        try {
          await MediaScanner.loadMedia(path: filePath);
        } catch (e) {
          // Fallback to platform channel
          try {
            await mediaScannerChannel.invokeMethod('scanFile', {'path': filePath});
          } catch (e) {
            print('⚠️ Failed to scan media file: $e');
          }
        }
      } catch (e) {
        print('❌ Error in _scanMediaFile: $e');
      }
    }
  }
  
  /// Get the public Downloads directory (legacy fallback)
  static Future<Directory> getPublicDownloadsDirectory() async {
    if (Platform.isAndroid) {
      try {
        final knownPaths = [
          '/storage/emulated/0/Download',
          '/storage/emulated/0/Downloads',
          '/sdcard/Download',
          '/sdcard/Downloads',
        ];
        
        for (final downloadPath in knownPaths) {
          final dir = Directory(downloadPath);
          if (await dir.exists()) {
            return dir;
          }
        }
        
        final externalDir = await getExternalStorageDirectory();
        if (externalDir != null) {
          final externalPath = externalDir.path;
          
          if (externalPath.contains('/Android/data/')) {
            final parts = externalPath.split('/Android/data/');
            if (parts.isNotEmpty) {
              final downloadsPath = '${parts[0]}/Download';
              final downloadsDir = Directory(downloadsPath);
              
              if (!await downloadsDir.exists()) {
                await downloadsDir.create(recursive: true);
              }
              return downloadsDir;
            }
          }
        }
        
        throw Exception('Could not determine a public Downloads directory');
        
      } catch (e) {
        throw Exception('Error getting Downloads directory: $e');
      }
    } else {
      final directory = await getApplicationDocumentsDirectory();
      final downloadsDir = Directory('${directory.path}/Downloads');
      if (!await downloadsDir.exists()) {
        await downloadsDir.create(recursive: true);
      }
      return downloadsDir;
    }
  }

  /// Get a user-friendly string for the downloads location
  static Future<String> getDownloadsLocationString() async {
    try {
      if (Platform.isAndroid) {
        return 'Movies > Mash'; // MediaStore saves to Movies/Mash
      }
      
      final dir = await getPublicDownloadsDirectory();
      final p = dir.path;
      
      if (p.contains('/storage/emulated/0/')) {
        return 'Internal Storage > Download';
      } else if (p.contains('/sdcard/')) {
        return 'SD Card > Download';
      }
      
      return p;
    } catch (e) {
      return 'Downloads folder';
    }
  }

  // =======================================================
  // ⛔ DEPRECATED / OBSOLETE FUNCTIONS (Kept for compatibility)
  // =======================================================

  @Deprecated('Use downloadVideoOnly instead.')
  static Future<String> attachOutroAndSave({
    required String videoUrl,
    required String fileName,
    Function(double)? onProgress,
  }) async {
    throw UnsupportedError('attachOutroAndSave is deprecated. Use downloadVideoOnly.');
  }

  @Deprecated('Obsolete.')
  static Future<String> _mergeVideosRobust(
    String originalPath,
    String outroPath,
    String outputFileName,
    Function(double)? onProgress,
  ) async {
    throw UnsupportedError('_mergeVideosRobust is deprecated.');
  }

  @Deprecated('Obsolete.')
  static Future<String> _mergeWithComplexFilter(
    String originalPath,
    String outroPath,
    String outputPath,
  ) async {
    throw UnsupportedError('_mergeWithComplexFilter is deprecated.');
  }

  @Deprecated('Obsolete.')
  static Future<String> _mergeWithConcatProtocol(
    String originalPath,
    String outroPath,
    String outputPath,
  ) async {
    throw UnsupportedError('_mergeWithConcatProtocol is deprecated.');
  }
  
  @Deprecated('Obsolete.')
  static Future<String> _mergeWithFileList(
    String originalPath,
    String outroPath,
    String outputPath,
  ) async {
    throw UnsupportedError('_mergeWithFileList is deprecated.');
  }

  @Deprecated('Obsolete.')
  static Future<String> _verifyOutputFile(String outputPath, String originalPath) async {
    throw UnsupportedError('_verifyOutputFile is deprecated.');
  }

  @Deprecated('Obsolete.')
  static Future<String> _copyOutroFromAssets(Directory tempDir) async {
    throw UnsupportedError('_copyOutroFromAssets is deprecated.');
  }

  @Deprecated('Obsolete.')
  static String _escapePath(String path) {
    throw UnsupportedError('_escapePath is deprecated.');
  }

  @Deprecated('Obsolete.')
  static Future<void> _safeDelete(String filePath) async {
    try {
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {}
  }

  @Deprecated('Obsolete.')
  static Future<void> _cleanupTempFiles(List<String> filePaths) async {
    for (final p in filePaths) {
      await _safeDelete(p);
    }
  }

  @Deprecated('Obsolete.')
  static Future<bool> verifyOutroAsset() async {
    return false;
  }
}