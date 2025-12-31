import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:audioplayers/audioplayers.dart';
import '../models/message_model.dart';

class MediaMessageWidget extends StatelessWidget {
  final Message message;
  final bool isMe;

  const MediaMessageWidget({
    Key? key,
    required this.message,
    required this.isMe,
  }) : super(key: key);

  // Add this method to construct the full URL
  String _getFullMediaUrl() {
    if (message.mediaUrl == null || message.mediaUrl!.isEmpty) {
      return '';
    }
    
    // If it's already a full URL, return as is
    if (message.mediaUrl!.startsWith('http')) {
      return message.mediaUrl!;
    }
    
    // Use your actual server URL with the media serving script
    const String baseUrl = 'https://mash.lethuhambo.co.za';
    
    // Handle the storage path correctly
    String mediaPath = message.mediaUrl!;
    
    // Remove leading slash if present
    if (mediaPath.startsWith('/')) {
      mediaPath = mediaPath.substring(1);
    }
    
    // Use the serve-media.php script to serve files
    return '$baseUrl/serve-media.php?file=$mediaPath';
  }

  @override
  Widget build(BuildContext context) {
    print('Building MediaMessageWidget for message ${message.id}');
    print('Has media: ${message.hasMedia}');
    print('Media type: ${message.mediaType}');
    print('Raw media URL: ${message.mediaUrl}');
    print('Full media URL: ${_getFullMediaUrl()}');
    
    if (!message.hasMedia) {
      return const SizedBox.shrink();
    }

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.8,
        ),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            _buildMediaContent(context),
            if (message.message?.isNotEmpty ?? false)
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: isMe 
                      ? Theme.of(context).primaryColor 
                      : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  message.message!,
                  style: TextStyle(
                    color: isMe ? Colors.white : Colors.black87,
                  ),
                ),
              ),
            // Add timestamp
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                _formatTime(message.createdAt),
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaContent(BuildContext context) {
    switch (message.mediaType) {
      case MediaType.image:
        return _buildImageMessage(context);
      case MediaType.video:
        return _buildVideoMessage(context);
      case MediaType.voiceNote:
        return _buildVoiceNoteMessage(context);
      case MediaType.audio:
        return _buildAudioMessage(context);
      case MediaType.document:
        return _buildDocumentMessage(context);
      default:
        return _buildFallbackMessage(context);
    }
  }

  Widget _buildFallbackMessage(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.attachment, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message.mediaName ?? 'Unknown Media',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageMessage(BuildContext context) {
    final String imageUrl = _getFullMediaUrl();
    print('Building image message with URL: $imageUrl');
    
    if (imageUrl.isEmpty) {
      return Container(
        height: 200,
        padding: const EdgeInsets.all(16),
        color: Colors.grey.shade300,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.broken_image, color: Colors.red, size: 48),
              const SizedBox(height: 8),
              Text(
                'No image URL available',
                style: TextStyle(color: Colors.grey.shade600),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
    
    return GestureDetector(
      onTap: () {
        print('Navigate to fullscreen image: $imageUrl');
        _showFullScreenImage(context, imageUrl);
      },
      child: Container(
        constraints: const BoxConstraints(
          maxWidth: double.infinity,
          maxHeight: 300,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: CachedNetworkImage(
            imageUrl: imageUrl,
            fit: BoxFit.cover,
            placeholder: (context, url) {
              return Container(
                height: 200,
                color: Colors.grey.shade300,
                child: const Center(
                  child: CircularProgressIndicator(),
                ),
              );
            },
            errorWidget: (context, url, error) {
              print('Error loading image: $error');
              return Container(
                height: 200,
                padding: const EdgeInsets.all(16),
                color: Colors.grey.shade300,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.broken_image, 
                             color: Colors.red, size: 48),
                    const SizedBox(height: 8),
                    Text(
                      'Failed to load image',
                      style: TextStyle(color: Colors.grey.shade600),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'URL: $imageUrl',
                      style: TextStyle(
                        fontSize: 10, 
                        color: Colors.grey.shade500
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Error: $error',
                      style: TextStyle(
                        fontSize: 8, 
                        color: Colors.red.shade400
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildVideoMessage(BuildContext context) {
    final String videoUrl = _getFullMediaUrl();
    
    return GestureDetector(
      onTap: () {
        if (videoUrl.isNotEmpty) {
          print('Navigate to video player: $videoUrl');
        }
      },
      child: Container(
        constraints: const BoxConstraints(
          maxWidth: double.infinity,
          maxHeight: 300,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: Colors.black,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: message.fullThumbnailUrl != null
                  ? CachedNetworkImage(
                      imageUrl: message.fullThumbnailUrl!,
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      errorWidget: (context, url, error) => Container(
                        height: 200,
                        color: Colors.grey.shade800,
                        child: const Icon(
                          Icons.videocam,
                          color: Colors.white,
                          size: 48,
                        ),
                      ),
                    )
                  : Container(
                      height: 200,
                      color: Colors.grey.shade800,
                      child: const Icon(
                        Icons.videocam,
                        color: Colors.white,
                        size: 48,
                      ),
                    ),
            ),
            Container(
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.5),
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(16),
              child: const Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 32,
              ),
            ),
            if (message.formattedDuration != null)
              Positioned(
                bottom: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    message.formattedDuration!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildVoiceNoteMessage(BuildContext context) {
    return VoiceNotePlayer(
      message: message,
      isMe: isMe,
    );
  }

  Widget _buildAudioMessage(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isMe 
            ? Theme.of(context).primaryColor.withOpacity(0.1)
            : Colors.grey.shade200,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isMe 
              ? Theme.of(context).primaryColor
              : Colors.grey.shade400,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.audiotrack,
            color: isMe 
                ? Theme.of(context).primaryColor
                : Colors.grey.shade600,
            size: 32,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message.mediaName ?? 'Audio',
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (message.formattedSize != null || message.formattedDuration != null)
                  Text(
                    [message.formattedSize, message.formattedDuration]
                        .where((s) => s != null)
                        .join(' • '),
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
              ],
            ),
          ),
          Icon(
            Icons.play_arrow,
            color: isMe 
                ? Theme.of(context).primaryColor
                : Colors.grey.shade600,
          ),
        ],
      ),
    );
  }

  Widget _buildDocumentMessage(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isMe 
            ? Theme.of(context).primaryColor.withOpacity(0.1)
            : Colors.grey.shade200,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isMe 
              ? Theme.of(context).primaryColor
              : Colors.grey.shade400,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.description,
            color: isMe 
                ? Theme.of(context).primaryColor
                : Colors.grey.shade600,
            size: 32,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message.mediaName ?? 'Document',
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (message.formattedSize != null)
                  Text(
                    message.formattedSize!,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
              ],
            ),
          ),
          Icon(
            Icons.download,
            color: isMe 
                ? Theme.of(context).primaryColor
                : Colors.grey.shade600,
          ),
        ],
      ),
    );
  }

  void _showFullScreenImage(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          insetPadding: EdgeInsets.zero,
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: InteractiveViewer(
                  panEnabled: true,
                  boundaryMargin: const EdgeInsets.all(100),
                  minScale: 0.5,
                  maxScale: 4,
                  child: Center(
                    child: CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.contain,
                      placeholder: (context, url) => const Center(
                        child: CircularProgressIndicator(color: Colors.white),
                      ),
                      errorWidget: (context, url, error) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.error, color: Colors.white, size: 40),
                              const SizedBox(height: 10),
                              const Text(
                                'Failed to load image',
                                style: TextStyle(color: Colors.white),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                'URL: $imageUrl',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 50,
                right: 20,
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.black54,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 24),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 0) {
      return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
    } else if (difference.inHours > 0) {
      return '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }
}

class VoiceNotePlayer extends StatefulWidget {
  final Message message;
  final bool isMe;

  const VoiceNotePlayer({
    Key? key,
    required this.message,
    required this.isMe,
  }) : super(key: key);

  @override
  State<VoiceNotePlayer> createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends State<VoiceNotePlayer> {
  late AudioPlayer _audioPlayer;
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  // Fixed method to get the full audio URL - matches MediaMessageWidget
  String _getFullAudioUrl() {
    if (widget.message.mediaUrl == null || widget.message.mediaUrl!.isEmpty) {
      return '';
    }
    
    // If it's already a full URL, return as is
    if (widget.message.mediaUrl!.startsWith('http')) {
      return widget.message.mediaUrl!;
    }
    
    // Use your actual server URL with the media serving script (same as MediaMessageWidget)
    const String baseUrl = 'https://mash.lethuhambo.co.za';
    
    // Handle the storage path correctly
    String mediaPath = widget.message.mediaUrl!;
    
    // Remove leading slash if present
    if (mediaPath.startsWith('/')) {
      mediaPath = mediaPath.substring(1);
    }
    
    // Use the serve-media.php script to serve files (consistent with MediaMessageWidget)
    return '$baseUrl/serve-media.php?file=$mediaPath';
  }

  @override
  void initState() {
    super.initState();
    _audioPlayer = AudioPlayer();
    
    _audioPlayer.onDurationChanged.listen((duration) {
      if (mounted) {
        setState(() {
          _duration = duration;
        });
      }
    });

    _audioPlayer.onPositionChanged.listen((position) {
      if (mounted) {
        setState(() {
          _position = position;
        });
      }
    });

    _audioPlayer.onPlayerComplete.listen((event) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _position = Duration.zero;
        });
      }
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _playPause() async {
    try {
      if (_isPlaying) {
        await _audioPlayer.pause();
      } else {
        final audioUrl = _getFullAudioUrl();
        print('Attempting to play audio from: $audioUrl'); // Debug log
        
        if (audioUrl.isNotEmpty) {
          await _audioPlayer.play(UrlSource(audioUrl));
        } else {
          throw Exception('No audio URL available');
        }
      }
      if (mounted) {
        setState(() {
          _isPlaying = !_isPlaying;
        });
      }
    } catch (e) {
      print('Error playing audio: $e');
      if (mounted) {
        setState(() {
          _isPlaying = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to play voice note: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalDuration = widget.message.duration != null 
        ? Duration(seconds: widget.message.duration!) 
        : _duration;

    return Container(
      constraints: const BoxConstraints(
        minWidth: 200,
      ),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: widget.isMe 
            ? Theme.of(context).primaryColor 
            : Colors.grey.shade300,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: _playPause,
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: widget.isMe ? Colors.white : Colors.grey.shade600,
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isPlaying ? Icons.pause : Icons.play_arrow,
                color: widget.isMe 
                    ? Theme.of(context).primaryColor 
                    : Colors.white,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 20,
                  child: Stack(
                    children: [
                      Container(
                        height: 2,
                        margin: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: widget.isMe 
                              ? Colors.white.withOpacity(0.3)
                              : Colors.grey.shade500,
                          borderRadius: BorderRadius.circular(1),
                        ),
                      ),
                      if (totalDuration.inSeconds > 0)
                        Container(
                          height: 2,
                          margin: const EdgeInsets.symmetric(vertical: 9),
                          width: (MediaQuery.of(context).size.width * 0.3) *
                              (_position.inSeconds / totalDuration.inSeconds),
                          decoration: BoxDecoration(
                            color: widget.isMe ? Colors.white : Colors.grey.shade700,
                            borderRadius: BorderRadius.circular(1),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _formatDuration(_position.inSeconds > 0 ? _position : totalDuration),
                  style: TextStyle(
                    color: widget.isMe ? Colors.white : Colors.grey.shade700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}