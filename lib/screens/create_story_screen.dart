import 'dart:io';
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:video_player/video_player.dart';
import 'package:provider/provider.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:webview_flutter/webview_flutter.dart';
import 'package:image_editor_plus/image_editor_plus.dart';
import '../services/story_service.dart';

class CreateStoryScreen extends StatefulWidget {
  final VoidCallback? onStoryCreated;
  const CreateStoryScreen({super.key, this.onStoryCreated});

  @override
  State<CreateStoryScreen> createState() => _CreateStoryScreenState();
}

class _CreateStoryScreenState extends State<CreateStoryScreen> with SingleTickerProviderStateMixin {
  File? _mediaFile;
  String _mediaType = 'image';
  VideoPlayerController? _videoController;
  final TextEditingController _captionController = TextEditingController();
  bool _isLoading = false;
  
  // Audio properties
  File? _audioFile;
  String? _audioFileName;
  final AudioPlayer _audioPlayer = AudioPlayer();
  double _audioVolume = 1.0;
  double _audioDuration = 0.0;
  double _audioStartTime = 0.0;
  double _audioEndTime = 0.0;
  bool _isPlayingAudio = false;
  StreamSubscription? _positionSubscription;
  double _processingProgress = 0.0;
  
  // WebView for WaveSurfer
  WebViewController? _webViewController;
  bool _showWaveformEditor = false;
  
  // Animation
  late AnimationController _waveAnimController;

  @override
  void initState() {
    super.initState();
    _waveAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();
    _initializeWebView();
  }

  void _initializeWebView() {
    _webViewController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF1A1A1A))
      ..addJavaScriptChannel(
        'FlutterChannel',
        onMessageReceived: (JavaScriptMessage message) {
          print('📨 RAW WebView message: ${message.message}');
          _handleWebViewMessage(message.message);
        },
      );
    
    // Load HTML content directly instead of from asset
    _loadWaveSurferHTML();
  }

  Future<void> _loadWaveSurferHTML() async {
    if (_webViewController == null) return;
    
    // Load from asset first
    try {
      await _webViewController!.loadFlutterAsset('assets/wavesurfer.html');
      print('✅ Loaded WaveSurfer from asset');
    } catch (e) {
      print('❌ Error loading asset: $e');
      // Fallback: load from URL if needed
    }
  }

  void _handleWebViewMessage(String message) {
    try {
      print('📨 WebView message: $message');
      
      final data = jsonDecode(message);
      if (data['type'] == 'regionUpdated') {
        final start = (data['start'] as num).toDouble();
        final end = (data['end'] as num).toDouble();
        
        setState(() {
          _audioStartTime = start;
          _audioEndTime = end;
        });
        
        print('✅ Region updated via message: ${_audioStartTime.toStringAsFixed(2)}s - ${_audioEndTime.toStringAsFixed(2)}s');
        
        // If audio is playing, restart with new trim points
        if (_isPlayingAudio) {
          _toggleAudioPlayback(); // Stop current playback
          Future.delayed(const Duration(milliseconds: 100), () {
            _toggleAudioPlayback(); // Start with new trim points
          });
        }
      } else if (data['type'] == 'ready') {
        print('✅ WaveSurfer ready');
      }
    } catch (e) {
      print('❌ Error parsing WebView message: $e');
    }
  }

  @override
  void dispose() {
    _videoController?.dispose();
    _captionController.dispose();
    _audioPlayer.dispose();
    _positionSubscription?.cancel();
    _waveAnimController.dispose();
    super.dispose();
  }

  Future<void> _pickMedia() async {
    final picker = ImagePicker();
    
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              _buildMediaOption(Icons.photo_camera, 'Take Photo', Colors.blue, () async {
                Navigator.pop(context);
                final image = await picker.pickImage(source: ImageSource.camera);
                if (image != null) _setMediaFile(File(image.path), 'image');
              }),
              _buildMediaOption(Icons.photo_library, 'Choose Photo', Colors.green, () async {
                Navigator.pop(context);
                final image = await picker.pickImage(source: ImageSource.gallery);
                if (image != null) _setMediaFile(File(image.path), 'image');
              }),
              _buildMediaOption(Icons.videocam, 'Record Video', Colors.red, () async {
                Navigator.pop(context);
                final video = await picker.pickVideo(
                  source: ImageSource.camera,
                  maxDuration: const Duration(seconds: 30),
                );
                if (video != null) _setMediaFile(File(video.path), 'video');
              }),
              _buildMediaOption(Icons.video_library, 'Choose Video', Colors.purple, () async {
                Navigator.pop(context);
                final video = await picker.pickVideo(
                  source: ImageSource.gallery,
                  maxDuration: const Duration(seconds: 30),
                );
                if (video != null) _setMediaFile(File(video.path), 'video');
              }),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaOption(IconData icon, String label, Color color, VoidCallback onTap) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 24),
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
      trailing: const Icon(Icons.chevron_right, color: Colors.grey),
      onTap: onTap,
    );
  }

  void _setMediaFile(File file, String type) {
    setState(() {
      _mediaFile = file;
      _mediaType = type;
    });

    if (type == 'video') {
      _videoController?.dispose();
      _videoController = VideoPlayerController.file(file)
        ..initialize().then((_) => setState(() {}));
    }
  }

  Future<void> _openImageEditor() async {
    if (_mediaFile == null || _mediaType != 'image') return;

    try {
      final imageBytes = await _mediaFile!.readAsBytes();
      
      final editedImage = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ImageEditor(image: imageBytes),
        ),
      );

      if (editedImage != null) {
        final tempDir = await getTemporaryDirectory();
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final editedFile = File('${tempDir.path}/edited_$timestamp.jpg');
        await editedFile.writeAsBytes(editedImage);
        
        setState(() {
          _mediaFile = editedFile;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Image edited successfully!'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      print('❌ Error opening image editor: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error opening editor: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _pickAudioFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.audio,
      allowMultiple: false,
    );

    if (result != null && result.files.single.path != null) {
      final audioFile = File(result.files.single.path!);
      
      // Stop any playing audio
      await _audioPlayer.stop();
      await _positionSubscription?.cancel();
      
      setState(() {
        _audioFile = audioFile;
        _audioFileName = result.files.single.name;
        _showWaveformEditor = false;
        _isPlayingAudio = false;
      });

      // Get duration
      try {
        await _audioPlayer.setSource(DeviceFileSource(audioFile.path));
        final duration = await _audioPlayer.getDuration();
        
        final durationSeconds = (duration?.inMilliseconds.toDouble() ?? 0.0) / 1000;
        
        setState(() {
          _audioDuration = durationSeconds;
          _audioStartTime = 0.0;
          _audioEndTime = durationSeconds > 30.0 ? 30.0 : durationSeconds;
        });
        
        print('📊 Audio loaded: ${_audioDuration.toStringAsFixed(2)}s, Initial trim: ${_audioStartTime.toStringAsFixed(2)}s - ${_audioEndTime.toStringAsFixed(2)}s');
        
        // Load audio into WaveSurfer
        _loadAudioIntoWaveSurfer();
      } catch (e) {
        print('❌ Error loading audio: $e');
      }
    }
  }

  Future<void> _loadAudioIntoWaveSurfer() async {
    if (_audioFile == null || _webViewController == null) return;
    
    try {
      final audioBytes = await _audioFile!.readAsBytes();
      final base64Audio = base64Encode(audioBytes);
      
      // Load audio into WaveSurfer via JavaScript
      await _webViewController!.runJavaScript('''
        (function() {
          const audioData = '$base64Audio';
          const audioBlob = new Blob(
            [Uint8Array.from(atob(audioData), c => c.charCodeAt(0))],
            { type: 'audio/mpeg' }
          );
          const audioUrl = URL.createObjectURL(audioBlob);
          
          if (!wavesurfer) {
            initWaveSurfer();
          }
          
          document.getElementById('loading').classList.add('active');
          wavesurfer.loadBlob(audioBlob);
          document.getElementById('waveformContainer').style.display = 'block';
        })();
      ''');
    } catch (e) {
      print('❌ Error loading audio into WaveSurfer: $e');
    }
  }

  Future<void> _openWaveformEditor() async {
    if (_audioFile == null) return;
    
    // Pause any playing audio before opening editor
    if (_isPlayingAudio) {
      await _toggleAudioPlayback();
    }
    
    setState(() {
      _showWaveformEditor = true;
    });
  }

  Future<void> _getRegionDataFromWebView() async {
    if (_webViewController == null) {
      print('❌ WebView controller is null');
      return;
    }
    
    try {
      print('🔍 Getting region data from WebView...');
      
      // Try Method 2 first (since it worked in the logs)
      try {
        final result = await _webViewController!.runJavaScriptReturningResult('window.getRegionData()');
        print('📥 Method 2 result: $result');
        
        if (result != null && result.toString() != 'null') {
          String resultString = result.toString();
          
          // Remove surrounding quotes if present
          if (resultString.startsWith('"') && resultString.endsWith('"')) {
            resultString = resultString.substring(1, resultString.length - 1);
          }
          // Unescape any escaped quotes
          resultString = resultString.replaceAll('\\"', '"');
          
          print('📥 Cleaned result: $resultString');
          
          final data = jsonDecode(resultString);
          final start = (data['start'] as num).toDouble();
          final end = (data['end'] as num).toDouble();
          
          if (start >= 0 && end > start) {
            setState(() {
              _audioStartTime = start;
              _audioEndTime = end;
            });
            print('✅ SUCCESS! Updated trim: ${_audioStartTime.toStringAsFixed(2)}s - ${_audioEndTime.toStringAsFixed(2)}s');
            
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('✂️ Trimmed: ${_audioStartTime.toStringAsFixed(1)}s - ${_audioEndTime.toStringAsFixed(1)}s'),
                  backgroundColor: Colors.green,
                  duration: const Duration(seconds: 2),
                ),
              );
            }
            return; // Success - exit immediately
          } else {
            print('⚠️ Invalid region: start=$start, end=$end');
          }
        } else {
          print('⚠️ Method 2 returned null or invalid');
        }
      } catch (e) {
        print('⚠️ Method 2 failed: $e');
      }
      
      // Fallback to Method 1
      try {
        final result = await _webViewController!.runJavaScriptReturningResult(
          'JSON.stringify(window.currentRegion || {start: 0, end: 0})'
        );
        
        print('📥 Method 1 raw result: $result');
        
        if (result != null && result.toString() != 'null') {
          String resultString = result.toString();
          if (resultString.startsWith('"') && resultString.endsWith('"')) {
            resultString = resultString.substring(1, resultString.length - 1);
          }
          resultString = resultString.replaceAll('\\"', '"');
          
          print('📥 Method 1 cleaned: $resultString');
          
          final data = jsonDecode(resultString);
          
          if (data['start'] != null && data['end'] != null) {
            final start = (data['start'] as num).toDouble();
            final end = (data['end'] as num).toDouble();
            
            if (start >= 0 && end > start) {
              setState(() {
                _audioStartTime = start;
                _audioEndTime = end;
              });
              
              print('✅ Updated via Method 1: ${_audioStartTime.toStringAsFixed(2)}s - ${_audioEndTime.toStringAsFixed(2)}s');
              return;
            }
          }
        }
      } catch (e) {
        print('⚠️ Method 1 failed: $e');
      }
      
      print('⚠️ Could not get valid region data - keeping current values: ${_audioStartTime}s - ${_audioEndTime}s');
      
    } catch (e) {
      print('❌ Error getting region data: $e');
    }
  }

  Future<void> _toggleAudioPlayback() async {
    if (_audioFile == null) return;

    if (_isPlayingAudio) {
      await _audioPlayer.pause();
      _positionSubscription?.cancel();
      setState(() => _isPlayingAudio = false);
    } else {
      try {
        // Stop any existing playback completely
        await _audioPlayer.stop();
        await _positionSubscription?.cancel();
        
        // Release and set fresh source
        await _audioPlayer.release();
        await _audioPlayer.setSource(DeviceFileSource(_audioFile!.path));
        await _audioPlayer.setVolume(_audioVolume);
        
        print('🎵 Seeking to start: ${_audioStartTime.toStringAsFixed(2)}s (end: ${_audioEndTime.toStringAsFixed(2)}s)');
        
        // Wait a bit for source to be ready, then seek
        await Future.delayed(const Duration(milliseconds: 100));
        
        // Seek to the START of the trimmed region
        await _audioPlayer.seek(Duration(milliseconds: (_audioStartTime * 1000).toInt()));
        
        // Wait for seek to complete
        await Future.delayed(const Duration(milliseconds: 50));
        
        // Start playback
        await _audioPlayer.resume();
        
        setState(() => _isPlayingAudio = true);
        
        // Monitor position and stop at end of trim
        _positionSubscription = _audioPlayer.onPositionChanged.listen((position) {
          final currentSeconds = position.inMilliseconds / 1000.0;
          
          // Stop when we reach the END of the trimmed region
          if (currentSeconds >= _audioEndTime) {
            print('⏹️ Stopping at ${currentSeconds.toStringAsFixed(2)}s (target: ${_audioEndTime.toStringAsFixed(2)}s)');
            _audioPlayer.pause();
            _positionSubscription?.cancel();
            if (mounted) {
              setState(() {
                _isPlayingAudio = false;
              });
            }
          }
        });
      } catch (e) {
        print('❌ Error playing audio: $e');
        if (mounted) {
          setState(() => _isPlayingAudio = false);
        }
      }
    }
  }

  Future<void> _createStory() async {
  if (_mediaFile == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Please select media')),
    );
    return;
  }

  setState(() {
    _isLoading = true;
    _processingProgress = 0.0;
    _processingStatus = 'Preparing...';
  });

  try {
    final storyService = Provider.of<StoryService>(context, listen: false);
    Map<String, dynamic> result;

    if (_audioFile != null) {
      final duration = _audioEndTime - _audioStartTime;
      final limitedDuration = duration > 30.0 ? 30.0 : duration;
      
      print('🎵 Creating story with audio (CLIENT-SIDE processing)...');
      
      result = await storyService.createStoryWithAudio(
        mediaFile: _mediaFile!,
        mediaType: _mediaType,
        audioFile: _audioFile!,
        volume: _audioVolume,
        startTime: _audioStartTime,
        endTime: _audioStartTime + limitedDuration,
        caption: _captionController.text.trim().isEmpty 
            ? null 
            : _captionController.text.trim(),
        onProgress: (status, progress) {
          if (mounted) {
            setState(() {
              _processingStatus = status;
              _processingProgress = progress;
            });
          }
        },
      );
    } else {
      print('📸 Creating story without audio...');
      
      setState(() => _processingStatus = 'Uploading...');
      
      result = await storyService.createStory(
        mediaFile: _mediaFile!,
        mediaType: _mediaType,
        caption: _captionController.text.trim().isEmpty 
            ? null 
            : _captionController.text.trim(),
      );
    }

    if (result['success']) {
      if (widget.onStoryCreated != null) widget.onStoryCreated!();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Story created successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } else {
      throw Exception(result['message']);
    }
  } catch (e) {
    print('❌ Story creation error: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  } finally {
    if (mounted) {
      setState(() {
        _isLoading = false;
        _processingProgress = 0.0;
        _processingStatus = '';
      });
    }
  }
}

// Add this variable to your state
String _processingStatus = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _showWaveformEditor ? 'Trim Audio' : 'Create Story',
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          if (_showWaveformEditor)
            TextButton(
              onPressed: () {
                setState(() {
                  _showWaveformEditor = false;
                });
              },
              child: const Text('Done', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
            )
          else ...[
            if (_mediaFile != null && _mediaType == 'image' && !_isLoading)
              IconButton(
                icon: const Icon(Icons.edit, color: Colors.white),
                onPressed: _openImageEditor,
                tooltip: 'Edit Image',
              ),
            if (_mediaFile != null && !_isLoading)
              TextButton(
                onPressed: _createStory,
                style: TextButton.styleFrom(
                  backgroundColor: Colors.blue,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                ),
                child: const Text('Share', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
          ],
          const SizedBox(width: 12),
        ],
      ),
      body: _showWaveformEditor ? _buildWaveformEditor() : (_isLoading ? _buildLoadingView() : _buildMainContent()),
    );
  }

  Widget _buildWaveformEditor() {
    if (_webViewController == null) {
      return const Center(child: CircularProgressIndicator());
    }
    
    return Column(
      children: [
        // Debug info bar
        Container(
          padding: const EdgeInsets.all(8),
          color: Colors.blue.withOpacity(0.2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Current trim: ${_audioStartTime.toStringAsFixed(1)}s - ${_audioEndTime.toStringAsFixed(1)}s',
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              ElevatedButton(
                onPressed: () async {
                  print('🧪 Testing WebView connection...');
                  await _getRegionDataFromWebView();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                ),
                child: const Text('Trim', style: TextStyle(fontSize: 11)), //Test button converted to trim
              ),
            ],
          ),
        ),
        Expanded(
          child: WebViewWidget(controller: _webViewController!),
        ),
      ],
    );
  }

  Widget _buildLoadingView() {
  return Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 120,
          height: 120,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 120,
                height: 120,
                child: CircularProgressIndicator(
                  value: _processingProgress,
                  strokeWidth: 8,
                  backgroundColor: Colors.grey[800],
                  valueColor: AlwaysStoppedAnimation<Color>(
                    _processingProgress < 0.8 ? Colors.blue : Colors.green,
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${(_processingProgress * 100).toInt()}%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (_audioFile != null)
                    Icon(
                      _processingProgress < 0.8 ? Icons.phone_android : Icons.cloud_upload,
                      color: Colors.white54,
                      size: 20,
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        Text(
          _processingStatus.isNotEmpty ? _processingStatus : 'Creating your story...',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _audioFile != null 
              ? (_processingProgress < 0.8 
                  ? '📱 Processing on your device...' 
                  : '☁️ Uploading to server...')
              : 'Uploading media...',
          style: const TextStyle(color: Colors.white54, fontSize: 14),
        ),
        if (_audioFile != null && _processingProgress < 0.8)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.2),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.blue.withOpacity(0.3)),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.info_outline, color: Colors.blue, size: 16),
                  SizedBox(width: 8),
                  Text(
                    'No server processing needed!',
                    style: TextStyle(color: Colors.blue, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

  Widget _buildMainContent() {
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: _mediaFile == null ? _pickMedia : null,
            onLongPress: _mediaFile != null && _mediaType == 'image' ? _openImageEditor : null,
            child: _buildMediaPreview(),
          ),
        ),
        
        Container(
          decoration: BoxDecoration(
            color: Colors.grey[900],
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_mediaFile != null) ...[
                  TextField(
                    controller: _captionController,
                    style: const TextStyle(color: Colors.white),
                    maxLines: 2,
                    maxLength: 500,
                    decoration: InputDecoration(
                      hintText: 'Add a caption...',
                      hintStyle: TextStyle(color: Colors.grey[600]),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Colors.grey[850],
                      counterStyle: TextStyle(color: Colors.grey[600]),
                      contentPadding: const EdgeInsets.all(16),
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  if (_audioFile == null)
                    _buildAddMusicButton()
                  else
                    _buildAudioControls(),
                  
                  const SizedBox(height: 16),
                  _buildQuickActions(),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMediaPreview() {
    if (_mediaFile == null) {
      return Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          decoration: BoxDecoration(
            color: Colors.grey[900],
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.grey[800]!, width: 2),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: _pickMedia,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 80, horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.grey[850],
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 64,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Tap to add photo or video',
                      style: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Long press image to edit',
                      style: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget mediaWidget;
    if (_mediaType == 'image') {
      mediaWidget = Image.file(_mediaFile!, fit: BoxFit.contain);
    } else if (_videoController != null && _videoController!.value.isInitialized) {
      mediaWidget = AspectRatio(
        aspectRatio: _videoController!.value.aspectRatio,
        child: VideoPlayer(_videoController!),
      );
    } else {
      mediaWidget = const Center(child: CircularProgressIndicator());
    }

    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            spreadRadius: 5,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: mediaWidget,
      ),
    );
  }

  Widget _buildAddMusicButton() {
    return InkWell(
      onTap: _pickAudioFile,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey[850],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.blue.withOpacity(0.3)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.music_note, color: Colors.blue),
            ),
            const SizedBox(width: 16),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add Music',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '✨ Advanced waveform editor with trim',
                    style: TextStyle(color: Colors.green, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward_ios, color: Colors.grey, size: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildAudioControls() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[850],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.music_note, color: Colors.blue, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _audioFileName ?? 'Audio',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${(_audioEndTime - _audioStartTime).toStringAsFixed(1)}s selected',
                      style: TextStyle(color: Colors.grey[500], fontSize: 12),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(_isPlayingAudio ? Icons.pause_circle_filled : Icons.play_circle_filled),
                color: Colors.blue,
                iconSize: 32,
                onPressed: _toggleAudioPlayback,
                tooltip: 'Play trimmed selection (${_audioStartTime.toStringAsFixed(1)}s - ${_audioEndTime.toStringAsFixed(1)}s)',
              ),
              IconButton(
                icon: const Icon(Icons.close),
                color: Colors.grey,
                onPressed: () {
                  setState(() {
                    _audioFile = null;
                    _audioFileName = null;
                  });
                  _audioPlayer.stop();
                },
              ),
            ],
          ),
          
          const SizedBox(height: 12),
          
          // Trim button
          InkWell(
            onTap: _openWaveformEditor,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.blue.withOpacity(0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.content_cut, color: Colors.blue, size: 18),
                  const SizedBox(width: 8),
                  const Text(
                    'Trim Audio with Waveform',
                    style: TextStyle(
                      color: Colors.blue,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          
          const SizedBox(height: 12),
          
          Row(
            children: [
              const Icon(Icons.volume_up, color: Colors.white, size: 20),
              Expanded(
                child: Slider(
                  value: _audioVolume,
                  min: 0.0,
                  max: 1.0,
                  onChanged: (value) {
                    setState(() => _audioVolume = value);
                    _audioPlayer.setVolume(value);
                  },
                ),
              ),
              Text(
                '${(_audioVolume * 100).round()}%',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Row(
      children: [
        if (_mediaType == 'image')
          Expanded(
            child: _buildActionButton(
              icon: Icons.edit,
              label: 'Edit Image',
              color: Colors.blue,
              onTap: _openImageEditor,
            ),
          ),
        if (_mediaType == 'image') const SizedBox(width: 8),
        
        Expanded(
          child: _buildActionButton(
            icon: Icons.photo,
            label: 'Change Media',
            onTap: _pickMedia,
          ),
        ),
        if (_audioFile != null) ...[
          const SizedBox(width: 8),
          Expanded(
            child: _buildActionButton(
              icon: Icons.music_note,
              label: 'Change Music',
              onTap: _pickAudioFile,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: color?.withOpacity(0.2) ?? Colors.grey[800],
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color ?? Colors.white, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: color ?? Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}