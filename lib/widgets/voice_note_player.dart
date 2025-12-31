// widgets/voice_note_player.dart
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:provider/provider.dart';
import '../services/voice_recording_service.dart';

class VoiceNotePlayer extends StatefulWidget {
  final String voiceNoteUrl;
  final int duration;
  final Color? color;
  final bool showDuration;

  const VoiceNotePlayer({
    Key? key,
    required this.voiceNoteUrl,
    required this.duration,
    this.color,
    this.showDuration = true,
  }) : super(key: key);

  @override
  _VoiceNotePlayerState createState() => _VoiceNotePlayerState();
}

class _VoiceNotePlayerState extends State<VoiceNotePlayer> with SingleTickerProviderStateMixin {
  final AudioPlayer _audioPlayer = AudioPlayer();
  late AnimationController _animationController;
  bool _isPlaying = false;
  bool _isLoading = false;
  bool _hasError = false;
  Duration _position = Duration.zero;
  Duration _totalDuration = Duration.zero;
  late String _correctedUrl;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _totalDuration = Duration(seconds: widget.duration);
    _correctedUrl = _getCorrectedUrl(widget.voiceNoteUrl);
    print('🎵 Initialized player with corrected URL: $_correctedUrl');
    _setupAudioPlayer();
  }

  // FIXED: Correct the URL to use proper base URL
  String _getCorrectedUrl(String url) {
    const correctBaseUrl = 'https://mash.lethuhambo.co.za';
    const wrongBaseUrls = [
      'https://mash-chat.lavalite.co.za',
      'http://mash-chat.lavalite.co.za',
    ];

    // If URL already has correct base, return as is
    if (url.startsWith(correctBaseUrl)) {
      return url;
    }

    // Replace wrong base URLs with correct one
    for (var wrongBase in wrongBaseUrls) {
      if (url.startsWith(wrongBase)) {
        final corrected = url.replaceFirst(wrongBase, correctBaseUrl);
        print('🔧 URL corrected:');
        print('   From: $url');
        print('   To: $corrected');
        return corrected;
      }
    }

    // If it's a relative path, prepend correct base
    if (url.startsWith('/storage/') || url.startsWith('storage/')) {
      final path = url.startsWith('/') ? url : '/$url';
      final corrected = '$correctBaseUrl$path';
      print('🔧 Relative URL converted:');
      print('   From: $url');
      print('   To: $corrected');
      return corrected;
    }

    // Return as is if no correction needed
    return url;
  }

  void _setupAudioPlayer() {
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
          _isLoading = false;
          _hasError = false;
        });
        
        try {
          final voiceService = Provider.of<VoiceRecordingService>(
            context, 
            listen: false,
          );
          voiceService.setPlayingState(_isPlaying, url: _correctedUrl);
        } catch (e) {
          debugPrint('VoiceRecordingService not available: $e');
        }
        
        if (_isPlaying) {
          _animationController.repeat(reverse: true);
        } else {
          _animationController.stop();
          _animationController.value = 0;
        }
      }
    });

    _audioPlayer.onDurationChanged.listen((duration) {
      if (mounted) {
        setState(() {
          _totalDuration = duration;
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

    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _position = Duration.zero;
        });
        _animationController.stop();
        _animationController.value = 0;
      }
    });
  }

  Future<void> _togglePlayPause() async {
    if (_hasError) {
      setState(() {
        _hasError = false;
      });
    }

    try {
      if (_isPlaying) {
        await _audioPlayer.pause();
      } else {
        setState(() {
          _isLoading = true;
        });

        // If we're at the end, restart
        if (_position >= _totalDuration) {
          await _audioPlayer.seek(Duration.zero);
        }
        
        print('🎵 Playing voice note: $_correctedUrl');
        await _audioPlayer.play(UrlSource(_correctedUrl));
      }
    } catch (e) {
      print('❌ Error playing voice note: $e');
      print('❌ Attempted URL: $_correctedUrl');
      
      setState(() {
        _hasError = true;
        _isLoading = false;
        _isPlaying = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error playing voice note. Please check your connection.'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
            action: SnackBarAction(
              label: 'Retry',
              textColor: Colors.white,
              onPressed: _togglePlayPause,
            ),
          ),
        );
      }
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(duration.inMinutes);
    final seconds = twoDigits(duration.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryColor = widget.color ?? theme.colorScheme.primary;
    
    return Container(
      decoration: BoxDecoration(
        color: primaryColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: primaryColor.withOpacity(0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Play/Pause Button
            GestureDetector(
              onTap: _hasError || _isLoading ? null : _togglePlayPause,
              child: AnimatedBuilder(
                animation: _animationController,
                builder: (context, child) {
                  return Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _hasError 
                          ? Colors.red.shade400 
                          : primaryColor,
                      shape: BoxShape.circle,
                      boxShadow: _isPlaying
                          ? [
                              BoxShadow(
                                color: primaryColor.withOpacity(0.5),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                    child: _isLoading
                        ? Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Icon(
                            _hasError
                                ? Icons.refresh
                                : (_isPlaying ? Icons.pause : Icons.play_arrow),
                            color: Colors.white,
                            size: 18,
                          ),
                  );
                },
              ),
            ),
            const SizedBox(width: 12),
            
            // Progress Bar
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Waveform visualization (simplified)
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Stack(
                      children: [
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final progress = _totalDuration.inMilliseconds > 0
                                ? _position.inMilliseconds / _totalDuration.inMilliseconds
                                : 0.0;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 100),
                              width: constraints.maxWidth * progress.clamp(0.0, 1.0),
                              decoration: BoxDecoration(
                                color: primaryColor,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  if (widget.showDuration) ...[
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _hasError ? 'Tap to retry' : _formatDuration(_position),
                          style: TextStyle(
                            fontSize: 12,
                            color: _hasError 
                                ? Colors.red.shade400
                                : (isDark ? Colors.white70 : Colors.black54),
                          ),
                        ),
                        if (!_hasError)
                          Text(
                            _formatDuration(_totalDuration),
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.white70 : Colors.black54,
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}