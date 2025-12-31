import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';

/// ✅ GOOGLE PLAY COMPLIANT: Uses MediaStore API approach
/// This helper requests ONLY media permissions (not All Files Access)
class PermissionHelper {
  /// Request storage permission using MediaStore API approach
  /// ✅ Compliant with Google Play's media-only access policy
  static Future<bool> requestStoragePermission(BuildContext context) async {
    if (!Platform.isAndroid) {
      return true; // iOS handles permissions differently
    }

    try {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      final sdkInt = androidInfo.version.sdkInt;
      
      print('📱 Device Android SDK: $sdkInt');

      // ✅ Android 13+ (API 33+) - Use granular media permissions (MediaStore)
      if (sdkInt >= 33) {
        return await _requestAndroid13MediaPermissions(context);
      }
      // ✅ Android 10-12 (API 30-32) - Use READ_EXTERNAL_STORAGE (Scoped Storage)
      else if (sdkInt >= 30) {
        return await _requestAndroid10Plus(context);
      }
      // ✅ Android 10 and below - Use WRITE_EXTERNAL_STORAGE
      else {
        return await _requestLegacyStoragePermissions(context);
      }
    } catch (e) {
      print('❌ Error requesting storage permission: $e');
      _showPermissionError(context, e.toString());
      return false;
    }
  }

  /// ✅ Android 13+ (API 33+) - Request ONLY media permissions
  /// This is COMPLIANT with Google Play's MediaStore requirement
  static Future<bool> _requestAndroid13MediaPermissions(BuildContext context) async {
    print('🔐 Using MediaStore API for Android 13+');
    
    // Check current status
    final videoStatus = await Permission.videos.status;
    final photoStatus = await Permission.photos.status;
    final audioStatus = await Permission.audio.status;
    
    print('🔐 Video: $videoStatus | Photo: $photoStatus | Audio: $audioStatus');
    
    // Already granted
    if (videoStatus.isGranted && photoStatus.isGranted && audioStatus.isGranted) {
      print('✅ All media permissions already granted');
      return true;
    }
    
    // Show rationale
    if (videoStatus.isDenied || photoStatus.isDenied || audioStatus.isDenied) {
      final shouldRequest = await _showPermissionRationaleDialog(
        context,
        'Media Access Needed',
        'Mash needs permission to save and access videos, photos, and audio files using secure MediaStore API.',
      );
      
      if (!shouldRequest) return false;
    }
    
    // ✅ Request ONLY media permissions (MediaStore approach)
    final Map<Permission, PermissionStatus> statuses = await [
      Permission.videos,
      Permission.photos,
      Permission.audio,
    ].request();

    print('🔐 MediaStore permissions after request: $statuses');

    final allGranted = statuses.values.every((status) => status.isGranted);
    
    if (!allGranted) {
      final anyPermanentlyDenied = statuses.values.any((status) => status.isPermanentlyDenied);
      
      if (anyPermanentlyDenied) {
        await _showPermissionSettingsDialog(
          context,
          'Media Permissions Required',
          'Mash uses MediaStore API to save media files. Please enable media permissions in settings.',
        );
        return false;
      }
      
      return false;
    }

    print('✅ All MediaStore permissions granted');
    return true;
  }

  /// ✅ Android 10-12 (API 30-32) - Use Scoped Storage
  static Future<bool> _requestAndroid10Plus(BuildContext context) async {
    print('🔐 Using Scoped Storage for Android 10-12');
    
    var status = await Permission.storage.status;
    print('🔐 Storage status: $status');

    if (status.isGranted) {
      return true;
    }

    if (status.isDenied) {
      final shouldRequest = await _showPermissionRationaleDialog(
        context,
        'Storage Access Needed',
        'Mash needs permission to save media files using Android\'s secure storage system.',
      );
      
      if (!shouldRequest) return false;
      
      status = await Permission.storage.request();
      print('🔐 After request: $status');
    }

    if (status.isPermanentlyDenied) {
      await _showPermissionSettingsDialog(
        context,
        'Storage Permission Required',
        'Please enable storage permission in settings to save media files.',
      );
      return false;
    }

    return status.isGranted;
  }

  /// ✅ Android 9 and below - Legacy storage
  static Future<bool> _requestLegacyStoragePermissions(BuildContext context) async {
    print('🔐 Using legacy storage for Android 9 and below');
    
    var status = await Permission.storage.status;

    if (status.isGranted) {
      return true;
    }

    if (status.isDenied) {
      final shouldRequest = await _showPermissionRationaleDialog(
        context,
        'Storage Access Needed',
        'Mash needs permission to save media files to your device.',
      );
      
      if (!shouldRequest) return false;
      
      status = await Permission.storage.request();
    }

    if (status.isPermanentlyDenied) {
      await _showPermissionSettingsDialog(
        context,
        'Storage Permission Required',
        'Please enable storage permission in settings.',
      );
      return false;
    }

    return status.isGranted;
  }

  /// Request camera permission
  static Future<bool> requestCameraPermission(BuildContext context) async {
    var status = await Permission.camera.status;
    
    if (status.isGranted) return true;
    
    if (status.isDenied) {
      final shouldRequest = await _showPermissionRationaleDialog(
        context,
        'Camera Access Needed',
        'Mash needs camera access to capture photos and videos.',
      );
      
      if (!shouldRequest) return false;
      status = await Permission.camera.request();
    }

    if (status.isPermanentlyDenied) {
      await _showPermissionSettingsDialog(
        context,
        'Camera Permission Required',
        'Please enable camera permission in settings.',
      );
      return false;
    }

    return status.isGranted;
  }

  /// Request microphone permission
  static Future<bool> requestMicrophonePermission(BuildContext context) async {
    var status = await Permission.microphone.status;
    
    if (status.isGranted) return true;
    
    if (status.isDenied) {
      final shouldRequest = await _showPermissionRationaleDialog(
        context,
        'Microphone Access Needed',
        'Mash needs microphone access to record audio and voice messages.',
      );
      
      if (!shouldRequest) return false;
      status = await Permission.microphone.request();
    }

    if (status.isPermanentlyDenied) {
      await _showPermissionSettingsDialog(
        context,
        'Microphone Permission Required',
        'Please enable microphone permission in settings.',
      );
      return false;
    }

    return status.isGranted;
  }

  /// Request audio recording permissions (microphone + storage)
  static Future<bool> requestAudioRecordingPermissions(BuildContext context) async {
    final micGranted = await requestMicrophonePermission(context);
    if (!micGranted) return false;
    
    final storageGranted = await requestStoragePermission(context);
    return storageGranted;
  }

  /// Show rationale dialog
  static Future<bool> _showPermissionRationaleDialog(
    BuildContext context,
    String title,
    String message,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.info_outline, color: Colors.blue.shade600),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 18))),
          ],
        ),
        content: Text(message),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade600,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  /// Show settings dialog
  static Future<void> _showPermissionSettingsDialog(
    BuildContext context,
    String title,
    String message,
  ) async {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.settings, color: Colors.orange.shade600),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 18))),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'To enable permissions:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '1. Tap "Open Settings" below\n'
                    '2. Tap "Permissions"\n'
                    '3. Enable required media permissions',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
          ],
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              Navigator.of(context).pop();
              await openAppSettings();
            },
            icon: const Icon(Icons.settings, size: 18),
            label: const Text('Open Settings'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade600,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  /// Show error dialog
  static void _showPermissionError(BuildContext context, String error) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red.shade600),
            const SizedBox(width: 12),
            const Text('Permission Error'),
          ],
        ),
        content: Text('Error requesting permissions:\n\n$error'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  /// Check if storage permission is granted
  static Future<bool> isStoragePermissionGranted() async {
    if (!Platform.isAndroid) return true;

    try {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      final sdkInt = androidInfo.version.sdkInt;

      if (sdkInt >= 33) {
        // Android 13+ - Check media permissions
        final videos = await Permission.videos.isGranted;
        final photos = await Permission.photos.isGranted;
        final audio = await Permission.audio.isGranted;
        return videos && photos && audio;
      } else {
        // Android 12 and below
        return await Permission.storage.isGranted;
      }
    } catch (e) {
      print('❌ Error checking storage permission: $e');
      return false;
    }
  }

  /// Get permission statuses for debugging
  static Future<Map<String, PermissionStatus>> getPermissionStatuses() async {
    final statuses = <String, PermissionStatus>{};
    
    if (Platform.isAndroid) {
      final androidInfo = await DeviceInfoPlugin().androidInfo;
      final sdkInt = androidInfo.version.sdkInt;

      if (sdkInt >= 33) {
        statuses['videos'] = await Permission.videos.status;
        statuses['photos'] = await Permission.photos.status;
        statuses['audio'] = await Permission.audio.status;
      } else {
        statuses['storage'] = await Permission.storage.status;
      }
      
      statuses['camera'] = await Permission.camera.status;
      statuses['microphone'] = await Permission.microphone.status;
    }
    
    return statuses;
  }
}