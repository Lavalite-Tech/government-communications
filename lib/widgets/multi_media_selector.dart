// widgets/multi_media_selector.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import 'package:path_provider/path_provider.dart';

class MediaItem {
  final File file;
  final String type; // 'image' or 'video'
  File? thumbnail; // For video thumbnails
  
  MediaItem({
    required this.file,
    required this.type,
    this.thumbnail,
  });
}

class MultiMediaSelector extends StatefulWidget {
  final Function(List<MediaItem>) onMediaSelected;
  final List<MediaItem>? initialMedia;
  final int maxItems;
  
  const MultiMediaSelector({
    Key? key,
    required this.onMediaSelected,
    this.initialMedia,
    this.maxItems = 4,
  }) : super(key: key);

  @override
  State<MultiMediaSelector> createState() => _MultiMediaSelectorState();
}

class _MultiMediaSelectorState extends State<MultiMediaSelector> {
  final ImagePicker _picker = ImagePicker();
  List<MediaItem> _selectedMedia = [];
  bool _isGeneratingThumbnails = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialMedia != null) {
      _selectedMedia = List.from(widget.initialMedia!);
    }
  }

  Future<void> _pickMedia() async {
    if (_selectedMedia.length >= widget.maxItems) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Maximum ${widget.maxItems} items allowed'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final List<XFile>? pickedFiles = await _picker.pickMultiImage();
    
    if (pickedFiles != null && pickedFiles.isNotEmpty) {
      final remainingSlots = widget.maxItems - _selectedMedia.length;
      final filesToAdd = pickedFiles.take(remainingSlots).toList();
      
      for (var xFile in filesToAdd) {
        final file = File(xFile.path);
        _selectedMedia.add(MediaItem(
          file: file,
          type: 'image',
        ));
      }
      
      widget.onMediaSelected(_selectedMedia);
      setState(() {});
    }
  }

  Future<void> _pickVideo() async {
    if (_selectedMedia.length >= widget.maxItems) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Maximum ${widget.maxItems} items allowed'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final XFile? pickedFile = await _picker.pickVideo(
      source: ImageSource.gallery,
    );
    
    if (pickedFile != null) {
      setState(() {
        _isGeneratingThumbnails = true;
      });

      final file = File(pickedFile.path);
      
      // Generate thumbnail for video
      final thumbnail = await _generateVideoThumbnail(file.path);
      
      _selectedMedia.add(MediaItem(
        file: file,
        type: 'video',
        thumbnail: thumbnail,
      ));
      
      widget.onMediaSelected(_selectedMedia);
      
      setState(() {
        _isGeneratingThumbnails = false;
      });
    }
  }

  Future<File?> _generateVideoThumbnail(String videoPath) async {
    try {
      final thumbnailPath = await VideoThumbnail.thumbnailFile(
        video: videoPath,
        thumbnailPath: (await getTemporaryDirectory()).path,
        imageFormat: ImageFormat.PNG,
        maxWidth: 200,
        quality: 75,
      );
      
      if (thumbnailPath != null) {
        return File(thumbnailPath);
      }
    } catch (e) {
      print('Error generating thumbnail: $e');
    }
    return null;
  }

  void _removeMedia(int index) {
    setState(() {
      _selectedMedia.removeAt(index);
      widget.onMediaSelected(_selectedMedia);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      children: [
        // Media Grid
        if (_selectedMedia.isNotEmpty)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: _buildMediaGrid(),
            ),
          ),

        // Action Buttons
        if (_selectedMedia.length < widget.maxItems)
          Row(
            children: [
              Expanded(
                child: _buildActionButton(
                  icon: Icons.photo_library,
                  label: 'Add Photos',
                  color: Colors.green,
                  onTap: _pickMedia,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildActionButton(
                  icon: Icons.videocam,
                  label: 'Add Video',
                  color: Colors.purple,
                  onTap: _pickVideo,
                  isLoading: _isGeneratingThumbnails,
                ),
              ),
            ],
          ),

        // Media counter
        if (_selectedMedia.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '${_selectedMedia.length}/${widget.maxItems} items',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMediaGrid() {
    final count = _selectedMedia.length;
    
    if (count == 1) {
      return _buildSingleMedia(_selectedMedia[0], 0);
    } else if (count == 2) {
      return Row(
        children: [
          Expanded(child: _buildMediaItem(_selectedMedia[0], 0)),
          Expanded(child: _buildMediaItem(_selectedMedia[1], 1)),
        ],
      );
    } else if (count == 3) {
      return Column(
        children: [
          _buildMediaItem(_selectedMedia[0], 0, height: 200),
          Row(
            children: [
              Expanded(child: _buildMediaItem(_selectedMedia[1], 1, height: 150)),
              Expanded(child: _buildMediaItem(_selectedMedia[2], 2, height: 150)),
            ],
          ),
        ],
      );
    } else {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: _buildMediaItem(_selectedMedia[0], 0, height: 150)),
              Expanded(child: _buildMediaItem(_selectedMedia[1], 1, height: 150)),
            ],
          ),
          Row(
            children: [
              Expanded(child: _buildMediaItem(_selectedMedia[2], 2, height: 150)),
              Expanded(child: _buildMediaItem(_selectedMedia[3], 3, height: 150)),
            ],
          ),
        ],
      );
    }
  }

  Widget _buildSingleMedia(MediaItem item, int index) {
    return _buildMediaItem(item, index, height: 300);
  }

  Widget _buildMediaItem(MediaItem item, int index, {double? height}) {
    return Container(
      height: height ?? 150,
      margin: const EdgeInsets.all(1),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Media preview
          if (item.type == 'image')
            Image.file(
              item.file,
              fit: BoxFit.cover,
            )
          else if (item.thumbnail != null)
            Image.file(
              item.thumbnail!,
              fit: BoxFit.cover,
            )
          else
            Container(
              color: Colors.grey.shade200,
              child: const Center(
                child: Icon(Icons.videocam, size: 40, color: Colors.grey),
              ),
            ),

          // Video indicator
          if (item.type == 'video')
            Positioned(
              bottom: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.play_arrow, color: Colors.white, size: 16),
                    SizedBox(width: 4),
                    Text(
                      'Video',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Remove button
          Positioned(
            top: 8,
            right: 8,
            child: GestureDetector(
              onTap: () => _removeMedia(index),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
          ),

          // Index indicator
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    bool isLoading = false,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border.all(color: color.withOpacity(0.3)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (isLoading)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: color,
                  ),
                )
              else
                Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}