import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:http/http.dart' as http;

class ChewieVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final double? height;
  final bool autoPlay;

  const ChewieVideoPlayer({
    Key? key,
    required this.videoUrl,
    this.height,
    this.autoPlay = true,
  }) : super(key: key);

  @override
  _ChewieVideoPlayerState createState() => _ChewieVideoPlayerState();
}

class _ChewieVideoPlayerState extends State<ChewieVideoPlayer> 
    with AutomaticKeepAliveClientMixin<ChewieVideoPlayer> {
  
  @override
  bool get wantKeepAlive => true;
  
  late VideoPlayerController _videoController;
  ChewieController? _chewieController;
  bool _isInitializing = true;
  bool _hasError = false;
  String _errorMessage = '';
  int _errorStatusCode = 0;
  double? _aspectRatio;
  int _retryCount = 0;
  static const int _maxRetries = 2;
  bool _isVideoChecked = false;
  bool _useLowMemoryMode = false;

  @override
  void initState() {
    super.initState();
    _initializeVideoPlayer();
  }

  Future<void> _initializeVideoPlayer() async {
    try {
      if (mounted) {
        setState(() {
          _isInitializing = true;
          _hasError = false;
          _errorMessage = '';
        });
      }

      print('🎬 Initializing video: ${widget.videoUrl}');
      print('📱 Low memory mode: $_useLowMemoryMode');

      // Initialize with different configurations based on retry count
      if (_retryCount == 0) {
        // First attempt: Normal initialization
        _videoController = VideoPlayerController.network(
          widget.videoUrl,
          videoPlayerOptions: VideoPlayerOptions(
            mixWithOthers: true,
            allowBackgroundPlayback: false,
          ),
        );
      } else if (_retryCount == 1) {
        // Second attempt: Low memory mode
        _useLowMemoryMode = true;
        _videoController = VideoPlayerController.network(
          widget.videoUrl,
          videoPlayerOptions: VideoPlayerOptions(
            mixWithOthers: false, // Reduce memory usage
            allowBackgroundPlayback: false,
          ),
        );
      } else {
        // Third attempt: Use file caching approach
        await _initializeWithCache();
        return;
      }

      // Add error listener
      _videoController.addListener(_videoControllerListener);

      // Initialize with timeout
      await _videoController.initialize().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw VideoException('Video loading timed out', 408);
        },
      );

      // Get aspect ratio with validation
      final videoAspectRatio = _videoController.value.aspectRatio;
      _aspectRatio = _validateAspectRatio(videoAspectRatio);

      print('✅ Video initialized. Aspect ratio: $_aspectRatio');
      
      // Create Chewie controller with compatibility options
      _chewieController = ChewieController(
        videoPlayerController: _videoController,
        autoPlay: widget.autoPlay,
        looping: false,
        allowFullScreen: true,
        allowMuting: true,
        showControls: true,
        aspectRatio: _aspectRatio,
        materialProgressColors: ChewieProgressColors(
          playedColor: Colors.red,
          handleColor: Colors.red,
          backgroundColor: Colors.grey,
          bufferedColor: Colors.grey,
        ),
        errorBuilder: (context, errorMessage) {
          return _buildErrorWidget(errorMessage);
        },
        // Reduce memory usage in Chewie
        placeholder: Container(
          color: Colors.black,
        ),
        autoInitialize: true,
        showOptions: false, // Reduce UI complexity
      );

      if (mounted) {
        setState(() {
          _isInitializing = false;
          _hasError = false;
        });
      }
    } on VideoException catch (e) {
      print('❌ Video error: ${e.message} (${e.statusCode})');
      _handleError(e.message, e.statusCode);
    } catch (e) {
      print('❌ Video initialization error: $e');
      _handleError(_parseErrorMessage(e.toString()), _determineErrorCode(e.toString()));
    }
  }

  Future<void> _initializeWithCache() async {
    try {
      print('🔄 Trying cached video approach...');
      
      // Download video first, then play from file
      final response = await http.get(Uri.parse(widget.videoUrl));
      if (response.statusCode == 200) {
        final tempDir = Directory.systemTemp;
        final tempFile = File('${tempDir.path}/video_${DateTime.now().millisecondsSinceEpoch}.mp4');
        await tempFile.writeAsBytes(response.bodyBytes);
        
        _videoController = VideoPlayerController.file(
          tempFile,
          videoPlayerOptions: VideoPlayerOptions(
            mixWithOthers: false,
          ),
        );
        
        _videoController.addListener(_videoControllerListener);
        await _videoController.initialize();
        
        _aspectRatio = _validateAspectRatio(_videoController.value.aspectRatio);
        
        // Create Chewie controller with autoplay
_chewieController = ChewieController(
  videoPlayerController: _videoController,
  autoPlay: widget.autoPlay, // Use the parameter
  looping: false,
  allowFullScreen: true,
  allowMuting: true,
  showControls: true,
  aspectRatio: _aspectRatio,
  materialProgressColors: ChewieProgressColors(
    playedColor: Colors.red,
    handleColor: Colors.red,
    backgroundColor: Colors.grey,
    bufferedColor: Colors.grey,
  ),
  errorBuilder: (context, errorMessage) {
    return _buildErrorWidget(errorMessage);
  },
  placeholder: Container(
    color: Colors.black,
  ),
  autoInitialize: true,
);

        if (mounted) {
          setState(() {
            _isInitializing = false;
            _hasError = false;
          });
        }
      } else {
        throw VideoException('Failed to download video', response.statusCode);
      }
    } catch (e) {
      _handleError('Failed to load video: ${e.toString()}', 500);
    }
  }

  double _validateAspectRatio(double ratio) {
    if (ratio <= 0 || ratio.isNaN || ratio.isInfinite) {
      return 16 / 9; // Default aspect ratio
    }
    
    // Limit extreme aspect ratios
    if (ratio < 0.5) return 0.5;
    if (ratio > 3.0) return 3.0;
    
    return ratio;
  }

  void _videoControllerListener() {
    if (_videoController.value.hasError && mounted) {
      final error = _videoController.value.errorDescription ?? 'Unknown error';
      print('❌ Video controller error: $error');
      
      _handleError(_parseErrorMessage(error), _determineErrorCode(error));
    }
  }

  void _handleError(String message, int statusCode) {
    if (mounted) {
      setState(() {
        _hasError = true;
        _errorMessage = message;
        _errorStatusCode = statusCode;
        _isInitializing = false;
      });
    }
  }

  int _determineErrorCode(String error) {
    final errorLower = error.toLowerCase();
    
    if (errorLower.contains('nomemory') || 
        errorLower.contains('memory') ||
        errorLower.contains('resource') ||
        errorLower.contains('omx.qcom')) {
      return 509; // Bandwidth Limit Exceeded (repurposed for memory)
    } else if (errorLower.contains('mediacodec') || 
        errorLower.contains('decoder') ||
        errorLower.contains('codec')) {
      return 415; // Unsupported Media Type
    } else if (errorLower.contains('404') || errorLower.contains('not found')) {
      return 404;
    } else if (errorLower.contains('network') || errorLower.contains('connection')) {
      return 503;
    } else if (errorLower.contains('timeout')) {
      return 408;
    }
    return 500;
  }

  String _parseErrorMessage(String error) {
    final errorLower = error.toLowerCase();
    
    if (errorLower.contains('nomemory') || errorLower.contains('memory')) {
      return 'Device memory error - try closing other apps';
    } else if (errorLower.contains('omx.qcom') || errorLower.contains('qualcomm')) {
      return 'Hardware decoder issue - trying alternative method';
    } else if (errorLower.contains('mediacodec') || errorLower.contains('decoder')) {
      return 'Video decoder error';
    } else if (errorLower.contains('404') || errorLower.contains('not found')) {
      return 'Video not found';
    } else if (errorLower.contains('network') || errorLower.contains('connection')) {
      return 'Network connection error';
    } else if (errorLower.contains('timeout')) {
      return 'Video loading timed out';
    }
    return 'Cannot play this video';
  }

  Widget _buildErrorWidget(String errorMessage) {
    final canRetry = _retryCount < _maxRetries;
    final isMemoryError = _errorStatusCode == 509;
    
    return Container(
      height: widget.height ?? 300,
      color: Colors.black,
      child: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isMemoryError ? Icons.memory : Icons.error_outline,
                  color: Colors.white,
                  size: 40,
                ),
                const SizedBox(height: 12),
                Text(
                  isMemoryError ? 'Memory Error' : 'Playback Error',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  _errorMessage.isNotEmpty ? _errorMessage : errorMessage,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                if (isMemoryError) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.withOpacity(0.5)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.memory, color: Colors.orange, size: 16),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Try closing other apps and retry',
                            style: TextStyle(color: Colors.orange, fontSize: 11),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                if (canRetry)
                  SizedBox(
                    height: 36,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        _retryCount++;
                        _disposeControllers();
                        _initializeVideoPlayer();
                      },
                      icon: const Icon(Icons.refresh, size: 18),
                      label: Text(
                        'Retry${_retryCount > 0 ? " ($_retryCount)" : ""}',
                        style: const TextStyle(fontSize: 13),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      ),
                    ),
                  )
                else if (isMemoryError)
                  Text(
                    'Please close other apps and restart',
                    style: TextStyle(color: Colors.white60, fontSize: 11),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _disposeControllers() {
    _videoController.removeListener(_videoControllerListener);
    _videoController.dispose();
    _chewieController?.dispose();
    _chewieController = null;
  }

  @override
  void dispose() {
    _disposeControllers();
    super.dispose();
  }

  @override
void didUpdateWidget(ChewieVideoPlayer oldWidget) {
  super.didUpdateWidget(oldWidget);
  
  // If autoPlay state changed, play/pause accordingly
  if (widget.autoPlay != oldWidget.autoPlay && _chewieController != null) {
    if (_videoController.value.isInitialized) {
      if (widget.autoPlay) {
        _videoController.play();
        print('▶️ Video playing: ${widget.videoUrl.substring(0, 50)}...');
      } else {
        _videoController.pause();
        print('⏸️ Video paused: ${widget.videoUrl.substring(0, 50)}...');
      }
    }
  }
}

  @override
  Widget build(BuildContext context) {
    super.build(context);
    
    if (_hasError) {
      return _buildErrorWidget(_errorMessage);
    }

    if (_isInitializing) {
      return Container(
        height: widget.height ?? 300,
        color: Colors.black,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              const SizedBox(height: 12),
              Text(
                _useLowMemoryMode ? 'Loading (low memory)...' : 'Loading video...',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    if (_chewieController != null && _aspectRatio != null) {
      if (widget.height != null) {
        return SizedBox(
          height: widget.height,
          child: Chewie(controller: _chewieController!),
        );
      }
      
      return AspectRatio(
        aspectRatio: _aspectRatio!,
        child: Chewie(controller: _chewieController!),
      );
    }

    return Container(
      height: widget.height ?? 300,
      color: Colors.black,
      child: const Center(
        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
      ),
    );
  }
}

class VideoException implements Exception {
  final String message;
  final int statusCode;

  VideoException(this.message, this.statusCode);

  @override
  String toString() => message;
}

