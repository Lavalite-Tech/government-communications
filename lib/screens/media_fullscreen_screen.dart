import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:video_player/video_player.dart';
import '../models/message_model.dart';

class MediaFullscreenScreen extends StatefulWidget {
  final String mediaUrl;
  final MediaType mediaType;
  final String heroTag;

  const MediaFullscreenScreen({
    Key? key,
    required this.mediaUrl,
    required this.mediaType,
    required this.heroTag,
  }) : super(key: key);

  @override
  State<MediaFullscreenScreen> createState() => _MediaFullscreenScreenState();
}

class _MediaFullscreenScreenState extends State<MediaFullscreenScreen> {
  VideoPlayerController? _videoController;
  bool _isVideoControlsVisible = true;
  bool _isVideoInitialized = false;

  @override
  void initState() {
    super.initState();
    
    // Hide status bar for fullscreen experience
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
    
    if (widget.mediaType == MediaType.video) {
      _initializeVideo();
    }
  }

  @override
  void dispose() {
    // Restore status bar
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _initializeVideo() async {
    _videoController = VideoPlayerController.networkUrl(Uri.parse(widget.mediaUrl));
    
    try {
      await _videoController!.initialize();
      setState(() {
        _isVideoInitialized = true;
      });
      
      // Auto-hide controls after 3 seconds
      _autoHideControls();
      
      _videoController!.addListener(() {
        if (!_videoController!.value.isPlaying && _videoController!.value.isCompleted) {
          setState(() {
            _isVideoControlsVisible = true;
          });
        }
      });
    } catch (e) {
      print('Error initializing video: $e');
    }
  }

  void _autoHideControls() {
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _videoController?.value.isPlaying == true) {
        setState(() {
          _isVideoControlsVisible = false;
        });
      }
    });
  }

  void _toggleVideoControls() {
    setState(() {
      _isVideoControlsVisible = !_isVideoControlsVisible;
    });
    
    if (_isVideoControlsVisible) {
      _autoHideControls();
    }
  }

  void _togglePlayPause() {
    if (_videoController?.value.isPlaying == true) {
      _videoController!.pause();
    } else {
      _videoController!.play();
      _autoHideControls();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(
            child: widget.mediaType == MediaType.image 
                ? _buildImageViewer() 
                : _buildVideoViewer(),
          ),
          _buildAppBar(),
        ],
      ),
    );
  }

  Widget _buildImageViewer() {
    return Hero(
      tag: widget.heroTag,
      child: InteractiveViewer(
        minScale: 0.8,
        maxScale: 4.0,
        child: CachedNetworkImage(
          imageUrl: widget.mediaUrl,
          fit: BoxFit.contain,
          width: double.infinity,
          height: double.infinity,
          placeholder: (context, url) => const Center(
            child: CircularProgressIndicator(
              color: Colors.white,
            ),
          ),
          errorWidget: (context, url, error) => const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  color: Colors.white,
                  size: 48,
                ),
                SizedBox(height: 16),
                Text(
                  'Failed to load image',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVideoViewer() {
    if (!_isVideoInitialized || _videoController == null) {
      return const Center(
        child: CircularProgressIndicator(
          color: Colors.white,
        ),
      );
    }

    return GestureDetector(
      onTap: _toggleVideoControls,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AspectRatio(
            aspectRatio: _videoController!.value.aspectRatio,
            child: VideoPlayer(_videoController!),
          ),
          if (_isVideoControlsVisible) _buildVideoControls(),
        ],
      ),
    );
  }

  Widget _buildVideoControls() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withOpacity(0.7),
            Colors.transparent,
            Colors.transparent,
            Colors.black.withOpacity(0.7),
          ],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const SizedBox(height: 80), // Space for app bar
          Center(
            child: GestureDetector(
              onTap: _togglePlayPause,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.5),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _videoController!.value.isPlaying 
                      ? Icons.pause 
                      : Icons.play_arrow,
                  color: Colors.white,
                  size: 40,
                ),
              ),
            ),
          ),
          _buildVideoProgressBar(),
        ],
      ),
    );
  }

  Widget _buildVideoProgressBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          ValueListenableBuilder(
            valueListenable: _videoController!,
            builder: (context, VideoPlayerValue value, child) {
              return Row(
                children: [
                  Text(
                    _formatDuration(value.position),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                  ),
                  Expanded(
                    child: Slider(
                      value: value.position.inSeconds.toDouble(),
                      max: value.duration.inSeconds.toDouble(),
                      onChanged: (newValue) {
                        _videoController!.seekTo(
                          Duration(seconds: newValue.toInt()),
                        );
                      },
                      activeColor: Colors.white,
                      inactiveColor: Colors.white.withOpacity(0.3),
                    ),
                  ),
                  Text(
                    _formatDuration(value.duration),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildAppBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withOpacity(0.8),
              Colors.transparent,
            ],
          ),
        ),
        child: SafeArea(
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(
                  Icons.arrow_back,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () {
                  // Add download functionality here
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Download feature coming soon'),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.download,
                  color: Colors.white,
                ),
              ),
              IconButton(
                onPressed: () {
                  // Add share functionality here
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Share feature coming soon'),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.share,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}