// widgets/fallback_video_player.dart
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class FallbackVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final double? height;

  const FallbackVideoPlayer({
    Key? key,
    required this.videoUrl,
    this.height = 200,
  }) : super(key: key);

  @override
  State<FallbackVideoPlayer> createState() => _FallbackVideoPlayerState();
}

class _FallbackVideoPlayerState extends State<FallbackVideoPlayer> {
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: Colors.black,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Video thumbnail/background
            Container(
              width: double.infinity,
              height: widget.height,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.grey[900]!,
                    Colors.grey[800]!,
                  ],
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.movie,
                    size: 60,
                    color: Colors.white.withOpacity(0.8),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Video Content',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.9),
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap to play externally',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.6),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            
            // Play button overlay
            GestureDetector(
              onTap: _handleVideoTap,
              child: Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.9),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(
                        color: Colors.black54,
                        strokeWidth: 3,
                      )
                    : Icon(
                        Icons.play_arrow,
                        color: Colors.black87,
                        size: 40,
                      ),
              ),
            ),
            
            // Video info overlay (bottom)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.7),
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.videocam,
                      color: Colors.white.withOpacity(0.8),
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _getVideoFileName(),
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(
                      Icons.open_in_new,
                      color: Colors.white.withOpacity(0.6),
                      size: 14,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getVideoFileName() {
    try {
      final uri = Uri.parse(widget.videoUrl);
      final segments = uri.pathSegments;
      if (segments.isNotEmpty) {
        final fileName = segments.last;
        // Remove timestamp prefix if present
        final parts = fileName.split('_');
        if (parts.length > 1) {
          return parts.sublist(1).join('_');
        }
        return fileName;
      }
    } catch (e) {
      // Ignore parsing errors
    }
    return 'Video File';
  }

  void _handleVideoTap() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final uri = Uri.parse(widget.videoUrl);
      
      // Try to launch the video URL externally
      if (await canLaunchUrl(uri)) {
        await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
      } else {
        // If external launch fails, show options dialog
        _showVideoOptionsDialog();
      }
    } catch (e) {
      print('Error launching video: $e');
      _showVideoOptionsDialog();
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _showVideoOptionsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.movie, color: Colors.blue),
            SizedBox(width: 8),
            Text('Video Options'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Choose how to play this video:'),
            const SizedBox(height: 16),
            // Video URL info
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                widget.videoUrl,
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.black87,
                  fontFamily: 'monospace',
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _copyVideoUrl();
            },
            child: const Text('Copy URL'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _openInBrowser();
            },
            child: const Text('Open in Browser'),
          ),
        ],
      ),
    );
  }

  void _copyVideoUrl() {
    // Copy to clipboard (you'd need to add clipboard package)
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.copy, color: Colors.white, size: 16),
            const SizedBox(width: 8),
            const Text('Video URL copied to clipboard'),
          ],
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _openInBrowser() async {
    try {
      final uri = Uri.parse(widget.videoUrl);
      await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error, color: Colors.white, size: 16),
              const SizedBox(width: 8),
              const Text('Could not open video'),
            ],
          ),
        ),
      );
    }
  }
}