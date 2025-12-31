// widgets/edit_post_dialog.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/post_model.dart';
import '../services/multi_media_service.dart';
import 'multi_media_selector.dart';

class EditPostDialog extends StatefulWidget {
  final PostModel post;
  final Function(PostModel) onPostUpdated;

  const EditPostDialog({
    Key? key,
    required this.post,
    required this.onPostUpdated,
  }) : super(key: key);

  @override
  State<EditPostDialog> createState() => _EditPostDialogState();
}

class _EditPostDialogState extends State<EditPostDialog> {
  late TextEditingController _contentController;
  final MultiMediaService _mediaService = MultiMediaService();
  
  List<String> _existingMediaUrls = [];
  List<String> _existingMediaTypes = [];
  List<MediaItem> _newMedia = [];
  bool _isUpdating = false;
  int _characterCount = 0;
  static const int _maxCharacters = 500;

  @override
  void initState() {
    super.initState();
    _contentController = TextEditingController(text: widget.post.content);
    _characterCount = widget.post.content.length;
    
    _contentController.addListener(() {
      setState(() {
        _characterCount = _contentController.text.length;
      });
    });

    // Parse existing media
    if (widget.post.hasMedia && widget.post.mediaUrl != null) {
      // Check if it's multiple media (JSON array) or single media
      try {
        // For now, treat as single media
        _existingMediaUrls = [widget.post.mediaUrl!];
        _existingMediaTypes = [widget.post.mediaType ?? 'image'];
      } catch (e) {
        print('Error parsing existing media: $e');
      }
    }
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  void _removeExistingMedia(int index) {
    setState(() {
      _existingMediaUrls.removeAt(index);
      _existingMediaTypes.removeAt(index);
    });
  }

  Future<void> _updatePost() async {
    if (_characterCount > _maxCharacters) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Content exceeds $_maxCharacters character limit'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_contentController.text.trim().isEmpty &&
        _existingMediaUrls.isEmpty &&
        _newMedia.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Post cannot be empty'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isUpdating = true;
    });

    try {
      final result = await _mediaService.updatePost(
        postId: widget.post.id,
        content: _contentController.text.trim(),
        keepExistingMediaUrls: _existingMediaUrls,
        newMediaFiles: _newMedia.map((m) => m.file).toList(),
        newMediaTypes: _newMedia.map((m) => m.type).toList(),
      );

      if (result['success']) {
        if (mounted) {
          Navigator.of(context).pop();
          widget.onPostUpdated(PostModel.fromJson(result['data']));
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(result['message'] ?? 'Post updated successfully'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUpdating = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final totalMedia = _existingMediaUrls.length + _newMedia.length;
    final canAddMore = totalMedia < 4;

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.edit, color: Colors.blue.shade600),
                  const SizedBox(width: 12),
                  const Text(
                    'Edit Post',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Content
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Text input
                    TextField(
                      controller: _contentController,
                      maxLines: 5,
                      maxLength: _maxCharacters,
                      inputFormatters: [
                        LengthLimitingTextInputFormatter(_maxCharacters),
                      ],
                      decoration: InputDecoration(
                        hintText: "What's on your mind?",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        counterText: '$_characterCount/$_maxCharacters',
                        counterStyle: TextStyle(
                          color: _characterCount > _maxCharacters * 0.9
                              ? Colors.red
                              : Colors.grey,
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Existing media
                    if (_existingMediaUrls.isNotEmpty) ...[
                      Text(
                        'Current Media',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildExistingMediaGrid(),
                      const SizedBox(height: 16),
                    ],

                    // New media selector
                    if (canAddMore) ...[
                      Text(
                        _newMedia.isEmpty ? 'Add Media' : 'New Media',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      MultiMediaSelector(
                        onMediaSelected: (media) {
                          setState(() {
                            _newMedia = media;
                          });
                        },
                        initialMedia: _newMedia,
                        maxItems: 4 - _existingMediaUrls.length,
                      ),
                    ],

                    if (totalMedia >= 4)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.orange.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, 
                                color: Colors.orange.shade700, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Maximum 4 media items reached',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.orange.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Actions
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(20),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isUpdating
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isUpdating ? null : _updatePost,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue.shade600,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isUpdating
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Update',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExistingMediaGrid() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: List.generate(_existingMediaUrls.length, (index) {
        return _buildExistingMediaItem(index);
      }),
    );
  }

  Widget _buildExistingMediaItem(int index) {
    final url = _existingMediaUrls[index];
    final type = _existingMediaTypes[index];

    return Container(
      width: 100,
      height: 100,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: type == 'video'
                ? Container(
                    color: Colors.grey.shade200,
                    child: const Center(
                      child: Icon(Icons.videocam, size: 32, color: Colors.grey),
                    ),
                  )
                : Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        color: Colors.grey.shade200,
                        child: const Center(
                          child: Icon(Icons.broken_image, color: Colors.grey),
                        ),
                      );
                    },
                  ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: () => _removeExistingMedia(index),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.close,
                  color: Colors.white,
                  size: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}