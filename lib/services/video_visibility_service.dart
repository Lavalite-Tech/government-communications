// Step 1: Create a new file: lib/services/video_visibility_service.dart

import 'package:flutter/material.dart';

class VideoVisibilityService extends ChangeNotifier {
  static final VideoVisibilityService _instance = VideoVisibilityService._internal();
  factory VideoVisibilityService() => _instance;
  VideoVisibilityService._internal();

  String? _activeVideoPostId;
  bool _isScreenActive = true;
  final Map<String, GlobalKey> _videoKeys = {};
  final Map<String, double> _videoCenterOffsets = {};

  String? get activeVideoPostId => _activeVideoPostId;
  bool get isScreenActive => _isScreenActive;

  void registerVideo(String postId, GlobalKey key) {
    _videoKeys[postId] = key;
  }

  void unregisterVideo(String postId) {
    _videoKeys.remove(postId);
    _videoCenterOffsets.remove(postId);
    if (_activeVideoPostId == postId) {
      _activeVideoPostId = null;
      notifyListeners();
    }
  }

  void updateVideoPosition(String postId, double centerOffset) {
    _videoCenterOffsets[postId] = centerOffset;
  }

  void calculateActiveVideo(double screenHeight) {
    if (!_isScreenActive || _videoCenterOffsets.isEmpty) {
      if (_activeVideoPostId != null) {
        _activeVideoPostId = null;
        notifyListeners();
      }
      return;
    }

    final screenCenter = screenHeight / 2;
    String? closestPostId;
    double minDistance = double.infinity;

    _videoCenterOffsets.forEach((postId, centerY) {
      // Only consider videos that are at least 40% visible
      final distance = (centerY - screenCenter).abs();
      if (distance < minDistance && distance < screenHeight * 0.4) {
        minDistance = distance;
        closestPostId = postId;
      }
    });

    if (closestPostId != _activeVideoPostId) {
      _activeVideoPostId = closestPostId;
      notifyListeners();
    }
  }

  void setScreenActive(bool active) {
    if (_isScreenActive != active) {
      _isScreenActive = active;
      if (!active) {
        _activeVideoPostId = null;
      }
      notifyListeners();
    }
  }

  void pauseAllVideos() {
    _activeVideoPostId = null;
    notifyListeners();
  }

  bool shouldPlay(String postId) {
    return _isScreenActive && _activeVideoPostId == postId;
  }
}