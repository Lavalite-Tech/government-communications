import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:video_thumbnail/video_thumbnail.dart';
import '../models/story_model.dart';
import '../services/story_service.dart';
import '../screens/story_viewer_screen.dart';
import '../screens/create_story_screen.dart';

class StoriesSection extends StatelessWidget {
  final List<UserStories>? userStories;
  final VoidCallback? onStoryCreated;

  const StoriesSection({
    super.key,
    this.userStories,
    this.onStoryCreated,
  });

  /// Build complete image URL
  String _getCompleteImageUrl(String? imagePath) {
    if (imagePath == null || imagePath.isEmpty) {
      return 'https://lavalite.co.za/workspace/index.php/apps/files_sharing/publicpreview/AoHJkoqYrbC4zQX?file=/&fileId=782&x=1440&y=900&a=true&etag=139a02e8121d8a04c128988378a3f91a';
    }

    if (imagePath.startsWith('http://') || imagePath.startsWith('https://')) {
      return imagePath;
    }

    String cleanPath = imagePath;
    if (cleanPath.startsWith('/')) {
      cleanPath = cleanPath.substring(1);
    }

    return 'https://mash.lethuhambo.co.za/$cleanPath';
  }

  void _viewStories(BuildContext context, UserStories userStories, int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => StoryViewerScreen(
          userStories: userStories,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  Future<void> _createStory(BuildContext context) async {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => CreateStoryScreen(
          onStoryCreated: onStoryCreated,
        ),
      ),
    );
  }

  Widget _buildAddStoryItem(BuildContext context) {
    return GestureDetector(
      onTap: () => _createStory(context),
      child: Container(
        margin: const EdgeInsets.only(right: 12),
        child: Column(
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.add, color: Colors.white, size: 30),
            ),
            const SizedBox(height: 6),
            const Text(
              'Your Story',
              style: TextStyle(fontSize: 12),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Future<Uint8List?> _generateVideoThumbnail(String videoUrl) async {
    try {
      return await VideoThumbnail.thumbnailData(
        video: videoUrl,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 128, // Thumbnail width
        quality: 50,
      );
    } catch (e) {
      print('❌ Failed to generate video thumbnail for $videoUrl: $e');
      return null;
    }
  }

  Widget _buildStoryItem(BuildContext context, UserStories userStories, int index) {
    final hasUnviewedStories = !userStories.isViewed;
    final firstStory = userStories.stories.isNotEmpty ? userStories.stories.first : null;

    if (firstStory == null) return const SizedBox();

    return GestureDetector(
      onTap: () => _viewStories(context, userStories, 0),
      child: FutureBuilder<Uint8List?>(
        future: firstStory.isVideo
            ? _generateVideoThumbnail(firstStory.mediaUrl)
            : Future.value(null),
        builder: (context, snapshot) {
          final videoThumbnail = snapshot.data;
          final storyThumbnailUrl = _getCompleteImageUrl(firstStory.mediaUrl);

          return Container(
            margin: const EdgeInsets.only(right: 12),
            child: Column(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    // Border + content
                    Container(
                      width: 70,
                      height: 70,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: hasUnviewedStories
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey.shade400,
                          width: 3,
                        ),
                      ),
                      child: ClipOval(
                        child: firstStory.isVideo
                            ? (videoThumbnail != null
                                ? Image.memory(videoThumbnail, fit: BoxFit.cover)
                                : Container(
                                    color: Colors.grey.shade300,
                                    child: const Icon(Icons.videocam, color: Colors.white70, size: 30),
                                  ))
                            : Image.network(
                                storyThumbnailUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  print('❌ Story thumbnail failed: $storyThumbnailUrl');
                                  return Container(
                                    color: Colors.grey.shade300,
                                    child: Icon(Icons.broken_image, color: Colors.grey.shade600),
                                  );
                                },
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return Container(
                                    color: Colors.grey.shade200,
                                    child: const Center(
                                      child: SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),

                    // Play overlay if video
                    if (firstStory.isVideo)
                      const Icon(Icons.play_circle_fill, color: Colors.white, size: 28),

                    // Small user avatar
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context).scaffoldBackgroundColor,
                            width: 2,
                          ),
                        ),
                        child: ClipOval(
                          child: Image.network(
                            _getCompleteImageUrl(userStories.user.profileImage),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Container(
                                color: Colors.grey.shade400,
                                child: const Icon(Icons.person, size: 12, color: Colors.white),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: 70,
                  child: Text(
                    userStories.user.name,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: hasUnviewedStories ? FontWeight.bold : FontWeight.normal,
                      color: hasUnviewedStories
                          ? Theme.of(context).colorScheme.primary
                          : Colors.grey.shade600,
                    ),
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stories = userStories ?? [];

    return Container(
      height: 100,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: stories.length + 1, // +1 for "Add Story"
        itemBuilder: (context, index) {
          if (index == 0) return _buildAddStoryItem(context);
          final storyIndex = index - 1;
          if (storyIndex < stories.length) {
            return _buildStoryItem(context, stories[storyIndex], storyIndex);
          }
          return const SizedBox();
        },
      ),
    );
  }
}
