// widgets/multi_media_display.dart
import 'package:flutter/material.dart';
import 'chewie_video_player.dart';

class MultiMediaDisplay extends StatelessWidget {
  final List<String> mediaUrls;
  final List<String> mediaTypes;
  final String postId;

  const MultiMediaDisplay({
    Key? key,
    required this.mediaUrls,
    required this.mediaTypes,
    required this.postId,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    // ✅ VALIDATION
    if (mediaUrls.isEmpty) {
      print('⚠️ MultiMediaDisplay: Empty mediaUrls array');
      return const SizedBox.shrink();
    }

    if (mediaTypes.length != mediaUrls.length) {
      print('⚠️ MultiMediaDisplay: Length mismatch');
      print('   mediaUrls: ${mediaUrls.length}, mediaTypes: ${mediaTypes.length}');
      // Use default type 'image' for missing types
      while (mediaTypes.length < mediaUrls.length) {
        mediaTypes.add('image');
      }
    }

    // ✅ LOG what we're rendering
    print('📷 Rendering ${mediaUrls.length} media items for post $postId');
    for (int i = 0; i < mediaUrls.length; i++) {
      print('   [$i] ${mediaTypes[i]}: ${mediaUrls[i]}');
    }

    final count = mediaUrls.length;

    if (count == 1) {
      return _buildSingleMedia(mediaUrls[0], mediaTypes[0], 0);
    } else if (count == 2) {
      return _buildTwoMediaGrid();
    } else if (count == 3) {
      return _buildThreeMediaGrid();
    } else {
      return _buildFourMediaGrid();
    }
  }

  Widget _buildSingleMedia(String url, String type, int index) {
    return GestureDetector(
      onTap: () => _showFullScreen(index),
      child: SizedBox(
        height: 400,
        width: double.infinity,
        child: _buildMediaWidget(url, type, fullSize: true),
      ),
    );
  }

  Widget _buildTwoMediaGrid() {
    return SizedBox(
      height: 300,
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => _showFullScreen(0),
              child: _buildMediaWidget(
                mediaUrls[0],
                mediaTypes[0],
                margin: const EdgeInsets.only(right: 1),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => _showFullScreen(1),
              child: _buildMediaWidget(
                mediaUrls[1],
                mediaTypes[1],
                margin: const EdgeInsets.only(left: 1),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThreeMediaGrid() {
    return Column(
      children: [
        GestureDetector(
          onTap: () => _showFullScreen(0),
          child: SizedBox(
            height: 250,
            child: _buildMediaWidget(
              mediaUrls[0],
              mediaTypes[0],
              margin: const EdgeInsets.only(bottom: 2),
            ),
          ),
        ),
        SizedBox(
          height: 150,
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => _showFullScreen(1),
                  child: _buildMediaWidget(
                    mediaUrls[1],
                    mediaTypes[1],
                    margin: const EdgeInsets.only(right: 1),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => _showFullScreen(2),
                  child: _buildMediaWidget(
                    mediaUrls[2],
                    mediaTypes[2],
                    margin: const EdgeInsets.only(left: 1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFourMediaGrid() {
    return Column(
      children: [
        SizedBox(
          height: 200,
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => _showFullScreen(0),
                  child: _buildMediaWidget(
                    mediaUrls[0],
                    mediaTypes[0],
                    margin: const EdgeInsets.only(right: 1, bottom: 1),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => _showFullScreen(1),
                  child: _buildMediaWidget(
                    mediaUrls[1],
                    mediaTypes[1],
                    margin: const EdgeInsets.only(left: 1, bottom: 1),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 200,
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => _showFullScreen(2),
                  child: _buildMediaWidget(
                    mediaUrls[2],
                    mediaTypes[2],
                    margin: const EdgeInsets.only(right: 1, top: 1),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => _showFullScreen(3),
                  child: _buildMediaWidget(
                    mediaUrls[3],
                    mediaTypes[3],
                    margin: const EdgeInsets.only(left: 1, top: 1),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMediaWidget(
    String url,
    String type, {
    EdgeInsets? margin,
    bool fullSize = false,
  }) {
    Widget content;

    if (type == 'video') {
      content = Stack(
        fit: StackFit.expand,
        children: [
          ChewieVideoPlayer(
            videoUrl: url,
            autoPlay: false,
            key: ValueKey('video_${url}_$postId'),
          ),
          Center(
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 36,
              ),
            ),
          ),
        ],
      );
    } else {
      // ✅ ENHANCED: Better error handling for images
      content = Image.network(
        url,
        fit: fullSize ? BoxFit.contain : BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) {
            print('✅ Image loaded: $url');
            return child;
          }
          final progress = loadingProgress.expectedTotalBytes != null
              ? loadingProgress.cumulativeBytesLoaded /
                  loadingProgress.expectedTotalBytes!
              : null;
          
          print('⏳ Loading image: ${(progress ?? 0) * 100}% - $url');
          
          return Container(
            color: Colors.grey.shade100,
            child: Center(
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 2,
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          print('❌ Image load error: $url');
          print('   Error: $error');
          
          return Container(
            color: Colors.grey.shade100,
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.broken_image, size: 40, color: Colors.grey),
                  const SizedBox(height: 8),
                  Text(
                    'Failed to load',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'URL: ${url.substring(0, url.length > 30 ? 30 : url.length)}...',
                    style: TextStyle(color: Colors.grey, fontSize: 10),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return Container(
      margin: margin,
      child: content,
    );
  }

  void _showFullScreen(int initialIndex) {
    // This will open a fullscreen media viewer
    // You can implement a PageView to swipe between media
    print('Show fullscreen for media at index: $initialIndex');
  }
}