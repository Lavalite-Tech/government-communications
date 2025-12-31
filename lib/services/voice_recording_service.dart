// services/voice_recording_service.dart
import 'dart:io';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:device_info_plus/device_info_plus.dart';

import '../utils/permission_helper.dart';

class VoiceRecordingService with ChangeNotifier {
  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isRecording = false;
  bool _isPlaying = false;
  String? _currentRecordingPath;
  int _recordingDuration = 0;
  Timer? _recordingTimer;
  String? _currentPlayingUrl;
  BuildContext? _context;

  bool get isRecording => _isRecording;
  bool get isPlaying => _isPlaying;
  String? get currentRecordingPath => _currentRecordingPath;
  int get recordingDuration => _recordingDuration;
  String? get currentPlayingUrl => _currentPlayingUrl;

  void setContext(BuildContext context) {
    _context = context;
  }

  Future<bool> _checkPermissions() async {
    final microphoneStatus = await Permission.microphone.status;
    
    bool storageGranted = await PermissionHelper.isStoragePermissionGranted();
    
    if (!microphoneStatus.isGranted) {
      final result = await Permission.microphone.request();
      if (!result.isGranted) return false;
    }

    if (!storageGranted) {
      if (_context != null) {
        return await PermissionHelper.requestStoragePermission(_context!);
      } else {
        final androidInfo = await DeviceInfoPlugin().androidInfo;
        final sdkInt = androidInfo.version.sdkInt;
        
        if (sdkInt >= 33) {
          final Map<Permission, PermissionStatus> statuses = await [
            Permission.videos,
            Permission.photos,
            Permission.audio,
          ].request();
          return statuses.values.every((status) => status.isGranted);
        } else {
          final status = await Permission.storage.request();
          return status.isGranted;
        }
      }
    }

    return true;
  }

  // FIXED: Properly handle file path and save to permanent location
  Future<bool> startRecording([BuildContext? context]) async {
    try {
      if (context != null) {
        _context = context;
      }
      
      bool hasPermission;
      if (_context != null) {
        hasPermission = await PermissionHelper.requestAudioRecordingPermissions(_context!);
      } else {
        hasPermission = await _checkPermissions();
      }

      if (!hasPermission) {
        print('❌ Microphone or storage permission denied');
        return false;
      }

      // FIXED: Use app's cache directory with explicit path
      final Directory appDir = await getApplicationCacheDirectory();
      final String dirPath = '${appDir.path}/voice_notes';
      
      // Create directory if it doesn't exist
      final voiceNotesDir = Directory(dirPath);
      if (!await voiceNotesDir.exists()) {
        await voiceNotesDir.create(recursive: true);
        print('📁 Created voice notes directory: $dirPath');
      }
      
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      _currentRecordingPath = '$dirPath/voice_note_$timestamp.m4a';

      print('🎤 Starting recording to: $_currentRecordingPath');

      // FIXED: Use RecordConfig with explicit path
      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
          numChannels: 1,
        ),
        path: _currentRecordingPath!,
      );

      _isRecording = true;
      _recordingDuration = 0;
      _startRecordingTimer();
      notifyListeners();
      
      print('🎤 Recording started successfully');
      print('🎤 Expected file path: $_currentRecordingPath');
      
      return true;
    } catch (e) {
      print('❌ Error starting recording: $e');
      debugPrint('Error starting recording: $e');
      return false;
    }
  }

  void _startRecordingTimer() {
    _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _recordingDuration++;
      notifyListeners();
    });
  }

  // FIXED: Properly handle file after recording stops
  Future<String?> stopRecording() async {
  if (!_isRecording) {
    print('⚠️ Not recording, cannot stop');
    return null;
  }

  try {
    print('🎤 Stopping recording...');
    
    // Stop the recorder
    final String? recordedPath = await _audioRecorder.stop();
    
    _isRecording = false;
    _recordingTimer?.cancel();
    _recordingTimer = null;
    
    print('🎤 Recorder stopped');
    print('🎤 Returned path: $recordedPath');
    print('🎤 Expected path: $_currentRecordingPath');
    
    // Determine the actual file path
    String? finalPath;
    
    // Priority 1: Use the path returned by the recorder
    if (recordedPath != null && recordedPath.isNotEmpty) {
      final recordedFile = File(recordedPath);
      if (await recordedFile.exists()) {
        print('✅ File exists at returned path: $recordedPath');
        finalPath = recordedPath;
      }
    }
    
    // Priority 2: Use our expected path
    if (finalPath == null && _currentRecordingPath != null) {
      final expectedFile = File(_currentRecordingPath!);
      if (await expectedFile.exists()) {
        print('✅ File exists at expected path: $_currentRecordingPath');
        finalPath = _currentRecordingPath;
      }
    }
    
    // Priority 3: Search for the file
    if (finalPath == null) {
      final Directory appDir = await getApplicationCacheDirectory();
      final voiceNotesDir = Directory('${appDir.path}/voice_notes');
      
      if (await voiceNotesDir.exists()) {
        final files = await voiceNotesDir.list().toList();
        for (var file in files) {
          if (file is File && file.path.endsWith('.m4a')) {
            // Use the most recent file
            final stat = await file.stat();
            final fiveMinutesAgo = DateTime.now().subtract(Duration(minutes: 5));
            if (stat.modified.isAfter(fiveMinutesAgo)) {
              finalPath = file.path;
              print('✅ Found recent file: $finalPath');
              break;
            }
          }
        }
      }
    }
    
    if (finalPath != null) {
      final file = File(finalPath);
      final fileSize = await file.length();
      print('🎤 Recording saved successfully');
      print('📊 Final file path: $finalPath');
      print('📊 File size: ${fileSize ~/ 1024} KB');
      print('⏱️ Duration: $_recordingDuration seconds');
      
      notifyListeners();
      return finalPath;
    }
    
    throw Exception('Could not locate recorded file');
    
  } catch (e) {
    print('❌ Error stopping recording: $e');
    _isRecording = false;
    _recordingTimer?.cancel();
    _recordingTimer = null;
    notifyListeners();
    rethrow;
  }
}

  Future<void> cancelRecording() async {
    if (_isRecording) {
      print('🎤 Cancelling recording...');
      
      try {
        final path = await _audioRecorder.stop();
        
        // Try to delete the file
        if (path != null && path.isNotEmpty) {
          final file = File(path);
          if (await file.exists()) {
            await file.delete();
            print('🗑️ Recording file deleted: $path');
          }
        }
        
        // Also check our expected path
        if (_currentRecordingPath != null) {
          final expectedFile = File(_currentRecordingPath!);
          if (await expectedFile.exists()) {
            await expectedFile.delete();
            print('🗑️ Expected file deleted: $_currentRecordingPath');
          }
        }
      } catch (e) {
        print('⚠️ Error during cancellation cleanup: $e');
      }
      
      _isRecording = false;
      _recordingTimer?.cancel();
      _recordingTimer = null;
      _currentRecordingPath = null;
      _recordingDuration = 0;
      
      print('✅ Recording cancelled');
      notifyListeners();
    }
  }

  String formatDuration(int seconds) {
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final remainingSeconds = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$remainingSeconds';
  }

  void setPlayingState(bool playing, {String? url}) {
    _isPlaying = playing;
    _currentPlayingUrl = url;
    notifyListeners();
  }

  Future<bool> canRecord([BuildContext? context]) async {
    if (context != null) {
      _context = context;
    }
    
    final micGranted = await Permission.microphone.isGranted;
    final storageGranted = await PermissionHelper.isStoragePermissionGranted();
    
    print('🎤 Permission check - Microphone: $micGranted, Storage: $storageGranted');
    
    return micGranted && storageGranted;
  }

  Future<bool> requestRecordingPermissions(BuildContext context) async {
    _context = context;
    return await PermissionHelper.requestAudioRecordingPermissions(context);
  }

  // FIXED: Enhanced verification that checks multiple locations
  Future<bool> verifyRecordingFile(String filePath) async {
    try {
      print('🔍 Verifying file: $filePath');
      
      final file = File(filePath);
      if (!await file.exists()) {
        print('❌ File does not exist: $filePath');
        
        // Try to find the file in voice_notes directory
        final filename = filePath.split('/').last;
        final Directory appDir = await getApplicationCacheDirectory();
        final alternativePath = '${appDir.path}/voice_notes/$filename';
        
        print('🔍 Checking alternative path: $alternativePath');
        final altFile = File(alternativePath);
        if (await altFile.exists()) {
          print('✅ Found file at alternative path');
          return true;
        }
        
        return false;
      }

      final fileSize = await file.length();
      if (fileSize == 0) {
        print('❌ File is empty: $filePath');
        return false;
      }

      if (!filePath.toLowerCase().endsWith('.m4a')) {
        print('❌ Invalid file extension. Expected .m4a, got: $filePath');
        return false;
      }

      print('✅ File verification passed:');
      print('   Path: $filePath');
      print('   Size: ${fileSize ~/ 1024} KB');
      print('   Extension: .m4a');

      return true;
    } catch (e) {
      print('❌ File verification error: $e');
      return false;
    }
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _audioRecorder.dispose();
    super.dispose();
  }

  Future<void> _debugVoiceNoteFiles() async {
  try {
    final Directory appDir = await getApplicationCacheDirectory();
    final voiceNotesDir = Directory('${appDir.path}/voice_notes');
    
    print('🔍 DEBUG: Checking voice notes directory...');
    print('🔍 Directory path: ${voiceNotesDir.path}');
    
    if (await voiceNotesDir.exists()) {
      final files = await voiceNotesDir.list().toList();
      print('🔍 Found ${files.length} files:');
      
      for (var file in files) {
        if (file is File) {
          final stat = await file.stat();
          final size = await file.length();
          print('🔍 - ${file.path} (${size ~/ 1024} KB, modified: ${stat.modified})');
        }
      }
    } else {
      print('🔍 Voice notes directory does not exist');
    }
  } catch (e) {
    print('🔍 DEBUG error: $e');
  }
}
}