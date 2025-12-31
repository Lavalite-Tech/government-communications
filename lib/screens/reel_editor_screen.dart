// screens/reel_editor_screen.dart - UPDATED with local FFmpeg processing
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../services/reel_editor_service.dart';
import '../widgets/advanced_audio_trimmer.dart';

class ReelEditorScreen extends StatefulWidget {
  final File videoFile;

  const ReelEditorScreen({Key? key, required this.videoFile}) : super(key: key);

  @override
  State<ReelEditorScreen> createState() => _ReelEditorScreenState();
}

class _ReelEditorScreenState extends State<ReelEditorScreen> with WidgetsBindingObserver {
  VideoPlayerController? _videoController;
  File? _currentVideoFile;
  File? _selectedAudioFile;
  
  // Editor state
  bool _isInitializing = true;
  bool _isProcessing = false;
  bool _isVideoLoading = false;
  double _processingProgress = 0.0;
  String _processingMessage = '';
  bool _isDisposed = false;
  
  // Processing mode toggle
  bool _useLocalProcessing = true;
  
  // Trim controls
  double _trimStart = 0.0;
  double _trimEnd = 0.0;
  double _maxDuration = 60.0;
  
  // Audio controls
  double _audioVolume = 1.0;
  double _videoAudioVolume = 0.3;
  bool _replaceOriginalAudio = false;
  bool _fadeInAudio = false;
  bool _fadeOutAudio = false;
  double _audioStartTime = 0.0;
  double _audioEndTime = 0.0;
  
  // Filter controls
  double _brightness = 0.0;
  double _contrast = 1.0;
  double _saturation = 1.0;
  bool _grayscale = false;
  
  // Speed control
  double _videoSpeed = 1.0;
  
  // Text overlay
  String _overlayText = '';
  Color _textColor = Colors.white;
  double _textSize = 40.0;
  String _textPosition = 'center';
  
  // Rotation control
  int _rotation = 0;
  
  // Effects
  double _blurAmount = 0.0;
  
  // Crop/Aspect Ratio
  String _aspectRatio = '9:16';
  
  // Caption
  final TextEditingController _captionController = TextEditingController();
  
  // Tab control
  int _selectedTab = 0;
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _currentVideoFile = widget.videoFile;
    // Initialize video after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_isDisposed) {
        _initializeVideo();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Handle app lifecycle changes
    if (!mounted || _isDisposed) return;
    
    if (state == AppLifecycleState.paused) {
      // App went to background - pause video
      _videoController?.pause();
    } else if (state == AppLifecycleState.resumed) {
      // App came to foreground - resume if initialized
      if (_videoController != null && 
          _videoController!.value.isInitialized && 
          !_isProcessing) {
        _videoController?.play();
      }
    }
  }


  @override
  void dispose() {
    print('🗑️ Disposing ReelEditorScreen');
    _isDisposed = true; // Mark as disposed FIRST
    
    WidgetsBinding.instance.removeObserver(this);
    
    // Clean up video controller
    _cleanupVideoController();
    
    // Dispose other controllers
    _captionController.dispose();
    
    super.dispose();
  }

  void _cleanupVideoController() {
    if (_videoController != null) {
      try {
        // Remove listener first
        _videoController!.removeListener(_videoErrorListener);
        
        // Pause if playing
        if (_videoController!.value.isPlaying) {
          _videoController!.pause();
        }
        
        // Dispose
        _videoController!.dispose();
      } catch (e) {
        print('⚠️ Error during video controller cleanup: $e');
      }
      _videoController = null;
    }
  }

  void _videoErrorListener() {
    if (_isDisposed || !mounted) return;
    
    if (_videoController != null && _videoController!.value.hasError) {
      print('❌ Video error: ${_videoController!.value.errorDescription}');
      
      // Schedule error handling after current frame
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_isDisposed) {
          _handleVideoError();
        }
      });
    }
  }

  void _handleVideoError() {
    if (_isDisposed || !mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Video playback error'),
        backgroundColor: Colors.red,
        action: SnackBarAction(
          label: 'Retry',
          textColor: Colors.white,
          onPressed: () {
            if (mounted && !_isDisposed && _currentVideoFile != null) {
              _isVideoLoading = false;
              _replaceCurrentVideo(_currentVideoFile!);
            }
          },
        ),
      ),
    );
  }

  

  Future<void> _initializeVideo() async {
    if (_isVideoLoading || _isDisposed || !mounted) return;
    
    _isVideoLoading = true;
    
    try {
      if (!mounted || _isDisposed) return;
      
      setState(() => _isInitializing = true);
      
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (_isDisposed || !mounted || _currentVideoFile == null) return;
      
      // Verify file
      if (!await _currentVideoFile!.exists()) {
        throw Exception('Video file does not exist');
      }
      
      // Create controller
      _videoController = VideoPlayerController.file(_currentVideoFile!);
      _videoController!.addListener(_videoErrorListener);
      
      // Initialize
      await _videoController!.initialize().timeout(
        const Duration(seconds: 15),
        onTimeout: () => throw Exception('Initialization timeout'),
      );
      
      if (_isDisposed || !mounted) {
        _cleanupVideoController();
        return;
      }
      
      // Update state
      setState(() {
        _maxDuration = _videoController!.value.duration.inSeconds.toDouble();
        if (_trimEnd == 0 || _trimEnd > _maxDuration) {
          _trimEnd = _maxDuration;
        }
        _isInitializing = false;
      });
      
      // Start playback
      await Future.delayed(const Duration(milliseconds: 300));
      
      if (!_isDisposed && mounted && _videoController != null) {
        _videoController!.setLooping(true);
        await _videoController!.play();
      }
      
    } catch (e, stackTrace) {
      print('❌ Video init error: $e');
      print('Stack: $stackTrace');
      
      if (!_isDisposed && mounted) {
        setState(() => _isInitializing = false);
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load: ${e.toString().split('\n').first}'),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () {
                _isVideoLoading = false;
                _initializeVideo();
              },
            ),
          ),
        );
      }
    } finally {
      _isVideoLoading = false;
    }
  }

  

  Future<void> _applyTrim() async {
    if (_trimStart >= _trimEnd) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid trim range')),
      );
      return;
    }

    setState(() {
      _isProcessing = true;
      _processingProgress = 0.0;
      _processingMessage = _useLocalProcessing 
          ? 'Trimming video locally...' 
          : 'Trimming video on server...';
    });

    try {
      File? processedFile;

      if (_useLocalProcessing) {
        processedFile = await ReelEditorService.trimVideoLocal(
          videoFile: _currentVideoFile!,
          trimStart: _trimStart,
          trimEnd: _trimEnd,
          onProgress: (progress) {
            if (mounted) {
              setState(() => _processingProgress = progress);
            }
          },
        );
      } else {
        final result = await ReelEditorService.trimVideo(
          videoFile: _currentVideoFile!,
          trimStart: _trimStart,
          trimEnd: _trimEnd,
          onProgress: (progress) {
            if (mounted) {
              setState(() => _processingProgress = progress);
            }
          },
        );

        if (result['success']) {
          processedFile = await ReelEditorService.downloadProcessedVideo(
            result['video_url'],
          );
        }
      }

      if (processedFile != null) {
        await _replaceCurrentVideo(processedFile);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ Video trimmed successfully')),
          );
        }
      } else {
        throw Exception('Processing failed');
      }
    } catch (e) {
      print('❌ Trim error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Trim failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _pickAudioFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        setState(() {
          _selectedAudioFile = File(result.files.single.path!);
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Audio selected: ${result.files.single.name}')),
          );
        }
      }
    } catch (e) {
      print('❌ Audio pick error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick audio: $e')),
        );
      }
    }
  }

  Future<void> _applyAudio() async {
  if (_selectedAudioFile == null || _isDisposed || !mounted) {
    if (!_isDisposed && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an audio file first')),
      );
    }
    return;
  }

  // Verify files
  if (!await _currentVideoFile!.exists() || !await _selectedAudioFile!.exists()) {
    if (!_isDisposed && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Video or audio file not found'),
          backgroundColor: Colors.red,
        ),
      );
    }
    return;
  }

  // Pause video BEFORE processing
  if (_videoController != null && _videoController!.value.isPlaying) {
    await _videoController!.pause();
    await Future.delayed(const Duration(milliseconds: 200));
  }

  if (_isDisposed || !mounted) return;

  setState(() {
    _isProcessing = true;
    _processingProgress = 0.0;
    _processingMessage = _useLocalProcessing 
        ? 'Adding audio locally...' 
        : 'Adding audio on server...';
  });

  try {
    File? processedFile;

    if (_useLocalProcessing) {
      processedFile = await ReelEditorService.addAudioLocal(
        videoFile: _currentVideoFile!,
        audioFile: _selectedAudioFile!,
        videoVolume: _videoAudioVolume,
        audioVolume: _audioVolume,
        startTime: _audioStartTime,  // USE TRIMMED START
        endTime: _audioEndTime,      // USE TRIMMED END
        fadeIn: _fadeInAudio,
        fadeOut: _fadeOutAudio,
        replaceOriginalAudio: _replaceOriginalAudio,
        onProgress: (progress) {
          if (!_isDisposed && mounted) {
            setState(() => _processingProgress = progress);
          }
        },
      );
    } else {
      final result = await ReelEditorService.addAudioToVideo(
        videoFile: _currentVideoFile!,
        audioFile: _selectedAudioFile!,
        volume: _audioVolume,
        startTime: _audioStartTime,  // USE TRIMMED START
        endTime: _audioEndTime,      // USE TRIMMED END
        fadeInAudio: _fadeInAudio,
        fadeOutAudio: _fadeOutAudio,
        onProgress: (progress) {
          if (!_isDisposed && mounted) {
            setState(() => _processingProgress = progress);
          }
        },
      );

      if (result['success']) {
        processedFile = await ReelEditorService.downloadProcessedVideo(
          result['video_url'],
        );
      } else {
        throw Exception(result['message'] ?? 'Processing failed');
      }
    }

    if (_isDisposed || !mounted) {
      if (processedFile != null && await processedFile.exists()) {
        await processedFile.delete();
      }
      return;
    }

    if (processedFile != null && await processedFile.exists()) {
      final fileSize = await processedFile.length();
      if (fileSize < 1000) {
        throw Exception('Processed file is corrupted');
      }
      
      await _replaceCurrentVideo(processedFile);
      
      if (!_isDisposed && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Audio added successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } else {
      throw Exception('Processed file not created');
    }
  } catch (e, stackTrace) {
    print('❌ Audio error: $e');
    print('Stack: $stackTrace');
    
    if (!_isDisposed && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed: ${e.toString().split('\n').first}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  } finally {
    if (!_isDisposed && mounted) {
      setState(() => _isProcessing = false);
    }
  }
}

@override
  Widget build(BuildContext context) {
    // Safety checks
    if (_isDisposed || !mounted) {
      return const SizedBox.shrink();
    }

    if (_isInitializing) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(height: 16),
              Text('Loading video...', style: TextStyle(color: Colors.white)),
            ],
          ),
        ),
      );
    }

    // Check video controller
    if (_videoController == null || !_videoController!.value.isInitialized) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 60),
              const SizedBox(height: 16),
              const Text(
                'Video failed to load',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  if (!_isDisposed && mounted) {
                    Navigator.pop(context);
                  }
                },
                child: const Text('Go Back'),
              ),
            ],
          ),
        ),
      );
    }

    return WillPopScope(
      onWillPop: () async {
        // Clean up before popping
        if (_videoController != null) {
          await _videoController!.pause();
          await Future.delayed(const Duration(milliseconds: 100));
        }
        return true;
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Video Preview
            Center(
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: VideoPlayer(_videoController!),
              ),
            ),

            // Editor UI
            SafeArea(
              child: Column(
                children: [
                  _buildHeader(),
                  const Spacer(),
                  _buildEditorControls(),
                ],
              ),
            ),

            if (_isProcessing) _buildProcessingOverlay(),
          ],
        ),
      ),
    );
  }

  Future<void> _applyFilters() async {
    setState(() {
      _isProcessing = true;
      _processingProgress = 0.0;
      _processingMessage = 'Applying filters...';
    });

    try {
      File? processedFile;

      if (_useLocalProcessing) {
        processedFile = await ReelEditorService.applyFiltersLocal(
          videoFile: _currentVideoFile!,
          brightness: _brightness,
          contrast: _contrast,
          saturation: _saturation,
          grayscale: _grayscale,
          onProgress: (progress) {
            if (mounted) {
              setState(() => _processingProgress = progress);
            }
          },
        );
      } else {
        final result = await ReelEditorService.applyFilters(
          videoFile: _currentVideoFile!,
          brightness: _brightness,
          contrast: _contrast,
          saturation: _saturation,
          grayscale: _grayscale,
          onProgress: (progress) {
            if (mounted) {
              setState(() => _processingProgress = progress);
            }
          },
        );

        if (result['success']) {
          processedFile = await ReelEditorService.downloadProcessedVideo(
            result['video_url'],
          );
        }
      }

      if (processedFile != null) {
        await _replaceCurrentVideo(processedFile);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ Filters applied successfully')),
          );
        }
      }
    } catch (e) {
      print('❌ Filter error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Filter failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _applyTextOverlay() async {
    if (_overlayText.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please enter text first')),
        );
      }
      return;
    }

    setState(() {
      _isProcessing = true;
      _processingProgress = 0.0;
      _processingMessage = 'Adding text...';
    });

    try {
      File? processedFile;

      if (_useLocalProcessing) {
        processedFile = await ReelEditorService.addTextOverlayLocal(
          videoFile: _currentVideoFile!,
          text: _overlayText,
          fontColor: _textColor == Colors.white ? 'white' : 
                     _textColor == Colors.black ? 'black' :
                     _textColor == Colors.red ? 'red' :
                     _textColor == Colors.blue ? 'blue' : 'white',
          fontSize: _textSize.toInt(),
          position: _textPosition,
          onProgress: (progress) {
            if (mounted) {
              setState(() => _processingProgress = progress);
            }
          },
        );
      } else {
        final result = await ReelEditorService.addTextOverlay(
          videoFile: _currentVideoFile!,
          text: _overlayText,
          textColor: _textColor.value.toRadixString(16),
          textSize: _textSize,
          textPosition: _textPosition,
          onProgress: (progress) {
            if (mounted) {
              setState(() => _processingProgress = progress);
            }
          },
        );

        if (result['success']) {
          processedFile = await ReelEditorService.downloadProcessedVideo(
            result['video_url'],
          );
        }
      }

      if (processedFile != null) {
        await _replaceCurrentVideo(processedFile);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ Text added successfully')),
          );
        }
      }
    } catch (e) {
      print('❌ Text error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Text failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _applySpeed() async {
    if (_videoSpeed == 1.0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Speed is already normal')),
        );
      }
      return;
    }

    setState(() {
      _isProcessing = true;
      _processingProgress = 0.0;
      _processingMessage = 'Adjusting speed...';
    });

    try {
      File? processedFile;

      if (_useLocalProcessing) {
        processedFile = await ReelEditorService.adjustSpeedLocal(
          videoFile: _currentVideoFile!,
          speed: _videoSpeed,
          onProgress: (progress) {
            if (mounted) {
              setState(() => _processingProgress = progress);
            }
          },
        );
      } else {
        final result = await ReelEditorService.adjustSpeed(
          videoFile: _currentVideoFile!,
          speed: _videoSpeed,
          onProgress: (progress) {
            if (mounted) {
              setState(() => _processingProgress = progress);
            }
          },
        );

        if (result['success']) {
          processedFile = await ReelEditorService.downloadProcessedVideo(
            result['video_url'],
          );
        }
      }

      if (processedFile != null) {
        await _replaceCurrentVideo(processedFile);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ Speed adjusted successfully')),
          );
        }
      }
    } catch (e) {
      print('❌ Speed error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Speed failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _applyRotation() async {
    if (_rotation == 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No rotation selected')),
        );
      }
      return;
    }

    setState(() {
      _isProcessing = true;
      _processingProgress = 0.0;
      _processingMessage = 'Rotating video...';
    });

    try {
      final processedFile = await ReelEditorService.rotateVideoLocal(
        videoFile: _currentVideoFile!,
        rotation: _rotation,
        onProgress: (progress) {
          if (mounted) {
            setState(() => _processingProgress = progress);
          }
        },
      );

      if (processedFile != null) {
        await _replaceCurrentVideo(processedFile);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ Video rotated successfully')),
          );
        }
      }
    } catch (e) {
      print('❌ Rotation error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Rotation failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _applyCrop() async {
    setState(() {
      _isProcessing = true;
      _processingProgress = 0.0;
      _processingMessage = 'Cropping video...';
    });

    try {
      final processedFile = await ReelEditorService.cropVideoLocal(
        videoFile: _currentVideoFile!,
        aspectRatio: _aspectRatio,
        onProgress: (progress) {
          if (mounted) {
            setState(() => _processingProgress = progress);
          }
        },
      );

      if (processedFile != null) {
        await _replaceCurrentVideo(processedFile);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ Video cropped successfully')),
          );
        }
      }
    } catch (e) {
      print('❌ Crop error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Crop failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _applyBlur() async {
    if (_blurAmount == 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Blur amount is 0')),
        );
      }
      return;
    }

    setState(() {
      _isProcessing = true;
      _processingProgress = 0.0;
      _processingMessage = 'Adding blur effect...';
    });

    try {
      final processedFile = await ReelEditorService.addBlurEffectLocal(
        videoFile: _currentVideoFile!,
        blurAmount: _blurAmount,
        onProgress: (progress) {
          if (mounted) {
            setState(() => _processingProgress = progress);
          }
        },
      );

      if (processedFile != null) {
        await _replaceCurrentVideo(processedFile);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ Blur applied successfully')),
          );
        }
      }
    } catch (e) {
      print('❌ Blur error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Blur failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _reverseVideo() async {
    setState(() {
      _isProcessing = true;
      _processingProgress = 0.0;
      _processingMessage = 'Reversing video...';
    });

    try {
      final processedFile = await ReelEditorService.reverseVideoLocal(
        videoFile: _currentVideoFile!,
        onProgress: (progress) {
          if (mounted) {
            setState(() => _processingProgress = progress);
          }
        },
      );

      if (processedFile != null) {
        await _replaceCurrentVideo(processedFile);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('✅ Video reversed successfully')),
          );
        }
      }
    } catch (e) {
      print('❌ Reverse error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reverse failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _replaceCurrentVideo(File newFile) async {
    if (_isVideoLoading || _isDisposed || !mounted) return;
    
    print('🔄 Replacing video: ${newFile.path}');
    
    try {
      // Verify new file
      if (!await newFile.exists()) {
        throw Exception('New video file does not exist');
      }
      
      final fileSize = await newFile.length();
      if (fileSize < 1000) {
        throw Exception('New video file is corrupted');
      }
      
      print('✅ New file verified: ${fileSize} bytes');
      
      // Pause and cleanup old controller
      if (_videoController != null) {
        if (_videoController!.value.isPlaying) {
          await _videoController!.pause();
        }
        await Future.delayed(const Duration(milliseconds: 200));
        
        _videoController!.removeListener(_videoErrorListener);
        await _videoController!.dispose();
        _videoController = null;
      }
      
      // Wait for cleanup
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (_isDisposed || !mounted) return;
      
      // Update file and state
      setState(() {
        _currentVideoFile = newFile;
        _isInitializing = true;
      });
      
      // Wait before initializing
      await Future.delayed(const Duration(milliseconds: 300));
      
      if (_isDisposed || !mounted) return;
      
      // Initialize new video
      _isVideoLoading = false;
      await _initializeVideo();
      
    } catch (e, stackTrace) {
      print('❌ Replace error: $e');
      print('Stack: $stackTrace');
      
      if (!_isDisposed && mounted) {
        setState(() => _isInitializing = false);
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString().split('\n').first}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }



  Future<void> _publishReel() async {
    if (_isProcessing) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Publish Reel'),
        content: const Text('Ready to publish your video?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Publish'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() {
      _isProcessing = true;
      _processingMessage = 'Publishing reel...';
      _processingProgress = 0.0;
    });

    try {
      final videoBytes = await _currentVideoFile!.readAsBytes();
      final fileName = 'reel_${DateTime.now().millisecondsSinceEpoch}.mp4';
      
      final apiService = Provider.of<ApiService>(context, listen: false);
      
      await apiService.createPost(
        content: _captionController.text.trim(),
        mediaBytes: videoBytes,
        mediaFileName: fileName,
        mediaType: 'video',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Reel published successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      print('❌ Publish error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to publish: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: const Icon(Icons.close, color: Colors.white, size: 30),
            onPressed: () => Navigator.pop(context),
          ),
          Column(
            children: [
              const Text(
                'Edit Reel',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.phone_android, color: Colors.white70, size: 16),
                  Switch(
                    value: _useLocalProcessing,
                    onChanged: (value) {
                      setState(() => _useLocalProcessing = value);
                    },
                    activeColor: Colors.green,
                  ),
                  const Text(
                    'Local',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ],
          ),
          TextButton(
            onPressed: _isProcessing ? null : _publishReel,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.blue,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Apply Trim',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditorControls() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.8),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildTabs(),
          Container(
            height: 320,
            padding: const EdgeInsets.all(16),
            child: _buildTabContent(),
          ),
        ],
      ),
    );
  }

  Widget _buildTabs() {
    final tabs = [
      {'icon': Icons.content_cut, 'label': 'Trim'},
      {'icon': Icons.music_note, 'label': 'Audio'},
      {'icon': Icons.filter, 'label': 'Filters'},
      {'icon': Icons.text_fields, 'label': 'Text'},
      {'icon': Icons.speed, 'label': 'Speed'},
      {'icon': Icons.crop, 'label': 'Crop'},
      {'icon': Icons.rotate_right, 'label': 'Rotate'},
      {'icon': Icons.blur_on, 'label': 'Effects'},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final tab = tabs[index];
          final isSelected = _selectedTab == index;
          
          return GestureDetector(
            onTap: () => setState(() => _selectedTab = index),
            child: Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? Colors.blue : Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    tab['icon'] as IconData,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    tab['label'] as String,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildTabContent() {
    switch (_selectedTab) {
      case 0:
        return _buildTrimTab();
      case 1:
        return _buildAudioTab();
      case 2:
        return _buildFiltersTab();
      case 3:
        return _buildTextTab();
      case 4:
        return _buildSpeedTab();
      case 5:
        return _buildCropTab();
      case 6:
        return _buildRotateTab();
      case 7:
        return _buildEffectsTab();
      default:
        return const SizedBox();
    }
  }

  Widget _buildTrimTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Trim Video',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          
          Text(
            'Start: ${_trimStart.toStringAsFixed(1)}s',
            style: const TextStyle(color: Colors.white70),
          ),
          Slider(
            value: _trimStart,
            min: 0,
            max: _maxDuration,
            onChanged: (value) {
              setState(() {
                _trimStart = value;
                if (_trimStart >= _trimEnd) {
                  _trimEnd = (_trimStart + 1).clamp(0, _maxDuration);
                }
              });
            },
            activeColor: Colors.blue,
          ),
          
          const SizedBox(height: 8),
          
          Text(
            'End: ${_trimEnd.toStringAsFixed(1)}s',
            style: const TextStyle(color: Colors.white70),
          ),
          Slider(
            value: _trimEnd,
            min: 0,
            max: _maxDuration,
            onChanged: (value) {
              setState(() {
                _trimEnd = value;
                if (_trimEnd <= _trimStart) {
                  _trimStart = (_trimEnd - 1).clamp(0, _maxDuration);
                }
              });
            },
            activeColor: Colors.blue,
          ),
          
          const SizedBox(height: 16),
          
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Duration: ${(_trimEnd - _trimStart).toStringAsFixed(1)}s',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          
          const SizedBox(height: 16),
          
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _applyTrim,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: const Text('Apply Trim'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAudioTab() {
  return SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Audio',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        
        ElevatedButton.icon(
          onPressed: _pickAudioFile,
          icon: const Icon(Icons.upload_file),
          label: Text(_selectedAudioFile == null 
            ? 'Select Audio File' 
            : 'Audio Selected'),
          style: ElevatedButton.styleFrom(
            backgroundColor: _selectedAudioFile == null 
              ? Colors.white.withOpacity(0.1) 
              : Colors.green,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          ),
        ),
        
        if (_selectedAudioFile != null) ...[
          const SizedBox(height: 24),
          
          // Advanced Audio Trimmer
          AdvancedAudioTrimmer(
            audioFile: _selectedAudioFile!,
            maxDuration: _maxDuration,
            onTrimChanged: (startTime, endTime) {
              setState(() {
                _audioStartTime = startTime;
                _audioEndTime = endTime;
              });
            },
          ),
          
          const SizedBox(height: 24),
          const Divider(color: Colors.white30),
          const SizedBox(height: 16),
          
          const Text(
            'Audio Mixing',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          
          Text(
            'Music Volume: ${(_audioVolume * 100).toInt()}%',
            style: const TextStyle(color: Colors.white70),
          ),
          Slider(
            value: _audioVolume,
            min: 0,
            max: 2,
            onChanged: (value) => setState(() => _audioVolume = value),
            activeColor: Colors.blue,
          ),
          
          Text(
            'Original Audio: ${(_videoAudioVolume * 100).toInt()}%',
            style: const TextStyle(color: Colors.white70),
          ),
          Slider(
            value: _videoAudioVolume,
            min: 0,
            max: 1,
            onChanged: (value) => setState(() => _videoAudioVolume = value),
            activeColor: Colors.blue,
          ),
          
          SwitchListTile(
            title: const Text('Replace Original Audio', style: TextStyle(color: Colors.white)),
            subtitle: const Text(
              'Remove video audio completely',
              style: TextStyle(color: Colors.white60, fontSize: 12),
            ),
            value: _replaceOriginalAudio,
            onChanged: (value) => setState(() => _replaceOriginalAudio = value),
            activeColor: Colors.blue,
            contentPadding: EdgeInsets.zero,
          ),
          
          const SizedBox(height: 16),
          const Text(
            'Audio Effects',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          
          SwitchListTile(
            title: const Text('Fade In', style: TextStyle(color: Colors.white)),
            subtitle: const Text(
              'Gradually increase volume at start',
              style: TextStyle(color: Colors.white60, fontSize: 12),
            ),
            value: _fadeInAudio,
            onChanged: (value) => setState(() => _fadeInAudio = value),
            activeColor: Colors.blue,
            contentPadding: EdgeInsets.zero,
          ),
          
          SwitchListTile(
            title: const Text('Fade Out', style: TextStyle(color: Colors.white)),
            subtitle: const Text(
              'Gradually decrease volume at end',
              style: TextStyle(color: Colors.white60, fontSize: 12),
            ),
            value: _fadeOutAudio,
            onChanged: (value) => setState(() => _fadeOutAudio = value),
            activeColor: Colors.blue,
            contentPadding: EdgeInsets.zero,
          ),
          
          const SizedBox(height: 24),
          
          // Summary box
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.withOpacity(0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.blue, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Audio Summary',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildSummaryRow('Selected Duration', 
                  '${(_audioEndTime - _audioStartTime).toStringAsFixed(1)}s'),
                _buildSummaryRow('Start Time', 
                  '${_audioStartTime.toStringAsFixed(1)}s'),
                _buildSummaryRow('End Time', 
                  '${_audioEndTime.toStringAsFixed(1)}s'),
                _buildSummaryRow('Music Volume', 
                  '${(_audioVolume * 100).toInt()}%'),
                _buildSummaryRow('Video Audio', 
                  _replaceOriginalAudio ? 'Muted' : '${(_videoAudioVolume * 100).toInt()}%'),
              ],
            ),
          ),
          
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _applyAudio,
              icon: const Icon(Icons.music_note, size: 24),
              label: const Text(
                'Apply Audio',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                padding: const EdgeInsets.symmetric(vertical: 18),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

Widget _buildSummaryRow(String label, String value) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

  Widget _buildFiltersTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Filters',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          
          Text(
            'Brightness: ${_brightness.toStringAsFixed(2)}',
            style: const TextStyle(color: Colors.white70),
          ),
          Slider(
            value: _brightness,
            min: -1,
            max: 1,
            onChanged: (value) => setState(() => _brightness = value),
            activeColor: Colors.blue,
          ),
          
          const SizedBox(height: 8),
          
          Text(
            'Contrast: ${_contrast.toStringAsFixed(2)}',
            style: const TextStyle(color: Colors.white70),
          ),
          Slider(
            value: _contrast,
            min: 0,
            max: 3,
            onChanged: (value) => setState(() => _contrast = value),
            activeColor: Colors.blue,
          ),
          
          const SizedBox(height: 8),
          
          Text(
            'Saturation: ${_saturation.toStringAsFixed(2)}',
            style: const TextStyle(color: Colors.white70),
          ),
          Slider(
            value: _saturation,
            min: 0,
            max: 3,
            onChanged: (value) => setState(() => _saturation = value),
            activeColor: Colors.blue,
          ),
          
          const SizedBox(height: 8),
          
          SwitchListTile(
            title: const Text('Grayscale', style: TextStyle(color: Colors.white)),
            value: _grayscale,
            onChanged: (value) => setState(() => _grayscale = value),
            activeColor: Colors.blue,
            contentPadding: EdgeInsets.zero,
          ),
          
          const SizedBox(height: 16),
          
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _applyFilters,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: const Text('Apply Filters'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Text Overlay',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 16),
          
          TextField(
            onChanged: (value) => setState(() => _overlayText = value),
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Enter text...',
              hintStyle: TextStyle(color: Colors.white.withOpacity(0.5)),
              filled: true,
              fillColor: Colors.white.withOpacity(0.1),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
            ),
            maxLines: 2,
          ),
          
          const SizedBox(height: 16),
          
          Text(
            'Text Size: ${_textSize.toInt()}',
            style: const TextStyle(color: Colors.white70),
          ),
          Slider(
            value: _textSize,
            min: 20,
            max: 80,
            onChanged: (value) => setState(() => _textSize = value),
            activeColor: Colors.blue,
          ),
          
          const SizedBox(height: 16),
          
          const Text(
            'Text Color:',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildColorButton(Colors.white),
              _buildColorButton(Colors.black),
              _buildColorButton(Colors.red),
              _buildColorButton(Colors.blue),
              _buildColorButton(Colors.yellow),
              _buildColorButton(Colors.green),
            ],
          ),
          
          const SizedBox(height: 16),
          
          const Text(
            'Text Position:',
            style: TextStyle(color: Colors.white70),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _buildTextPositionButton('Top', 'top'),
              const SizedBox(width: 8),
              _buildTextPositionButton('Center', 'center'),
              const SizedBox(width: 8),
              _buildTextPositionButton('Bottom', 'bottom'),
            ],
          ),
          
          const SizedBox(height: 16),
          
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _applyTextOverlay,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: const Text('Apply Text'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColorButton(Color color) {
    final isSelected = _textColor == color;
    return GestureDetector(
      onTap: () => setState(() => _textColor = color),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected ? Colors.blue : Colors.white30,
            width: isSelected ? 3 : 1,
          ),
        ),
      ),
    );
  }

  Widget _buildTextPositionButton(String label, String value) {
    final isSelected = _textPosition == value;
    
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _textPosition = value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? Colors.blue : Colors.white.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSpeedTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Video Speed',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              _buildSpeedButton('0.5x', 0.5),
              _buildSpeedButton('0.75x', 0.75),
              _buildSpeedButton('1x', 1.0),
              _buildSpeedButton('1.25x', 1.25),
              _buildSpeedButton('1.5x', 1.5),
              _buildSpeedButton('2x', 2.0),
            ],
          ),
          
          const SizedBox(height: 24),
          
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Selected Speed:',
                  style: TextStyle(color: Colors.white70),
                ),
                Text(
                  '${_videoSpeed}x',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 24),
          
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _applySpeed,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: const Text('Apply Speed'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpeedButton(String label, double speed) {
    final isSelected = _videoSpeed == speed;
    
    return GestureDetector(
      onTap: () => setState(() => _videoSpeed = speed),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blue : Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? Colors.blue : Colors.white30,
            width: 2,
          ),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _buildCropTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Crop / Aspect Ratio',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          
          const Text(
            'Select Aspect Ratio:',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 16),
          
          _buildAspectRatioOption('9:16', 'Vertical (Reels)', Icons.stay_current_portrait),
          const SizedBox(height: 12),
          _buildAspectRatioOption('1:1', 'Square (Instagram)', Icons.crop_square),
          const SizedBox(height: 12),
          _buildAspectRatioOption('16:9', 'Horizontal (YouTube)', Icons.stay_current_landscape),
          
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _applyCrop,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              child: const Text('Apply Crop'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAspectRatioOption(String ratio, String description, IconData icon) {
    final isSelected = _aspectRatio == ratio;
    return GestureDetector(
      onTap: () => setState(() => _aspectRatio = ratio),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blue.withOpacity(0.3) : Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? Colors.blue : Colors.white30, width: 2),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 32),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ratio,
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    description,
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
            ),
            if (isSelected) const Icon(Icons.check_circle, color: Colors.blue, size: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildRotateTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Rotate Video',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 24),
          
          const Text(
            'Select Rotation:',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 16),
          
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildRotationButton('90°', 90),
              _buildRotationButton('180°', 180),
              _buildRotationButton('270°', 270),
            ],
          ),
          
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Current Rotation:',
                  style: TextStyle(color: Colors.white70),
                ),
                Text(
                  '$_rotation°',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () => setState(() => _rotation = 0),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red.withOpacity(0.3)),
                  child: const Text('Reset'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: _applyRotation,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text('Apply Rotation'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRotationButton(String label, int degrees) {
    final isSelected = _rotation == degrees;
    return GestureDetector(
      onTap: () => setState(() => _rotation = degrees),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? Colors.blue : Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? Colors.blue : Colors.white30, width: 2),
        ),
        child: Column(
          children: [
            const Icon(Icons.rotate_right, color: Colors.white, size: 32),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEffectsTab() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Video Effects',
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          
          Text(
            'Blur Amount: ${_blurAmount.toStringAsFixed(1)}',
            style: const TextStyle(color: Colors.white70),
          ),
          Slider(
            value: _blurAmount,
            min: 0,
            max: 20,
            onChanged: (value) => setState(() => _blurAmount = value),
            activeColor: Colors.blue,
          ),
          
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _applyBlur,
                  icon: const Icon(Icons.blur_on),
                  label: const Text('Apply Blur'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          const Divider(color: Colors.white30),
          const SizedBox(height: 16),
          
          const Text(
            'Special Effects:',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 12),
          
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _reverseVideo,
              icon: const Icon(Icons.fast_rewind),
              label: const Text('Reverse Video'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.purple,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
          
          const SizedBox(height: 12),
          
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    setState(() {
                      _isProcessing = true;
                      _processingMessage = 'Extracting audio...';
                    });
                    
                    try {
                      final audioFile = await ReelEditorService.extractAudioLocal(
                        videoFile: _currentVideoFile!,
                        format: 'mp3',
                        onProgress: (progress) {
                          if (mounted) {
                            setState(() => _processingProgress = progress);
                          }
                        },
                      );
                      
                      if (audioFile != null && mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Audio saved: ${audioFile.path}')),
                        );
                      }
                    } catch (e) {
                      print('❌ Audio extraction error: $e');
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Failed to extract audio: $e')),
                        );
                      }
                    } finally {
                      if (mounted) {
                        setState(() => _isProcessing = false);
                      }
                    }
                  },
                  icon: const Icon(Icons.audiotrack, size: 20),
                  label: const Text('Extract Audio', style: TextStyle(fontSize: 12)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProcessingOverlay() {
    return Container(
      color: Colors.black.withOpacity(0.9),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 100,
              height: 100,
              child: CircularProgressIndicator(
                value: _processingProgress,
                strokeWidth: 6,
                color: Colors.blue,
                backgroundColor: Colors.white24,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              _processingMessage,
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              '${(_processingProgress * 100).toInt()}%',
              style: const TextStyle(color: Colors.white70, fontSize: 16),
            ),
            const SizedBox(height: 24),
            Text(
              _useLocalProcessing ? '📱 Processing on device...' : '☁️ Processing on server...',
              style: const TextStyle(color: Colors.white60, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}