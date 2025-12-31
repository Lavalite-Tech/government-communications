import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:audio_waveforms/audio_waveforms.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:any_link_preview/any_link_preview.dart';
import 'dart:io';
import 'dart:async';
import 'dart:ui';
import '../models/chat_settings_model.dart';
import '../models/sticker_model.dart';
import '../providers/chat_provider.dart';
import '../providers/auth_provider.dart';
import '../models/conversation_model.dart';
import '../models/message_model.dart';
import '../providers/chat_settings_provider.dart';
import '../services/chat_settings_service.dart';
import '../widgets/media_message_widget.dart';
import '../widgets/sticker_picker.dart';
import '../widgets/swipeable_message_widget.dart';
import 'chat_settings_screen.dart';
import 'package:intl/intl.dart';
import '../widgets/unique_status_widgets.dart';

class ChatScreen extends StatefulWidget {
  final Conversation conversation;

  const ChatScreen({super.key, required this.conversation});

  @override
  _ChatScreenState createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  late final RecorderController _recorderController;
  final FocusNode _messageFocusNode = FocusNode();

  bool _isSending = false;
  bool _isRecording = false;
  bool _showMediaOptions = false;
  bool _isRecorderInitialized = false;
  bool _settingsInitialized = false;
  bool _isOtherUserTyping = false;
  Timer? _recordingTimer;
  Timer? _messagePollingTimer;
  int _recordingDuration = 0;
  String? _recordingPath;
  bool _isPolling = false;

  // ADD THESE NEW VARIABLES:
  Timer? _onlineStatusPollingTimer;
  int _previousMessageCount = 0;
  bool _shouldAutoScroll = true;

  late AnimationController _mediaOptionsController;
  late AnimationController _recordingController;
  late Animation<double> _mediaOptionsAnimation;
  late Animation<double> _recordingAnimation;

  // NEW: Reply feature
  Message? _replyToMessage;
  bool _showReplyPreview = false;
  
  // NEW: Search feature
  bool _isSearching = false;
  TextEditingController _searchController = TextEditingController();
  List<Message> _searchResults = [];
  int _currentSearchIndex = 0;
  
  // NEW: Selection mode for forwarding/deleting
  bool _isSelectionMode = false;
  Set<String> _selectedMessageIds = {};
  
  // NEW: Message menu animations
  String? _showingMenuForMessageId;
  
  // NEW: Reaction picker
  String? _showingReactionPickerForMessageId;
  
  // NEW: Swipe to reply
  final Map<String, double> _messageSwipeOffsets = {};
  
  // NEW: Animation controllers for reply
  late AnimationController _replySlideController;
  late Animation<Offset> _replySlideAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadMessages();
    _initRecorder();
    _startMessagePolling();
    _startOnlineStatusPolling(); // ADD THIS
    _setupScrollListener();

    _mediaOptionsController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _recordingController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );

    _mediaOptionsAnimation = CurvedAnimation(
      parent: _mediaOptionsController,
      curve: Curves.easeInOut,
    );

    _recordingAnimation = CurvedAnimation(
      parent: _recordingController,
      curve: Curves.easeInOut,
    );

    // NEW: Reply animation
    _replySlideController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    
    _replySlideAnimation = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _replySlideController,
      curve: Curves.easeOut,
    ));

    // ✅ ADD THIS for debugging
  Future.delayed(Duration(seconds: 1), () async {
    final settingsProvider = Provider.of<ChatSettingsProvider>(context, listen: false);
    await settingsProvider.verifySettingsPersistence();
  });

  Future.delayed(Duration(seconds: 2), () async {
  final service = ChatSettingsService();
  await service.debugPrintAllSettings();
});
  }

  // ADD THIS METHOD - Detect if user scrolled up
  void _setupScrollListener() {
    _scrollController.addListener(() {
      if (_scrollController.hasClients) {
        final maxScroll = _scrollController.position.maxScrollExtent;
        final currentScroll = _scrollController.position.pixels;
        final isAtBottom = (maxScroll - currentScroll) < 100;
        
        if (_shouldAutoScroll != isAtBottom) {
          setState(() {
            _shouldAutoScroll = isAtBottom;
          });
        }
      }
    });
  }

  // ADD THIS METHOD - Poll online status
  void _startOnlineStatusPolling() {
    _onlineStatusPollingTimer = Timer.periodic(
      const Duration(seconds: 10),
      (timer) {
        if (mounted) {
          _checkOnlineStatus();
        }
      },
    );
    _checkOnlineStatus(); // Check immediately
  }

  // ADD THIS METHOD
  Future<void> _checkOnlineStatus() async {
    try {
      final chatProvider = Provider.of<ChatProvider>(context, listen: false);
      await chatProvider.checkUserOnlineStatus(widget.conversation.otherUser.id);
    } catch (e) {
      print('Error checking online status: $e');
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_settingsInitialized) {
      _initializeSettings();
      _settingsInitialized = true;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Refresh messages when app comes to foreground
      _refreshMessages();
    }
  }

  Future<void> _initializeSettings() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final settingsProvider = Provider.of<ChatSettingsProvider>(context, listen: false);
    final userId = authProvider.user?['id']?.toString();
    
    if (userId != null && !settingsProvider.isInitialized) {
      await settingsProvider.initialize(userId);
      print('Chat settings initialized for user: $userId');
    }
  }

  void _startMessagePolling() {
    _messagePollingTimer = Timer.periodic(Duration(seconds: 3), (timer) {
      if (!_isPolling && mounted) {
        _isPolling = true;
        _refreshMessages().then((_) {
          _isPolling = false;
        });
      }
    });
  }

  Future<void> _refreshMessages() async {
    try {
      final chatProvider = Provider.of<ChatProvider>(context, listen: false);
      final currentMessageCount = chatProvider.messages.length;
      
      await chatProvider.loadMessages(widget.conversation.id);
      
      final newMessageCount = chatProvider.messages.length;
      
      // Check if new messages arrived
      if (newMessageCount > _previousMessageCount && 
          newMessageCount > currentMessageCount &&
          _shouldAutoScroll) {
        print('📨 New message detected - auto scrolling');
        await Future.delayed(Duration(milliseconds: 150));
        _scrollToBottom();
      }
      
      _previousMessageCount = newMessageCount;
    } catch (e) {
      print('Error refreshing messages: $e');
    }
  }

  Future<void> _initRecorder() async {
    try {
      _recorderController = RecorderController()
        ..androidEncoder = AndroidEncoder.aac
        ..androidOutputFormat = AndroidOutputFormat.mpeg4
        ..iosEncoder = IosEncoder.kAudioFormatMPEG4AAC
        ..sampleRate = 44100;
      
      setState(() {
        _isRecorderInitialized = true;
      });
    } catch (e) {
      print('Failed to initialize recorder: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to initialize voice recorder: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _messageFocusNode.dispose();
    _mediaOptionsController.dispose();
    _recordingController.dispose();
    _recordingTimer?.cancel();
    _messagePollingTimer?.cancel();
    _onlineStatusPollingTimer?.cancel(); // ADD THIS
    WidgetsBinding.instance.removeObserver(this);
    if (_isRecorderInitialized) {
      _recorderController.dispose();
    }
    _replySlideController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  ImageProvider _getProfileImage(String? profileImage) {
    if (profileImage == null || profileImage.isEmpty) {
      return const NetworkImage('https://lavalite.co.za/workspace/index.php/apps/files_sharing/publicpreview/AoHJkoqYrbC4zQX?file=/&fileId=782&x=1440&y=900&a=true&etag=139a02e8121d8a04c128988378a3f91a');
    }

    if (profileImage.startsWith('http')) {
      return NetworkImage(profileImage);
    }

    if (!profileImage.startsWith('http') && !profileImage.contains('unsplash')) {
      return NetworkImage('https://mash.lethuhambo.co.za/storage/$profileImage');
    }

    return const NetworkImage('https://lavalite.co.za/workspace/index.php/apps/files_sharing/publicpreview/AoHJkoqYrbC4zQX?file=/&fileId=782&x=1440&y=900&a=true&etag=139a02e8121d8a04c128988378a3f91a');
  }

  Future<void> _loadMessages() async {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    try {
      await chatProvider.loadMessages(widget.conversation.id);
      _previousMessageCount = chatProvider.messages.length;
      await Future.delayed(Duration(milliseconds: 200));
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load messages: $e')),
        );
      }
    }
  }

  void _scrollToBottom() {
    if (!mounted) return;
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients && mounted) {
        try {
          Future.delayed(Duration(milliseconds: 100), () {
            if (_scrollController.hasClients && mounted) {
              _scrollController.animateTo(
                _scrollController.position.maxScrollExtent,
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOut,
              );
            }
          });
        } catch (e) {
          print('Error scrolling: $e');
        }
      }
    });
  }

  

  Future<void> _sendMediaMessage(File file, MediaType mediaType) async {
    setState(() {
      _isSending = true;
      _showMediaOptions = false;
    });
    _mediaOptionsController.reverse();

    try {
      final chatProvider = Provider.of<ChatProvider>(context, listen: false);
      await chatProvider.sendMediaMessage(
        conversationId: widget.conversation.id,
        mediaFile: file,
        mediaType: mediaType,
      );
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send media: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  // NEW: Reply methods
  void _setReplyMessage(Message message) {
    setState(() {
      _replyToMessage = message;
      _showReplyPreview = true;
    });
    _replySlideController.forward();
    _messageFocusNode.requestFocus();
  }
  
  void _cancelReply() {
    _replySlideController.reverse().then((_) {
      setState(() {
        _replyToMessage = null;
        _showReplyPreview = false;
      });
    });
  }
  
  // NEW: Modified send message to handle replies
  Future<void> _sendMessage() async {
  if (_messageController.text.trim().isEmpty) return;

  final message = _messageController.text.trim();
  final replyToId = _replyToMessage?.id;
  
  _messageController.clear();
  // DON'T cancel reply here - do it after successful send

  setState(() {
    _isSending = true;
    _showMediaOptions = false;
  });
  _mediaOptionsController.reverse();

  try {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    
    if (replyToId != null) {
      await chatProvider.sendReplyMessage(
        widget.conversation.id,
        message,
        replyToId,
      );
    } else {
      await chatProvider.sendMessage(widget.conversation.id, message);
    }
    
    // ✅ NOW cancel reply after successful send
    _cancelReply();
    
    await Future.delayed(Duration(milliseconds: 150));
    _scrollToBottom();
  } catch (e) {
    print('Error in _sendMessage: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to send message: $e')),
      );
    }
  } finally {
    if (mounted) {
      setState(() {
        _isSending = false;
      });
    }
  }
}
  
  // NEW: Scroll to specific message
  void _scrollToMessage(String messageId) {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    final messageIndex = chatProvider.messages.indexWhere((m) => m.id == messageId);
    
    if (messageIndex != -1) {
      // Calculate approximate position
      final itemHeight = 80.0; // Approximate message height
      final targetPosition = messageIndex * itemHeight;
      
      _scrollController.animateTo(
        targetPosition,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
      
      // Highlight the message briefly
      setState(() {
        _showingMenuForMessageId = messageId;
      });
      
      Future.delayed(Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _showingMenuForMessageId = null;
          });
        }
      });
    }
  }
  
  // NEW: Toggle selection mode
  void _toggleSelectionMode() {
    setState(() {
      _isSelectionMode = !_isSelectionMode;
      if (!_isSelectionMode) {
        _selectedMessageIds.clear();
      }
    });
  }
  
  // NEW: Toggle message selection
  void _toggleMessageSelection(String messageId) {
    setState(() {
      if (_selectedMessageIds.contains(messageId)) {
        _selectedMessageIds.remove(messageId);
        if (_selectedMessageIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedMessageIds.add(messageId);
      }
    });
  }
  
  // NEW: Search methods
  void _toggleSearch() {
    setState(() {
      _isSearching = !_isSearching;
      if (!_isSearching) {
        _searchController.clear();
        _searchResults.clear();
        _currentSearchIndex = 0;
      }
    });
  }
  
  Future<void> _performSearch(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults.clear();
        _currentSearchIndex = 0;
      });
      return;
    }
    
    try {
      final chatProvider = Provider.of<ChatProvider>(context, listen: false);
      final results = await chatProvider.searchMessages(
        widget.conversation.id,
        query,
      );
      
      setState(() {
        _searchResults = results;
        _currentSearchIndex = 0;
      });
      
      if (results.isNotEmpty) {
        _scrollToMessage(results[0].id);
      }
    } catch (e) {
      print('Search error: $e');
    }
  }
  
  void _navigateSearchResults(bool forward) {
    if (_searchResults.isEmpty) return;
    
    setState(() {
      if (forward) {
        _currentSearchIndex = (_currentSearchIndex + 1) % _searchResults.length;
      } else {
        _currentSearchIndex = (_currentSearchIndex - 1 + _searchResults.length) % _searchResults.length;
      }
    });
    
    _scrollToMessage(_searchResults[_currentSearchIndex].id);
  }

  void _toggleMediaOptions() {
    setState(() {
      _showMediaOptions = !_showMediaOptions;
    });

    if (_showMediaOptions) {
      _mediaOptionsController.forward();
    } else {
      _mediaOptionsController.reverse();
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );

      if (image != null) {
        await _sendMediaMessage(File(image.path), MediaType.image);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick image: $e')),
        );
      }
    }
  }

  Future<void> _pickVideo() async {
    try {
      final XFile? video = await _imagePicker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 5),
      );

      if (video != null) {
        await _sendMediaMessage(File(video.path), MediaType.video);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick video: $e')),
        );
      }
    }
  }

  Future<void> _pickAudio() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.audio,
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        await _sendMediaMessage(
            File(result.files.single.path!), MediaType.audio);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick audio: $e')),
        );
      }
    }
  }

  Future<void> _pickDocument() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'pdf',
          'doc',
          'docx',
          'txt',
          'xlsx',
          'ppt',
          'pptx'
        ],
        allowMultiple: false,
      );

      if (result != null && result.files.single.path != null) {
        await _sendMediaMessage(
            File(result.files.single.path!), MediaType.document);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick document: $e')),
        );
      }
    }
  }

  Future<void> _stopRecording() async {
    try {
      _recordingTimer?.cancel();
      _recordingController.stop();

      final path = await _recorderController.stop();

      setState(() {
        _isRecording = false;
      });

      if (path != null && _recordingDuration >= 1) {
        setState(() {
          _isSending = true;
        });

        try {
          final chatProvider = Provider.of<ChatProvider>(context, listen: false);
          await chatProvider.sendVoiceNote(
            conversationId: widget.conversation.id,
            voiceFile: File(path),
            duration: _recordingDuration,
          );
          _scrollToBottom();
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Failed to send voice note: $e')),
            );
          }
        } finally {
          setState(() {
            _isSending = false;
          });
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Recording too short. Minimum 1 second required.')),
          );
        }
      }

      if (_recordingPath != null && path == null) {
        try {
          await File(_recordingPath!).delete();
        } catch (_) {}
      }
    } catch (e) {
      setState(() {
        _isRecording = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to stop recording: $e')),
        );
      }
    }
  }

  Future<void> _startRecording() async {
    if (!_isRecorderInitialized) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Voice recorder not initialized. Please try again.'),
          ),
        );
      }
      return;
    }

    try {
      PermissionStatus status = await Permission.microphone.status;
      
      if (!status.isGranted) {
        status = await Permission.microphone.request();
        
        if (!status.isGranted) {
          if (status.isPermanentlyDenied) {
            if (mounted) {
              await showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Permission Required'),
                  content: const Text(
                    'Microphone permission is permanently denied. '
                    'Please enable it in app settings.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        openAppSettings();
                      },
                      child: const Text('Open Settings'),
                    ),
                  ],
                ),
              );
            }
          } else {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Microphone permission is required'),
                ),
              );
            }
          }
          return;
        }
      }

      await _proceedWithRecording();
    } catch (e) {
      print('Error handling microphone permission: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to access microphone: $e')),
        );
      }
    }
  }

  Future<void> _proceedWithRecording() async {
    try {
      final tempDir = Directory.systemTemp;
      _recordingPath =
          '${tempDir.path}/voice_note_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _recorderController.record(path: _recordingPath!);

      setState(() {
        _isRecording = true;
        _recordingDuration = 0;
        _showMediaOptions = false;
      });

      _mediaOptionsController.reverse();
      _recordingController.repeat();

      _recordingTimer =
          Timer.periodic(const Duration(seconds: 1), (timer) async {
        setState(() {
          _recordingDuration++;
        });

        if (_recordingDuration >= 300) {
          await _stopRecording();
        }
      });
    } catch (e) {
      print('Error starting recording: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to start recording: $e')),
        );
      }
    }
  }

  void _cancelRecording() async {
    try {
      _recordingTimer?.cancel();
      _recordingController.stop();
      
      final path = await _recorderController.stop();

      setState(() {
        _isRecording = false;
      });

      if (path != null) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
      if (_recordingPath != null) {
        try {
          await File(_recordingPath!).delete();
        } catch (_) {}
      }
    } catch (e) {
      print('Error canceling recording: $e');
    }
  }

  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
        date1.month == date2.month &&
        date1.day == date2.day;
  }

  String _formatDateSeparator(DateTime date) {
    final now = DateTime.now();
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    
    if (_isSameDay(date, now)) {
      return 'Today';
    } else if (_isSameDay(date, yesterday)) {
      return 'Yesterday';
    } else {
      return DateFormat('MMMM d, yyyy').format(date);
    }
  }

  void _showComingSoonDialog(String feature) {
    showDialog(
      context: context,
      builder: (context) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
        child: AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(
                feature == 'Video' ? Icons.videocam_rounded : Icons.call,
                color: Theme.of(context).primaryColor,
              ),
              const SizedBox(width: 8),
              Text('$feature Call'),
            ],
          ),
          content: Text('$feature call feature coming soon!'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      ),
    );
  }

  // Helper function to extract URLs from text
  List<String> _extractUrls(String text) {
    try {
      final urlRegex = RegExp(
        r'((https?:\/\/[^\s]+)|(www\.[^\s]+))',
        caseSensitive: false,
      );
      final matches = urlRegex.allMatches(text);
      final urls = matches.map((match) => match.group(0)!).toList();
      
      // Remove duplicates and filter out invalid URLs
      return urls.toSet().where((url) => url.length > 5).toList();
    } catch (e) {
      // Return empty list if there's any error
      return <String>[];
    }
  }

  // Function to handle link clicks
  Future<void> _launchUrl(String url) async {
    try {
      String formattedUrl = url;
      if (url.startsWith('www.')) {
        formattedUrl = 'https://$url';
      } else if (!url.startsWith('http://') && !url.startsWith('https://')) {
        formattedUrl = 'https://$url';
      }
      
      final uri = Uri.parse(formattedUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not launch $formattedUrl')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Invalid URL: $url')),
      );
    }
  }

  // Function to copy text to clipboard
  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Text copied to clipboard')),
    );
  }

  // Replace your entire build method with this:

@override
Widget build(BuildContext context) {
  final theme = Theme.of(context);
  final isDark = theme.brightness == Brightness.dark;
  final authProvider = Provider.of<AuthProvider>(context);
  final currentUserId = authProvider.user?['id']?.toString();
  final settingsProvider = Provider.of<ChatSettingsProvider>(context);
  final chatSettings = settingsProvider.currentSettings;
  final chatProvider = Provider.of<ChatProvider>(context);

  return Scaffold(
    extendBodyBehindAppBar: true,
    resizeToAvoidBottomInset: true,
    // ✅ REPLACE THE ENTIRE AppBar WITH THIS LINE:
    appBar: buildEnhancedAppBar(isDark, chatProvider),
    body: Stack(
      children: [
        // Background - Custom image or gradient (covers entire screen)
        if (chatSettings.useCustomBackground && 
            chatSettings.backgroundImagePath != null &&
            chatSettings.backgroundImagePath!.isNotEmpty)
          Stack(
            children: [
              Positioned.fill(
                child: chatSettings.backgroundImagePath!.startsWith('assets/')
                  // Asset background
                  ? Image.asset(
                      chatSettings.backgroundImagePath!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        print('Error loading asset background: $error');
                        return Container(
                          decoration: BoxDecoration(
                            gradient: isDark
                                ? const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFF0A0A0A),
                                      Color(0xFF1A1A2E),
                                      Color(0xFF16213E),
                                    ],
                                  )
                                : const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFFF8FAFC),
                                      Color(0xFFE2E8F0),
                                      Color(0xFFCBD5E1),
                                    ],
                                  ),
                          ),
                        );
                      },
                    )
                  // File background
                  : Image.file(
                      File(chatSettings.backgroundImagePath!),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        print('Error loading file background: $error');
                        return Container(
                          decoration: BoxDecoration(
                            gradient: isDark
                                ? const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFF0A0A0A),
                                      Color(0xFF1A1A2E),
                                      Color(0xFF16213E),
                                    ],
                                  )
                                : const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFFF8FAFC),
                                      Color(0xFFE2E8F0),
                                      Color(0xFFCBD5E1),
                                    ],
                                  ),
                          ),
                        );
                      },
                    ),
              ),
              Positioned.fill(
                child: Container(
                  color: Colors.black.withOpacity(chatSettings.backgroundOpacity),
                ),
              ),
            ],
          )
        else
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: isDark
                    ? const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF0A0A0A),
                          Color(0xFF1A1A2E),
                          Color(0xFF16213E),
                        ],
                      )
                    : const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFFF8FAFC),
                          Color(0xFFE2E8F0),
                          Color(0xFFCBD5E1),
                        ],
                      ),
              ),
            ),
          ),
        
        Column(
          children: [
            // Add top padding for AppBar
            SizedBox(height: MediaQuery.of(context).padding.top + kToolbarHeight),
            
            Expanded(
              child: Consumer<ChatProvider>(
                builder: (context, chatProvider, child) {
                  if (chatProvider.isLoading && chatProvider.messages.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (chatProvider.messages.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 64,
                            color: Colors.white.withOpacity(0.5),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No messages yet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withOpacity(0.8),
                              shadows: const [
                                Shadow(
                                  color: Colors.black54,
                                  offset: Offset(0, 1),
                                  blurRadius: 3,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Start the conversation!',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.white.withOpacity(0.7),
                              shadows: const [
                                Shadow(
                                  color: Colors.black54,
                                  offset: Offset(0, 1),
                                  blurRadius: 3,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.only(
                      left: 8,
                      right: 8,
                      top: 8,
                      bottom: 8,
                    ),
                    itemCount: chatProvider.messages.length,
                    itemBuilder: (context, index) {
                      final message = chatProvider.messages[index];
                      final isMe = message.senderId == currentUserId;
                      
                      bool showDateSeparator = false;
                      if (index == 0) {
                        showDateSeparator = true;
                      } else {
                        final previousMessage = chatProvider.messages[index - 1];
                        if (!_isSameDay(message.createdAt, previousMessage.createdAt)) {
                          showDateSeparator = true;
                        }
                      }

                      return Column(
                        children: [
                          if (showDateSeparator)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.3),
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      _formatDateSeparator(message.createdAt),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black54,
                                            offset: Offset(0, 1),
                                            blurRadius: 3,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (message.hasMedia)
                            MediaMessageWidget(
                              message: message,
                              isMe: isMe,
                            )
                          else if (message.hasSticker)
                            _buildStickerMessage(
                              message,
                              isMe,
                              isMe ? chatSettings.senderBubbleColor : chatSettings.receiverBubbleColor,
                              isMe ? chatSettings.senderTextColor : chatSettings.receiverTextColor,
                            )
                          else
                            _buildTextMessageBubble(
                              message,
                              isMe,
                              isDark,
                              chatSettings,
                            ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            if (_isRecording) _buildRecordingIndicator(isDark),
            if (_showMediaOptions) _buildMediaOptions(isDark),
            _buildMessageInput(isDark),
          ],
        ),
      ],
    ),
  );
}

  Widget _buildTextMessageBubble(
  Message message,
  bool isMe,
  bool isDark,
  ChatSettings settings,
) {
  final authProvider = Provider.of<AuthProvider>(context, listen: false);
  final currentUserId = authProvider.user?['id']?.toString();
  
  final bubbleColor = isMe 
      ? settings.senderBubbleColor 
      : settings.receiverBubbleColor;
  final textColor = isMe 
      ? settings.senderTextColor 
      : settings.receiverTextColor;

  if (message.hasSticker) {
    return _buildStickerMessage(message, isMe, bubbleColor, textColor);
  }

  final messageText = message.message ?? '';
  final urls = _extractUrls(messageText);
  final isHighlighted = _showingMenuForMessageId == message.id;
  final isSelected = _selectedMessageIds.contains(message.id);

  return SwipeableMessageWidget(
    isMe: isMe,
    onSwipeComplete: () => _setReplyMessage(message),
    onLongPress: () => _showMessageOptionsBottomSheet(message, isMe),
    child: GestureDetector(
      onTap: _isSelectionMode 
          ? () => _toggleMessageSelection(message.id)
          : null,
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75,
          ),
          child: Column(
            crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              // ✅ ADD: Pinned indicator ABOVE message
              if (message.isPinned)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.push_pin,
                        size: 14,
                        color: Colors.amber,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Pinned',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.amber,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),

              // Link previews
              ...urls.map((url) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildLinkPreview(url, bubbleColor, textColor),
              )).toList(),

              // Message bubble
              AnimatedContainer(
                duration: Duration(milliseconds: 300),
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: _getBubbleRadius(settings.bubbleStyle, isMe),
                  border: isHighlighted 
                      ? Border.all(color: Colors.yellow, width: 2)
                      : isSelected
                          ? Border.all(color: Colors.blue, width: 2)
                          : message.isPinned
                              ? Border.all(color: Colors.amber, width: 1.5) // ✅ ADD: Pin border
                              : null,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: bubbleColor,
                    borderRadius: _getBubbleRadius(settings.bubbleStyle, isMe),
                    boxShadow: [
                      BoxShadow(
                        color: bubbleColor.withOpacity(0.3),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Reply preview
                      if (message.replyToMessage != null)
                        GestureDetector(
                          onTap: () => _scrollToMessage(message.replyToMessage!.id),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                              border: Border(
                                left: BorderSide(
                                  color: textColor,
                                  width: 3,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  message.replyToMessage!.senderId == currentUserId
                                      ? 'You'
                                      : widget.conversation.otherUser.name,
                                  style: TextStyle(
                                    color: textColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                SizedBox(height: 4),
                                Text(
                                  message.replyToMessage!.message ?? 'Media',
                                  style: TextStyle(
                                    color: textColor.withOpacity(0.7),
                                    fontSize: 13,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Forward indicator
                      if (message.isForwarded)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.forward,
                                size: 14,
                                color: textColor.withOpacity(0.7),
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Forwarded',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontStyle: FontStyle.italic,
                                  color: textColor.withOpacity(0.7),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Message text
                      _buildMessageWithLinks(
                        messageText,
                        textColor,
                        settings.fontSize,
                        settings.fontFamily,
                      ),
                      
                      const SizedBox(height: 4),
                      
                      // Time and status
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _formatTime(message.createdAt),
                            style: TextStyle(
                              fontSize: 11,
                              color: textColor.withOpacity(0.7),
                            ),
                          ),
                          if (isMe) ...[
                            const SizedBox(width: 4),
                            AnimatedMessageStatus(
                              status: getMessageStatus(
                                true,
                                message.deliveredAt,
                                message.readAt,
                              ),
                              size: 14,
                              color: textColor.withOpacity(0.7),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              // Reactions
              if (message.reactions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: _buildReactionsRow(message),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

AppBar buildEnhancedAppBar(bool isDark, ChatProvider chatProvider) {
  return AppBar(
    backgroundColor: Colors.transparent,
    elevation: 0,
    flexibleSpace: ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: (isDark ? Colors.black : Colors.white).withOpacity(0.3),
          ),
        ),
      ),
    ),
    foregroundColor: Colors.white,
    leading: _isSearching || _isSelectionMode
        ? IconButton(
            icon: Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () {
              if (_isSearching) {
                _toggleSearch();
              } else if (_isSelectionMode) {
                _toggleSelectionMode();
              }
            },
          )
        : null,
    title: _isSearching
        ? _buildSearchBar()
        : _isSelectionMode
            ? Text(
                '${_selectedMessageIds.length} selected',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              )
            : Row(
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundImage: _getProfileImage(
                          widget.conversation.otherUser.profileImage,
                        ),
                        onBackgroundImageError: (_, __) => const Icon(Icons.person),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: PulseOnlineIndicator(
                          isOnline: chatProvider.isUserOnline(
                            widget.conversation.otherUser.id,
                          ),
                          size: 10,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.conversation.otherUser.name}${widget.conversation.otherUser.surname?.isNotEmpty == true ? ' ${widget.conversation.otherUser.surname}' : ''}',
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            shadows: [
                              Shadow(
                                color: Colors.black54,
                                offset: Offset(0, 1),
                                blurRadius: 3,
                              ),
                            ],
                          ),
                        ),
                        if (_isOtherUserTyping)
                          const FloatingDotsTypingIndicator(
                            color: Colors.white,
                            size: 6,
                          )
                        else
                          Text(
                            chatProvider.isUserOnline(widget.conversation.otherUser.id)
                                ? 'Online'
                                : widget.conversation.getLastSeenText(),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.white.withOpacity(0.9),
                              fontWeight: FontWeight.w400,
                              shadows: const [
                                Shadow(
                                  color: Colors.black54,
                                  offset: Offset(0, 1),
                                  blurRadius: 3,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
    actions: _buildAppBarActions(chatProvider),
  );
}

List<Widget> _buildAppBarActions(ChatProvider chatProvider) {
  if (_isSearching) {
    return [
      // Search navigation buttons
      if (_searchResults.isNotEmpty) ...[
        Text(
          '${_currentSearchIndex + 1}/${_searchResults.length}',
          style: TextStyle(color: Colors.white, fontSize: 12),
        ),
        IconButton(
          icon: Icon(Icons.keyboard_arrow_up, color: Colors.white),
          onPressed: () => _navigateSearchResults(false),
        ),
        IconButton(
          icon: Icon(Icons.keyboard_arrow_down, color: Colors.white),
          onPressed: () => _navigateSearchResults(true),
        ),
      ],
    ];
  }

  if (_isSelectionMode) {
    return [
      IconButton(
        icon: Icon(Icons.select_all, color: Colors.white),
        onPressed: () {
          setState(() {
            final allMessageIds = chatProvider.messages.map((m) => m.id).toSet();
            if (_selectedMessageIds.length == allMessageIds.length) {
              _selectedMessageIds.clear();
            } else {
              _selectedMessageIds = allMessageIds;
            }
          });
        },
        tooltip: 'Select All',
      ),
    ];
  }

  // Normal mode actions
  return [
    IconButton(
      icon: const Icon(
        Icons.search,
        color: Colors.white,
        shadows: [
          Shadow(
            color: Colors.black54,
            offset: Offset(0, 1),
            blurRadius: 3,
          ),
        ],
      ),
      onPressed: _toggleSearch,
      tooltip: 'Search Messages',
    ),
    IconButton(
      icon: const Icon(
        Icons.videocam_rounded,
        color: Colors.white,
        shadows: [
          Shadow(
            color: Colors.black54,
            offset: Offset(0, 1),
            blurRadius: 3,
          ),
        ],
      ),
      onPressed: () => _showComingSoonDialog('Video'),
      tooltip: 'Video Call',
    ),
    IconButton(
      icon: const Icon(
        Icons.call,
        color: Colors.white,
        shadows: [
          Shadow(
            color: Colors.black54,
            offset: Offset(0, 1),
            blurRadius: 3,
          ),
        ],
      ),
      onPressed: () => _showComingSoonDialog('Voice'),
      tooltip: 'Voice Call',
    ),
    PopupMenuButton<String>(
      icon: Icon(Icons.more_vert, color: Colors.white),
      onSelected: (value) {
        switch (value) {
          case 'settings':
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ChatSettingsScreen(),
              ),
            );
            break;
          case 'clear':
            _showClearChatConfirmation();
            break;
          case 'export':
            _showExportChatDialog();
            break;
          case 'mute':
            _showMuteOptions();
            break;
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'settings',
          child: Row(
            children: [
              Icon(Icons.settings, size: 20),
              SizedBox(width: 12),
              Text('Chat Settings'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'mute',
          child: Row(
            children: [
              Icon(Icons.notifications_off, size: 20),
              SizedBox(width: 12),
              Text('Mute Notifications'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'export',
          child: Row(
            children: [
              Icon(Icons.download, size: 20),
              SizedBox(width: 12),
              Text('Export Chat'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'clear',
          child: Row(
            children: [
              Icon(Icons.delete_sweep, size: 20, color: Colors.red),
              SizedBox(width: 12),
              Text('Clear Chat', style: TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ],
    ),
  ];
}

// Search Bar Widget
Widget _buildSearchBar() {
  return Container(
    height: 40,
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(0.2),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(
        color: Colors.white.withOpacity(0.3),
      ),
    ),
    child: TextField(
      controller: _searchController,
      autofocus: true,
      style: TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: 'Search messages...',
        hintStyle: TextStyle(color: Colors.white.withOpacity(0.6)),
        border: InputBorder.none,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        suffixIcon: _searchController.text.isNotEmpty
            ? IconButton(
                icon: Icon(Icons.clear, color: Colors.white, size: 20),
                onPressed: () {
                  _searchController.clear();
                  _performSearch('');
                },
              )
            : null,
      ),
      onChanged: (value) {
        _performSearch(value);
      },
    ),
  );
}

// Clear chat confirmation
void _showClearChatConfirmation() {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Clear Chat'),
      content: Text('Are you sure you want to clear all messages in this chat?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Clear chat feature coming soon!')),
            );
          },
          child: Text('Clear', style: TextStyle(color: Colors.red)),
        ),
      ],
    ),
  );
}

// Export chat dialog
void _showExportChatDialog() {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Export Chat'),
      content: Text('Export chat history as a PDF or text file?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Exporting as PDF...')),
            );
          },
          child: Text('PDF'),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Exporting as Text...')),
            );
          },
          child: Text('Text'),
        ),
      ],
    ),
  );
}

// Mute options
void _showMuteOptions() {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) => ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.85),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Mute Notifications',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              ListTile(
                title: Text('8 hours', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Muted for 8 hours')),
                  );
                },
              ),
              ListTile(
                title: Text('1 week', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Muted for 1 week')),
                  );
                },
              ),
              ListTile(
                title: Text('Always', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Muted permanently')),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// Reactions row widget
Widget _buildReactionsRow(Message message) {
  final groupedReactions = <String, List<MessageReaction>>{};
  
  for (var reaction in message.reactions) {
    groupedReactions.putIfAbsent(reaction.emoji, () => []).add(reaction);
  }

  return Wrap(
    spacing: 4,
    children: groupedReactions.entries.map((entry) {
      final emoji = entry.key;
      final reactions = entry.value;
      final currentUserId = Provider.of<AuthProvider>(context, listen: false)
          .user?['id']?.toString();
      final hasUserReacted = reactions.any((r) => r.userId == currentUserId);

      return GestureDetector(
        onTap: () => _handleReactionTap(message.id, emoji, reactions),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: hasUserReacted 
                ? Colors.blue.withOpacity(0.3)
                : Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: hasUserReacted 
                  ? Colors.blue 
                  : Colors.white.withOpacity(0.3),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: TextStyle(fontSize: 14)),
              if (reactions.length > 1) ...[
                SizedBox(width: 4),
                Text(
                  reactions.length.toString(),
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }).toList(),
  );
}

// Handle reaction tap
Future<void> _handleReactionTap(
  String messageId,
  String emoji,
  List<MessageReaction> reactions,
) async {
  final currentUserId = Provider.of<AuthProvider>(context, listen: false)
      .user?['id']?.toString();
  
  final userReaction = reactions.firstWhere(
    (r) => r.userId == currentUserId,
    orElse: () => MessageReaction(
      id: '',
      userId: '',
      emoji: '',
      createdAt: DateTime.now(),
    ),
  );

  try {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    
    if (userReaction.id.isNotEmpty) {
      // Remove reaction
      await chatProvider.removeReaction(messageId, userReaction.id);
    } else {
      // Add reaction
      await chatProvider.addReaction(messageId, emoji);
    }
    
    await _refreshMessages();
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed to update reaction: $e')),
    );
  }
}

Widget _buildStickerMessage(
  Message message,
  bool isMe,
  Color bubbleColor,
  Color textColor,
) {
  print('🎨 Building sticker message');
  print('   Sticker: ${message.sticker?.name}');
  print('   Type: ${message.sticker?.fileType}');
  print('   URL: ${message.sticker?.fileUrl}');
  
  if (message.sticker == null) {
    return Text('Sticker not found', style: TextStyle(color: Colors.red));
  }
  
  return Align(
    alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.5,
      ),
      child: Column(
        crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          // Sticker container with TRANSPARENT background
          Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(
              color: Colors.transparent, // TRANSPARENT INSTEAD OF WHITE
              borderRadius: BorderRadius.circular(16),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: _buildStickerWidget(message.sticker!),
            ),
          ),
          const SizedBox(height: 4),
          // Timestamp with semi-transparent background
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.3),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _formatTime(message.createdAt),
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  AnimatedMessageStatus(
                    status: getMessageStatus(
                      true,
                      message.deliveredAt,
                      message.readAt,
                    ),
                    size: 14,
                    color: Colors.white.withOpacity(0.9),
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

Widget _buildStickerWidget(Sticker sticker) {
    // GIF Stickers
    if (sticker.isGif) {
      return Image.network(
        sticker.fileUrl,
        fit: BoxFit.contain,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Center(
            child: CircularProgressIndicator(
              color: Colors.white.withOpacity(0.5),
              value: loadingProgress.expectedTotalBytes != null
                  ? loadingProgress.cumulativeBytesLoaded /
                      loadingProgress.expectedTotalBytes!
                  : null,
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          print('❌ Error loading GIF: $error');
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error, color: Colors.red.withOpacity(0.5), size: 32),
                SizedBox(height: 4),
                Text(
                  'Failed to load',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.white.withOpacity(0.5),
                  ),
                ),
              ],
            ),
          );
        },
      );
    }
    
    // Lottie JSON Stickers - FIX: Add frameRate parameter
    if (sticker.isLottie) {
      return Lottie.network(
        sticker.fileUrl,
        fit: BoxFit.contain,
        animate: true,
        repeat: true,
        frameRate: FrameRate.max, // ADD THIS - Play at maximum speed
        options: LottieOptions(enableMergePaths: true), // ADD THIS - Optimize
        errorBuilder: (context, error, stackTrace) {
          print('❌ Lottie error: $error');
          return _buildStickerFallback(sticker);
        },
        frameBuilder: (context, child, composition) {
          if (composition == null) {
            return Center(
              child: CircularProgressIndicator(color: Colors.white.withOpacity(0.5)),
            );
          }
          return child;
        },
      );
    }
    
    // Fallback
    return _buildStickerFallback(sticker);
  }

Widget _buildStickerFallback(Sticker sticker) {
  if (sticker.thumbnailUrl != null && sticker.thumbnailUrl!.isNotEmpty) {
    return Image.network(
      sticker.thumbnailUrl!,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return Center(
          child: Icon(
            Icons.emoji_emotions,
            size: 48,
            color: Colors.white.withOpacity(0.5),
          ),
        );
      },
    );
  }

  return Center(
    child: Icon(
      Icons.emoji_emotions,
      size: 48,
      color: Colors.white.withOpacity(0.5),
    ),
  );
}

  Widget _buildLinkPreview(String url, Color backgroundColor, Color textColor) {
  // Ensure the URL has proper protocol
  String formattedUrl = url;
  if (url.startsWith('www.')) {
    formattedUrl = 'https://$url';
  } else if (!url.startsWith('http://') && !url.startsWith('https://')) {
    formattedUrl = 'https://$url';
  }
  
  return Container(
    decoration: BoxDecoration(
      color: backgroundColor.withOpacity(0.9),
      borderRadius: BorderRadius.circular(12),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.1),
          blurRadius: 4,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    // Add fixed height to prevent layout shifts
    constraints: BoxConstraints(
      maxWidth: MediaQuery.of(context).size.width * 0.75,
      minHeight: 80,
    ),
    child: AnyLinkPreview(
      link: formattedUrl,
      displayDirection: UIDirection.uiDirectionHorizontal,
      showMultimedia: true,
      bodyMaxLines: 2,
      bodyTextOverflow: TextOverflow.ellipsis,
      cache: const Duration(hours: 1), // Cache previews for 1 hour
      titleStyle: TextStyle(
        color: textColor,
        fontWeight: FontWeight.bold,
        fontSize: 14,
      ),
      bodyStyle: TextStyle(
        color: textColor.withOpacity(0.8),
        fontSize: 12,
      ),
      errorWidget: Container(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.link, color: textColor, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Website Link',
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: () => _launchUrl(url),
                    child: Text(
                      url,
                      style: TextStyle(
                        color: textColor.withOpacity(0.8),
                        fontSize: 12,
                        decoration: TextDecoration.underline,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      placeholderWidget: Container(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: textColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.link, color: textColor, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 120,
                    height: 14,
                    decoration: BoxDecoration(
                      color: textColor.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 180,
                    height: 12,
                    decoration: BoxDecoration(
                      color: textColor.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

  Widget _buildMessageWithLinks(
    String text, 
    Color textColor, 
    double fontSize, 
    String fontFamily,
  ) {
    final urlRegex = RegExp(
      r'((https?:\/\/)|(www\.))[^\s]+',
      caseSensitive: false,
    );
    
    final matches = urlRegex.allMatches(text);
    if (matches.isEmpty) {
      return Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: fontSize,
          fontFamily: fontFamily,
        ),
      );
    }

    final textSpans = <TextSpan>[];
    int currentStart = 0;

    for (final match in matches) {
      // Add text before the URL
      if (match.start > currentStart) {
        textSpans.add(
          TextSpan(
            text: text.substring(currentStart, match.start),
            style: TextStyle(
              color: textColor,
              fontSize: fontSize,
              fontFamily: fontFamily,
            ),
          ),
        );
      }

      // Add the URL as a clickable span
      final url = match.group(0)!;
      textSpans.add(
        TextSpan(
          text: url,
          style: TextStyle(
            color: textColor,
            fontSize: fontSize,
            fontFamily: fontFamily,
            decoration: TextDecoration.underline,
            fontWeight: FontWeight.w500,
          ),
          recognizer: TapGestureRecognizer()
            ..onTap = () => _launchUrl(url),
        ),
      );

      currentStart = match.end;
    }

    // Add remaining text after the last URL
    if (currentStart < text.length) {
      textSpans.add(
        TextSpan(
          text: text.substring(currentStart),
          style: TextStyle(
            color: textColor,
            fontSize: fontSize,
            fontFamily: fontFamily,
          ),
        ),
      );
    }

    return RichText(
      text: TextSpan(children: textSpans),
    );
  }

  void _showMessageOptionsBottomSheet(Message message, bool isMe) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) => ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.85),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withOpacity(0.2),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Reactions quick picker
              Container(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildQuickReaction('❤️', message.id),
                    _buildQuickReaction('👍', message.id),
                    _buildQuickReaction('😂', message.id),
                    _buildQuickReaction('😮', message.id),
                    _buildQuickReaction('😢', message.id),
                    _buildQuickReaction('🙏', message.id),
                    IconButton(
                      icon: Icon(Icons.add_circle_outline, color: Colors.white),
                      onPressed: () {
                        Navigator.pop(context);
                        _showFullReactionPicker(message.id);
                      },
                    ),
                  ],
                ),
              ),
              
              Divider(color: Colors.white.withOpacity(0.2), height: 1),

              // Reply option
              ListTile(
                leading: Icon(Icons.reply_rounded, color: Colors.white),
                title: Text('Reply', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  _setReplyMessage(message);
                },
              ),

              // Copy text option
              if (message.message != null && message.message!.isNotEmpty)
                ListTile(
                  leading: Icon(Icons.content_copy, color: Colors.white),
                  title: Text('Copy Text', style: TextStyle(color: Colors.white)),
                  onTap: () {
                    Navigator.pop(context);
                    _copyToClipboard(message.message!);
                  },
                ),

              // Forward option
              ListTile(
                leading: Icon(Icons.forward_rounded, color: Colors.white),
                title: Text('Forward', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  _showForwardDialog(message);
                },
              ),

              // Pin/Unpin option
              ListTile(
                leading: Icon(
                  message.isPinned ? Icons.push_pin_outlined : Icons.push_pin,
                  color: Colors.white,
                ),
                title: Text(
                  message.isPinned ? 'Unpin Message' : 'Pin Message',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _togglePinMessage(message);
                },
              ),

              // Select option (for multi-select forwarding/deleting)
              ListTile(
                leading: Icon(Icons.check_circle_outline, color: Colors.white),
                title: Text('Select', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  setState(() {
                    _isSelectionMode = true;
                    _selectedMessageIds.add(message.id);
                  });
                },
              ),

              // Share option
              ListTile(
                leading: Icon(Icons.share_rounded, color: Colors.white),
                title: Text('Share', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  _shareMessage(message.message ?? 'Media');
                },
              ),

              // Delete option (only for own messages)
              if (isMe)
                ListTile(
                  leading: Icon(Icons.delete_rounded, color: Colors.red),
                  title: Text('Delete', style: TextStyle(color: Colors.red)),
                  onTap: () {
                    Navigator.pop(context);
                    _showDeleteConfirmationDialog(message);
                  },
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

// Quick reaction button
Widget _buildQuickReaction(String emoji, String messageId) {
  return GestureDetector(
    onTap: () async {
      Navigator.pop(context);
      try {
        final chatProvider = Provider.of<ChatProvider>(context, listen: false);
        await chatProvider.addReaction(messageId, emoji);
        await _refreshMessages();
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to add reaction: $e')),
        );
      }
    },
    child: Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.1),
        shape: BoxShape.circle,
      ),
      child: Center(
        child: Text(emoji, style: TextStyle(fontSize: 24)),
      ),
    ),
  );
}

// Full reaction picker
void _showFullReactionPicker(String messageId) {
  final allEmojis = [
    '❤️', '👍', '👎', '😂', '😮', '😢', '😡', '🙏',
    '🎉', '🔥', '💯', '✨', '👏', '💪', '🤔', '😍',
    '🥰', '😘', '😊', '😎', '🤗', '🤩', '😇', '🥳',
  ];

  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (context) => ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          height: 300,
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.85),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: Colors.white.withOpacity(0.2),
            ),
          ),
          child: Column(
            children: [
              Text(
                'Choose Reaction',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 16),
              Expanded(
                child: GridView.builder(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 8,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: allEmojis.length,
                  itemBuilder: (context, index) {
                    return GestureDetector(
                      onTap: () async {
                        Navigator.pop(context);
                        try {
                          final chatProvider = Provider.of<ChatProvider>(
                            context,
                            listen: false,
                          );
                          await chatProvider.addReaction(messageId, allEmojis[index]);
                          await _refreshMessages();
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Failed to add reaction: $e')),
                          );
                        }
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Text(
                            allEmojis[index],
                            style: TextStyle(fontSize: 28),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// Pin/Unpin message
Future<void> _togglePinMessage(Message message) async {
  try {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    
    if (message.isPinned) {
      await chatProvider.unpinMessage(message.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Message unpinned')),
      );
    } else {
      await chatProvider.pinMessage(message.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Message pinned')),
      );
    }
    
    await _refreshMessages();
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed to ${message.isPinned ? 'unpin' : 'pin'} message: $e')),
    );
  }
}

// Forward message dialog
void _showForwardDialog(Message message) {
  // This would show a list of conversations to forward to
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Forward Message'),
      content: Text('Forward feature will show your conversations here'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Forward feature coming soon!')),
            );
          },
          child: Text('Forward'),
        ),
      ],
    ),
  );
}

// Delete confirmation dialog
void _showDeleteConfirmationDialog(Message message) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Delete Message'),
      content: Text('Do you want to delete this message?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        TextButton(
          onPressed: () async {
            Navigator.pop(context);
            await _deleteMessage(message.id, deleteForEveryone: false);
          },
          child: Text('Delete for Me'),
        ),
        TextButton(
          onPressed: () async {
            Navigator.pop(context);
            await _deleteMessage(message.id, deleteForEveryone: true);
          },
          child: Text(
            'Delete for Everyone',
            style: TextStyle(color: Colors.red),
          ),
        ),
      ],
    ),
  );
}

// Delete message
Future<void> _deleteMessage(String messageId, {required bool deleteForEveryone}) async {
  try {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    await chatProvider.deleteMessage(messageId, deleteForEveryone: deleteForEveryone);
    await _refreshMessages();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          deleteForEveryone 
              ? 'Message deleted for everyone' 
              : 'Message deleted',
        ),
      ),
    );
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed to delete message: $e')),
    );
  }
}

  void _shareMessage(String messageText) {
    // Implement share functionality
    // You can use the share package: https://pub.dev/packages/share
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Share functionality coming soon!')),
    );
  }

  void _showDeleteConfirmation(String messageText) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Message'),
        content: const Text('Are you sure you want to delete this message?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // Implement delete functionality
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Delete functionality coming soon!')),
              );
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

BorderRadius _getBubbleRadius(String style, bool isSender) {
  switch (style) {
    case 'square':
      return BorderRadius.circular(4);
    case 'custom':
      return BorderRadius.only(
        topLeft: const Radius.circular(16),
        topRight: const Radius.circular(16),
        bottomLeft: isSender ? const Radius.circular(16) : const Radius.circular(4),
        bottomRight: isSender ? const Radius.circular(4) : const Radius.circular(16),
      );
    case 'rounded':
    default:
      return BorderRadius.circular(16);
  }
}

  Widget _buildRecordingIndicator(bool isDark) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: (isDark ? Colors.black : Colors.white).withOpacity(0.3),
            border: Border(
              top: BorderSide(
                color: Colors.white.withOpacity(0.2),
              ),
            ),
          ),
          child: Row(
            children: [
              AnimatedBuilder(
                animation: _recordingAnimation,
                builder: (context, child) {
                  return Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(_recordingAnimation.value),
                      shape: BoxShape.circle,
                    ),
                  );
                },
              ),
              const SizedBox(width: 12),
              Text(
                'Recording... ${_formatRecordingDuration(_recordingDuration)}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  shadows: [
                    Shadow(
                      color: Colors.black54,
                      offset: Offset(0, 1),
                      blurRadius: 3,
                    ),
                  ],
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: _cancelRecording,
                child: const Text(
                  'Cancel',
                  style: TextStyle(
                    color: Colors.white,
                    shadows: [
                      Shadow(
                        color: Colors.black54,
                        offset: Offset(0, 1),
                        blurRadius: 3,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _stopRecording,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Send'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaOptions(bool isDark) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          constraints: const BoxConstraints(maxHeight: 100),
          decoration: BoxDecoration(
            color: (isDark ? Colors.black : Colors.white).withOpacity(0.3),
            border: Border(
              top: BorderSide(
                color: Colors.white.withOpacity(0.2),
              ),
            ),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                _buildMediaOption(
                  icon: Icons.camera_alt_rounded,
                  label: 'Camera',
                  gradient: const LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  onTap: () => _pickImage(ImageSource.camera),
                  isDark: isDark,
                ),
                const SizedBox(width: 12),
                _buildMediaOption(
                  icon: Icons.photo_library_rounded,
                  label: 'Gallery',
                  gradient: const LinearGradient(
                    colors: [Color(0xFF11998e), Color(0xFF38ef7d)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  onTap: () => _pickImage(ImageSource.gallery),
                  isDark: isDark,
                ),
                const SizedBox(width: 12),
                _buildMediaOption(
                  icon: Icons.videocam_rounded,
                  label: 'Video',
                  gradient: const LinearGradient(
                    colors: [Color(0xFF8360c3), Color(0xFF2ebf91)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  onTap: _pickVideo,
                  isDark: isDark,
                ),
                const SizedBox(width: 12),
                _buildMediaOption(
                  icon: Icons.headphones_rounded,
                  label: 'Audio',
                  gradient: const LinearGradient(
                    colors: [Color(0xFFfc466b), Color(0xFF3f5efb)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  onTap: _pickAudio,
                  isDark: isDark,
                ),
                const SizedBox(width: 12),
                _buildMediaOption(
                  icon: Icons.description_rounded,
                  label: 'Document',
                  gradient: const LinearGradient(
                    colors: [Color(0xFFfa709a), Color(0xFFfee140)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  onTap: _pickDocument,
                  isDark: isDark,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMediaOption({
    required IconData icon,
    required String label,
    required LinearGradient gradient,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: gradient,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: gradient.colors.first.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Colors.white,
              shadows: [
                Shadow(
                  color: Colors.black54,
                  offset: Offset(0, 1),
                  blurRadius: 3,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageInput(bool isDark) {
  return ClipRect(
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Reply Preview (slides up from bottom)
          if (_showReplyPreview && _replyToMessage != null)
            SlideTransition(
              position: _replySlideAnimation,
              child: _buildReplyPreview(_replyToMessage!, isDark),
            ),

          // Selection Mode Actions
          if (_isSelectionMode)
            _buildSelectionModeActions(isDark),

          // Main Input Container
          Container(
            padding: EdgeInsets.only(
              left: 8,
              right: 8,
              top: 8,
              bottom: 8 + MediaQuery.of(context).padding.bottom,
            ),
            decoration: BoxDecoration(
              color: (isDark ? Colors.black : Colors.white).withOpacity(0.3),
              border: Border(
                top: BorderSide(
                  color: Colors.white.withOpacity(0.2),
                ),
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(
                    _showMediaOptions ? Icons.close : Icons.add_circle,
                    color: Colors.white,
                    shadows: const [
                      Shadow(
                        color: Colors.black54,
                        offset: Offset(0, 1),
                        blurRadius: 3,
                      ),
                    ],
                  ),
                  onPressed: _toggleMediaOptions,
                ),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: Colors.white.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: TextField(
                          controller: _messageController,
                          focusNode: _messageFocusNode,
                          style: const TextStyle(
                            color: Colors.white,
                          ),
                          decoration: InputDecoration(
                            hintText: _showReplyPreview 
                                ? 'Reply to message...' 
                                : 'Message...',
                            hintStyle: TextStyle(
                              color: Colors.white.withOpacity(0.6),
                            ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            suffixIcon: _messageController.text.trim().isNotEmpty
                                ? null
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: Icon(
                                          Icons.emoji_emotions_outlined,
                                          color: Colors.white.withOpacity(0.7),
                                        ),
                                        onPressed: () {
                                          showModalBottomSheet(
                                            context: context,
                                            backgroundColor: Colors.transparent,
                                            isScrollControlled: true,
                                            builder: (context) => StickerPicker(
                                              onStickerSelected: (sticker) async {
                                                try {
                                                  final chatProvider = Provider.of<ChatProvider>(
                                                    context,
                                                    listen: false,
                                                  );
                                                  await chatProvider.sendSticker(
                                                    widget.conversation.id,
                                                    sticker.id,
                                                  );
                                                  _scrollToBottom();
                                                } catch (e) {
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    SnackBar(content: Text('Failed to send sticker: $e')),
                                                  );
                                                }
                                              },
                                            ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                          ),
                          maxLines: null,
                          textCapitalization: TextCapitalization.sentences,
                          onSubmitted: (_) => _sendMessage(),
                          onChanged: (value) {
                            setState(() {});
                          },
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (_isSending)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    ),
                  )
                else if (_messageController.text.trim().isNotEmpty)
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Theme.of(context).primaryColor,
                          Theme.of(context).primaryColor.withOpacity(0.8),
                        ],
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                      ),
                      onPressed: _sendMessage,
                    ),
                  )
                else
                  GestureDetector(
                    onTap: _isRecorderInitialized ? _startRecording : null,
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        gradient: _isRecorderInitialized 
                          ? LinearGradient(
                              colors: [
                                Theme.of(context).primaryColor,
                                Theme.of(context).primaryColor.withOpacity(0.8),
                              ],
                            )
                          : LinearGradient(
                              colors: [Colors.grey, Colors.grey.shade600],
                            ),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.mic_rounded,
                        color: Colors.white,
                        size: 22,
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

// Reply Preview Widget
Widget _buildReplyPreview(Message replyMessage, bool isDark) {
  final authProvider = Provider.of<AuthProvider>(context, listen: false);
  final currentUserId = authProvider.user?['id']?.toString();
  
  final isMyMessage = replyMessage.senderId == currentUserId;

  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    decoration: BoxDecoration(
      color: (isDark ? Colors.black : Colors.white).withOpacity(0.3),
      border: Border(
        top: BorderSide(
          color: Colors.white.withOpacity(0.2),
        ),
        left: BorderSide(
          color: Theme.of(context).primaryColor,
          width: 4,
        ),
      ),
    ),
    child: Row(
      children: [
        Icon(
          Icons.reply_rounded,
          color: Colors.white.withOpacity(0.7),
          size: 20,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isMyMessage ? 'You' : widget.conversation.otherUser.name,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                replyMessage.message ?? 'Media',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 13,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        IconButton(
          icon: Icon(
            Icons.close,
            color: Colors.white.withOpacity(0.7),
            size: 20,
          ),
          onPressed: _cancelReply,
          padding: EdgeInsets.zero,
          constraints: BoxConstraints(),
        ),
      ],
    ),
  );
}

// Selection Mode Actions Bar
Widget _buildSelectionModeActions(bool isDark) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    decoration: BoxDecoration(
      color: (isDark ? Colors.black : Colors.white).withOpacity(0.4),
      border: Border(
        top: BorderSide(
          color: Colors.white.withOpacity(0.2),
        ),
      ),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          '${_selectedMessageIds.length} selected',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        Row(
          children: [
            IconButton(
              icon: Icon(Icons.forward_rounded, color: Colors.white),
              onPressed: () {
                // Forward selected messages
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Forward ${_selectedMessageIds.length} messages')),
                );
              },
              tooltip: 'Forward',
            ),
            IconButton(
              icon: Icon(Icons.delete_rounded, color: Colors.red),
              onPressed: () {
                // Delete selected messages
                _showDeleteSelectedConfirmation();
              },
              tooltip: 'Delete',
            ),
            IconButton(
              icon: Icon(Icons.close, color: Colors.white),
              onPressed: _toggleSelectionMode,
              tooltip: 'Cancel',
            ),
          ],
        ),
      ],
    ),
  );
}

// Delete selected messages confirmation
void _showDeleteSelectedConfirmation() {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Delete Messages'),
      content: Text('Delete ${_selectedMessageIds.length} selected messages?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        TextButton(
          onPressed: () async {
            Navigator.pop(context);
            await _deleteSelectedMessages();
          },
          child: Text('Delete', style: TextStyle(color: Colors.red)),
        ),
      ],
    ),
  );
}

// Delete selected messages
Future<void> _deleteSelectedMessages() async {
  try {
    final chatProvider = Provider.of<ChatProvider>(context, listen: false);
    
    for (final messageId in _selectedMessageIds) {
      await chatProvider.deleteMessage(messageId, deleteForEveryone: false);
    }
    
    await _refreshMessages();
    _toggleSelectionMode();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${_selectedMessageIds.length} messages deleted')),
    );
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Failed to delete messages: $e')),
    );
  }
}

  String _formatTime(DateTime dateTime) {
    return DateFormat('HH:mm').format(dateTime);
  }

  String _formatRecordingDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }
}


  /// Unique pulsating online indicator (not a typical green dot)
class PulseOnlineIndicator extends StatefulWidget {
  final bool isOnline;
  final double size;
  
  const PulseOnlineIndicator({
    Key? key,
    required this.isOnline,
    this.size = 12,
  }) : super(key: key);

  @override
  _PulseOnlineIndicatorState createState() => _PulseOnlineIndicatorState();
}

class _PulseOnlineIndicatorState extends State<PulseOnlineIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);
    
    _animation = Tween<double>(begin: 0.6, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isOnline) {
      return SizedBox(width: widget.size, height: widget.size);
    }

    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                Colors.cyan.withOpacity(_animation.value),
                Colors.blue.withOpacity(_animation.value * 0.5),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.cyan.withOpacity(_animation.value * 0.6),
                blurRadius: 8 * _animation.value,
                spreadRadius: 2 * _animation.value,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Unique typing indicator with floating dots animation
class FloatingDotsTypingIndicator extends StatefulWidget {
  final Color color;
  final double size;
  
  const FloatingDotsTypingIndicator({
    Key? key,
    this.color = Colors.white70,
    this.size = 8,
  }) : super(key: key);

  @override
  _FloatingDotsTypingIndicatorState createState() =>
      _FloatingDotsTypingIndicatorState();
}

class _FloatingDotsTypingIndicatorState
    extends State<FloatingDotsTypingIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (index) {
        return AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final delay = index * 0.2;
            final value = ((_controller.value + delay) % 1.0);
            final offset = math.sin(value * math.pi * 2) * 5;
            
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 2),
              child: Transform.translate(
                offset: Offset(0, offset),
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    color: widget.color.withOpacity(0.3 + value * 0.7),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            );
          },
        );
      }),
    );
  }
}

/// Unique message status indicator (single/double arc instead of check marks)
class ArcMessageStatusIndicator extends StatelessWidget {
  final MessageStatusType status;
  final double size;
  final Color color;
  
  const ArcMessageStatusIndicator({
    Key? key,
    required this.status,
    this.size = 14,
    this.color = Colors.white70,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ArcStatusPainter(
          status: status,
          color: color,
        ),
      ),
    );
  }
}

// enum MessageStatusType {
//   sending,   // Single faint arc
//   sent,      // Single solid arc
//   delivered, // Double arc - gray
//   read,      // Double arc - blue/cyan
// }

class _ArcStatusPainter extends CustomPainter {
  final MessageStatusType status;
  final Color color;

  _ArcStatusPainter({
    required this.status,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 3;

    switch (status) {
      case MessageStatusType.sending:
        // Faint single arc
        paint.color = color.withOpacity(0.3);
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          -math.pi / 4,
          math.pi,
          false,
          paint,
        );
        break;

      case MessageStatusType.sent:
        // Solid single arc
        paint.color = color;
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          -math.pi / 4,
          math.pi,
          false,
          paint,
        );
        break;

      case MessageStatusType.delivered:
        // Double gray arcs
        paint.color = color;
        
        // First arc (left)
        canvas.drawArc(
          Rect.fromCircle(
            center: center.translate(-size.width * 0.15, 0),
            radius: radius * 0.8,
          ),
          -math.pi / 4,
          math.pi,
          false,
          paint,
        );
        
        // Second arc (right)
        canvas.drawArc(
          Rect.fromCircle(
            center: center.translate(size.width * 0.15, 0),
            radius: radius * 0.8,
          ),
          -math.pi / 4,
          math.pi,
          false,
          paint,
        );
        break;

      case MessageStatusType.read:
        // Double cyan/blue arcs
        paint.color = Colors.cyan;
        
        // First arc (left)
        canvas.drawArc(
          Rect.fromCircle(
            center: center.translate(-size.width * 0.15, 0),
            radius: radius * 0.8,
          ),
          -math.pi / 4,
          math.pi,
          false,
          paint,
        );
        
        // Second arc (right)
        canvas.drawArc(
          Rect.fromCircle(
            center: center.translate(size.width * 0.15, 0),
            radius: radius * 0.8,
          ),
          -math.pi / 4,
          math.pi,
          false,
          paint,
        );
        break;
    }
  }

  @override
  bool shouldRepaint(_ArcStatusPainter oldDelegate) {
    return oldDelegate.status != status || oldDelegate.color != color;
  }
}

/// Animated status change indicator
class AnimatedMessageStatus extends StatefulWidget {
  final MessageStatusType status;
  final double size;
  final Color color;

  const AnimatedMessageStatus({
    Key? key,
    required this.status,
    this.size = 14,
    this.color = Colors.white70,
  }) : super(key: key);

  @override
  _AnimatedMessageStatusState createState() => _AnimatedMessageStatusState();
}

class _AnimatedMessageStatusState extends State<AnimatedMessageStatus>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  MessageStatusType? _previousStatus;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
    _previousStatus = widget.status;
  }

  @override
  void didUpdateWidget(AnimatedMessageStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) {
      _previousStatus = oldWidget.status;
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: ArcMessageStatusIndicator(
            status: widget.status,
            size: widget.size,
            color: widget.color,
          ),
        );
      },
    );
  }
}
