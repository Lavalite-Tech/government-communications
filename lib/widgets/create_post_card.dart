
// widgets/create_post_card.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import '../services/api_service.dart';
import '../services/multi_media_service.dart';
import '../services/hashtag_mention_service.dart';
import '../services/user_search_service.dart';
import '../models/post_model.dart';
import '../models/hashtag_model.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import 'package:path/path.dart' as path;
import '../utils/image_helper.dart';
import 'schedule_post_dialog.dart';
import 'multi_media_selector.dart';

class CreatePostCard extends StatefulWidget {
  final ApiService apiService;
  final Function(PostModel) onPostCreated;
  const CreatePostCard({
    Key? key,
    required this.apiService,
    required this.onPostCreated,
  }) : super(key: key);

  @override
  State<CreatePostCard> createState() => _CreatePostCardState();
}

class _CreatePostCardState extends State<CreatePostCard> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _textFocusNode = FocusNode();
  final GlobalKey _textFieldKey = GlobalKey();
  final TextEditingController _pollQuestionController = TextEditingController();
  final List<TextEditingController> _pollOptionControllers = [
    TextEditingController(),
    TextEditingController(),
  ];
  final MultiMediaService _mediaService = MultiMediaService();
 
  DateTime? _scheduledDateTime;
  bool _isScheduling = false;
 
  // Single media (old system)
  File? _selectedMedia;
  List<int>? _mediaBytes;
  String? _mediaFileName;
  String? _mediaType;
 
  // Multi-media (new system)
  List<MediaItem> _selectedMultiMedia = [];
  bool _useMultiMedia = false; // Toggle between old and new system
 
  bool _isCreating = false;
  bool _showPollForm = false;
  final ImagePicker _picker = ImagePicker();
  int _characterCount = 0;
  static const int _maxCharacters = 500;
  
  // Autocomplete overlay
  OverlayEntry? _overlayEntry;
  List<dynamic> _suggestions = [];
  bool _showSuggestions = false;
  String _currentQuery = '';
  bool _isHashtag = false;
  bool _isFetchingSuggestions = false;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _textFocusNode.dispose();
    _pollQuestionController.dispose();
    for (var controller in _pollOptionControllers) {
      controller.dispose();
    }
    _removeOverlay();
    super.dispose();
  }

  void _onTextChanged() {
    setState(() {
      _characterCount = _textController.text.length;
    });
   
    final text = _textController.text;
    final selection = _textController.selection;
   
    if (selection.baseOffset == -1) return;
    final cursorPos = selection.baseOffset;
    int start = cursorPos;
   
    while (start > 0 && !RegExp(r'\s').hasMatch(text[start - 1])) {
      start--;
    }
    final currentWord = text.substring(start, cursorPos);
    if (currentWord.startsWith('#') && currentWord.length > 1) {
      _isHashtag = true;
      _currentQuery = currentWord.substring(1);
      _fetchHashtagSuggestions(_currentQuery);
    } else if (currentWord.startsWith('@') && currentWord.length > 1) {
      _isHashtag = false;
      _currentQuery = currentWord.substring(1);
      _fetchMentionSuggestions(_currentQuery);
    } else {
      if (mounted) {
        setState(() {
          _suggestions = [];
        });
      }
      _removeOverlay();
    }
  }

  Future<void> _fetchHashtagSuggestions(String query) async {
    if (_isFetchingSuggestions) return;
   
    if (mounted) {
      setState(() {
        _isFetchingSuggestions = true;
      });
    }
    try {
      final service = Provider.of<HashtagMentionService>(context, listen: false);
      final hashtags = await service.searchHashtags(query, limit: 10);
     
      if (mounted) {
        setState(() {
          _suggestions = hashtags;
          _showSuggestions = hashtags.isNotEmpty;
          _isFetchingSuggestions = false;
        });
       
        if (_showSuggestions) {
          _showOverlay();
        } else {
          _removeOverlay();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isFetchingSuggestions = false;
        });
      }
    }
  }

  Future<void> _fetchMentionSuggestions(String query) async {
    if (_isFetchingSuggestions) return;
   
    if (mounted) {
      setState(() {
        _isFetchingSuggestions = true;
      });
    }
    try {
      final service = Provider.of<UserSearchService>(context, listen: false);
      final users = await service.searchUsers(query);
     
      if (mounted) {
        setState(() {
          _suggestions = users;
          _showSuggestions = users.isNotEmpty;
          _isFetchingSuggestions = false;
        });
       
        if (_showSuggestions) {
          _showOverlay();
        } else {
          _removeOverlay();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isFetchingSuggestions = false;
        });
      }
    }
  }

  void _showOverlay() {
    _removeOverlay();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final renderBox = _textFieldKey.currentContext?.findRenderObject() as RenderBox?;
      if (renderBox == null) return;
      final size = renderBox.size;
      final offset = renderBox.localToGlobal(Offset.zero);
      final currentSuggestions = List.from(_suggestions);
      final isHashtagMode = _isHashtag;
      _overlayEntry = OverlayEntry(
        builder: (context) => Positioned(
          left: 16,
          right: 16,
          top: offset.dy + size.height + 8,
          child: Material(
            elevation: 16,
            shadowColor: Colors.black.withOpacity(0.3),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              constraints: const BoxConstraints(
                maxHeight: 250,
                minHeight: 50,
              ),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Colors.blue.shade300,
                  width: 2,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(10),
                        topRight: Radius.circular(10),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isHashtagMode ? Icons.tag : Icons.alternate_email,
                          size: 18,
                          color: Colors.blue.shade700,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isHashtagMode ? 'Hashtag Suggestions' : 'Mention Suggestions',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade700,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: currentSuggestions.length,
                      separatorBuilder: (context, index) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final suggestion = currentSuggestions[index];
                       
                        if (isHashtagMode) {
                          final hashtag = suggestion as HashtagModel;
                          return _buildHashtagSuggestion(hashtag);
                        } else {
                          final user = suggestion as UserModel;
                          return _buildMentionSuggestion(user);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      try {
        Overlay.of(context).insert(_overlayEntry!);
      } catch (e) {
        print('Error inserting overlay: $e');
      }
    });
  }

  Widget _buildHashtagSuggestion(HashtagModel hashtag) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _insertSuggestion('#${hashtag.name}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.blue.shade100,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.tag,
                  color: Colors.blue.shade700,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${hashtag.name}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      '${hashtag.usageCount} posts',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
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

  Widget _buildMentionSuggestion(UserModel user) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _insertSuggestion('@${user.displayUsername}'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundImage: user.profileImage.isNotEmpty
                    ? NetworkImage(user.profileImage)
                    : null,
                backgroundColor: Colors.blue.shade100,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      '@${user.displayUsername}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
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

  void _insertSuggestion(String suggestion) {
    final text = _textController.text;
    final selection = _textController.selection;
    final cursorPos = selection.baseOffset;
   
    int start = cursorPos;
    while (start > 0 && !RegExp(r'\s').hasMatch(text[start - 1])) {
      start--;
    }
    final newText = text.substring(0, start) + suggestion + ' ' + text.substring(cursorPos);
    final newCursorPos = start + suggestion.length + 1;
    _textController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newCursorPos),
    );
    _removeOverlay();
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (mounted) {
      setState(() {
        _showSuggestions = false;
      });
    }
  }

  String _getUserProfileImage(AuthProvider authProvider) {
    final user = authProvider.user;
    final profileImagePath = user?['profile_image_url'] ?? user?['profile_image'];
    return ImageHelper.getProfileImageUrl(profileImagePath);
  }

  // OLD SYSTEM: Single media picker
  Future<void> _pickMedia(String type) async {
    try {
      if (type == "image") {
        XFile? picked = await _picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1080,
          imageQuality: 85,
        );
        await _handlePickedFile(picked, type);
      } else if (type == "video") {
        XFile? picked = await _picker.pickVideo(source: ImageSource.gallery);
        await _handlePickedFile(picked, type);
      } else if (type == "audio") {
        await _pickAudioFile();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to pick media: $e")),
        );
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
        File file = File(result.files.single.path!);
        if (await file.exists()) {
          List<int> bytes = await file.readAsBytes();
          String fileName = result.files.single.name;
          if (mounted) {
            setState(() {
              _selectedMedia = file;
              _mediaBytes = bytes;
              _mediaFileName = fileName;
              _mediaType = "audio";
              _showPollForm = false;
              _useMultiMedia = false;
              _selectedMultiMedia = [];
            });
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to pick audio: $e")),
        );
      }
    }
  }

  Future<void> _handlePickedFile(XFile? picked, String type) async {
    if (picked != null && picked.path.isNotEmpty) {
      File file = File(picked.path);
      if (await file.exists()) {
        List<int> bytes = await file.readAsBytes();
        String fileName = path.basename(picked.path);
        if (mounted) {
          setState(() {
            _selectedMedia = file;
            _mediaBytes = bytes;
            _mediaFileName = fileName;
            _mediaType = type;
            _showPollForm = false;
            _useMultiMedia = false;
            _selectedMultiMedia = [];
          });
        }
      }
    }
  }

  // NEW SYSTEM: Multi-media toggle
  void _toggleMultiMediaMode() {
    setState(() {
      _useMultiMedia = !_useMultiMedia;
      if (_useMultiMedia) {
        // Clear old single media
        _selectedMedia = null;
        _mediaBytes = null;
        _mediaFileName = null;
        _mediaType = null;
      } else {
        // Clear multi-media
        _selectedMultiMedia = [];
      }
      _showPollForm = false;
    });
  }

  void _clearMedia() {
    if (mounted) {
      setState(() {
        _selectedMedia = null;
        _mediaBytes = null;
        _mediaFileName = null;
        _mediaType = null;
        _selectedMultiMedia = [];
      });
    }
  }

  void _togglePollForm() {
    if (mounted) {
      setState(() {
        _showPollForm = !_showPollForm;
        if (_showPollForm) {
          _clearMedia();
        } else {
          _pollQuestionController.clear();
          for (var controller in _pollOptionControllers) {
            controller.clear();
          }
        }
      });
    }
  }

  void _addPollOption() {
    if (_pollOptionControllers.length < 5 && mounted) {
      setState(() {
        _pollOptionControllers.add(TextEditingController());
      });
    }
  }

  void _removePollOption(int index) {
    if (_pollOptionControllers.length > 2 && mounted) {
      setState(() {
        _pollOptionControllers[index].dispose();
        _pollOptionControllers.removeAt(index);
      });
    }
  }

  Future<void> _createPost() async {
    if (_characterCount > _maxCharacters) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Content exceeds $_maxCharacters character limit'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    bool hasContent = _textController.text.trim().isNotEmpty;
    bool hasSingleMedia = _mediaBytes != null;
    bool hasMultiMedia = _selectedMultiMedia.isNotEmpty;
    bool hasPoll = _showPollForm &&
        _pollQuestionController.text.trim().isNotEmpty &&
        _pollOptionControllers.where((c) => c.text.trim().isNotEmpty).length >= 2;
    if (!hasContent && !hasSingleMedia && !hasMultiMedia && !hasPoll) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Write something, select media, or create a poll"),
          ),
        );
      }
      return;
    }
    if (mounted) {
      setState(() => _isCreating = true);
    }
    try {
      List<String>? pollOptions;
      String? pollQuestion;
      if (hasPoll) {
        pollQuestion = _pollQuestionController.text.trim();
        pollOptions = _pollOptionControllers
            .map((c) => c.text.trim())
            .where((text) => text.isNotEmpty)
            .toList();
      }
      // Use multi-media service if multi-media is selected
      if (hasMultiMedia) {
        final result = await _mediaService.createMultiMediaPost(
          content: _textController.text.trim(),
          mediaFiles: _selectedMultiMedia.map((m) => m.file).toList(),
          mediaTypes: _selectedMultiMedia.map((m) => m.type).toList(),
          pollQuestion: pollQuestion,
          pollOptions: pollOptions,
          scheduledAt: _scheduledDateTime,
        );
        if (result['success']) {
          final post = PostModel.fromJson(result['data']);
          widget.onPostCreated(post);
          _clearFormAfterPost();
        }
      } else {
        // Use old single media system
        if (_isScheduling && _scheduledDateTime != null) {
          final result = await widget.apiService.schedulePost(
            content: _textController.text.trim(),
            mediaBytes: _mediaBytes,
            mediaFileName: _mediaFileName,
            mediaType: _mediaType,
            pollQuestion: pollQuestion,
            pollOptions: pollOptions,
            scheduledAt: _scheduledDateTime!,
          );
          _clearFormAfterPost();
        } else {
          final post = await widget.apiService.createPost(
            content: _textController.text.trim(),
            mediaBytes: _mediaBytes,
            mediaFileName: _mediaFileName,
            mediaType: _mediaType,
            pollQuestion: pollQuestion,
            pollOptions: pollOptions,
          );
          widget.onPostCreated(post);
          _clearFormAfterPost();
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Post created successfully")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed: $e")),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCreating = false);
      }
    }
  }

  void _clearFormAfterPost() {
    if (mounted) {
      setState(() {
        _textController.clear();
        _selectedMedia = null;
        _mediaBytes = null;
        _mediaFileName = null;
        _mediaType = null;
        _selectedMultiMedia = [];
        _showPollForm = false;
        _pollQuestionController.clear();
        _pollOptionControllers
          ..clear()
          ..add(TextEditingController())
          ..add(TextEditingController());
        _scheduledDateTime = null;
        _isScheduling = false;
        _characterCount = 0;
      });
    }
  }

  String _formatScheduledDate(DateTime date) {
    final now = DateTime.now();
    final difference = date.difference(now);
    if (difference.inDays == 0) {
      return 'today at ${_formatTime(date)}';
    } else if (difference.inDays == 1) {
      return 'tomorrow at ${_formatTime(date)}';
    } else {
      return '${date.day}/${date.month}/${date.year} at ${_formatTime(date)}';
    }
  }

  String _formatTime(DateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Future<void> _showScheduleDialog() async {
    await showDialog(
      context: context,
      builder: (context) => SchedulePostDialog(
        onSchedule: (dateTime) {
          setState(() {
            _scheduledDateTime = dateTime;
            _isScheduling = true;
          });
        },
      ),
    );
  }

  // New method to show media options
  void _showMediaOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color.fromARGB(0, 0, 0, 0),
      builder: (context) => Container(
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildMediaOption(
                icon: Icons.photo,
                title: 'Upload Image',
                subtitle: 'Add a single image',
                onTap: () {
                  Navigator.pop(context);
                  _pickMedia("image");
                },
                color: Colors.green,
              ),
              const SizedBox(height: 12),
              _buildMediaOption(
                icon: Icons.videocam,
                title: 'Upload Video',
                subtitle: 'Add a video',
                onTap: () {
                  Navigator.pop(context);
                  _pickMedia("video");
                },
                color: Colors.purple,
              ),
              const SizedBox(height: 12),
              _buildMediaOption(
                icon: Icons.audiotrack,
                title: 'Upload Audio',
                subtitle: 'Add an audio file',
                onTap: () {
                  Navigator.pop(context);
                  _pickMedia("audio");
                },
                color: Colors.orange,
              ),
              const SizedBox(height: 12),
              _buildMediaOption(
                icon: Icons.photo_library,
                title: 'Multiple Media',
                subtitle: 'Add multiple images/videos',
                onTap: () {
                  Navigator.pop(context);
                  _toggleMultiMediaMode();
                },
                color: Colors.teal,
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // New method to show post options
  void _showPostOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildPostOption(
                icon: Icons.schedule,
                title: 'Schedule Post',
                subtitle: 'Set a time to publish later',
                onTap: () {
                  Navigator.pop(context);
                  _showScheduleDialog();
                },
                color: Colors.blue,
              ),
              const SizedBox(height: 12),
              _buildPostOption(
                icon: Icons.send,
                title: 'Create Post',
                subtitle: 'Publish immediately',
                onTap: () {
                  Navigator.pop(context);
                  _createPost();
                },
                color: Colors.red,
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMediaOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color color,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade200),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPostOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color color,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade200),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPillButton({
  required IconData icon,
  String? label,
  required VoidCallback onTap,
  required Color borderColor,
  Color? iconColor,
  Color? textColor,
}) {
  return Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 1.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: iconColor ?? borderColor),
            if (label != null) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textColor ?? borderColor,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, child) {
        return Card(
          margin: const EdgeInsets.all(16),
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // CircleAvatar(
                    //   radius: 20,
                    //   backgroundImage: NetworkImage(
                    //     _getUserProfileImage(authProvider),
                    //   ),
                    //   backgroundColor: Colors.transparent,
                    //   onBackgroundImageError: (_, __) {},
                    // ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        key: _textFieldKey,
                        controller: _textController,
                        focusNode: _textFocusNode,
                        maxLines: null,
                        maxLength: _maxCharacters,
                        inputFormatters: [
                          LengthLimitingTextInputFormatter(_maxCharacters),
                        ],
                        decoration: InputDecoration(
                          hintText: "What's on your mind? Try #hashtags or @mentions",
                          hintStyle: const TextStyle(fontSize: 14),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(color: Colors.grey[300]!),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          counterText: '$_characterCount/$_maxCharacters',
                          counterStyle: TextStyle(
                            fontSize: 12,
                            color: _characterCount > _maxCharacters * 0.9
                                ? Colors.red
                                : Colors.grey,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
               
                // Single media preview (OLD SYSTEM)
                if (_mediaBytes != null && !_useMultiMedia) _buildMediaPreview(),
               
                // Multi-media selector (NEW SYSTEM)
                if (_useMultiMedia)
                  MultiMediaSelector(
                    onMediaSelected: (media) {
                      setState(() {
                        _selectedMultiMedia = media;
                      });
                    },
                    initialMedia: _selectedMultiMedia,
                    maxItems: 4,
                  ),
               
                // Poll form
                if (_showPollForm) _buildPollForm(),
               
                const SizedBox(height: 16),
               
                // Scheduling indicator
                if (_isScheduling && _scheduledDateTime != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.schedule, color: Colors.orange, size: 20),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Scheduled Post',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.orange,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Will be published ${_formatScheduledDate(_scheduledDateTime!)}',
                                style: TextStyle(
                                  color: Colors.grey[700],
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _isScheduling = false;
                              _scheduledDateTime = null;
                            });
                          },
                          child: const Icon(Icons.close, color: Colors.orange, size: 18),
                        ),
                      ],
                    ),
                  ),

                
                // NEW: Three colorful pill buttons
                Row(
                children: [
                  Expanded(
                    child: _buildPillButton(
                      icon: Icons.photo_library_rounded,
                      label: 'Media',
                      onTap: _isCreating ? () {} : _showMediaOptions,
                      borderColor: _isCreating ? Colors.grey.shade400 : Colors.green.shade600,
                      iconColor: _isCreating ? Colors.grey.shade400 : Colors.green.shade600,
                      textColor: _isCreating ? Colors.grey.shade400 : Colors.green.shade600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildPillButton(
                      icon: Icons.bar_chart_rounded,
                      onTap: _isCreating ? () {} : _togglePollForm,
                      borderColor: _isCreating 
                          ? Colors.grey.shade400 
                          : _showPollForm 
                              ? Colors.blue.shade700
                              : Colors.blue.shade600,
                      iconColor: _isCreating 
                          ? Colors.grey.shade400 
                          : _showPollForm 
                              ? Colors.blue.shade700
                              : Colors.blue.shade600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildPillButton(
                      icon: Icons.send_rounded,
                      onTap: _isCreating ? () {} : _showPostOptions,
                      borderColor: _isCreating ? Colors.grey.shade400 : Colors.orange.shade600,
                      iconColor: _isCreating ? Colors.grey.shade400 : Colors.orange.shade600,
                    ),
                  ),
                ],
              ),
            ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMediaPreview() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          children: [
            SizedBox(
              height: 200,
              width: double.infinity,
              child: _buildMediaPreviewContent(),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: GestureDetector(
                onTap: _clearMedia,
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
          ],
        ),
      ),
    );
  }

  Widget _buildMediaPreviewContent() {
    switch (_mediaType) {
      case "image":
        return _selectedMedia != null
            ? Image.file(_selectedMedia!, fit: BoxFit.cover)
            : _buildGenericPreview(Icons.image, Colors.green, 'Image ready');
      case "video":
        return _buildGenericPreview(Icons.videocam, Colors.purple, 'Video ready');
      case "audio":
        return _buildGenericPreview(Icons.audiotrack, Colors.orange, 'Audio ready');
      default:
        return _buildGenericPreview(Icons.attachment, Colors.grey, 'Media ready');
    }
  }

  Widget _buildGenericPreview(IconData icon, Color color, String text) {
    return Container(
      color: color.withOpacity(0.1),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 50, color: color),
            const SizedBox(height: 8),
            Text(
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPollForm() {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.blue.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.poll, color: Colors.blue, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Create a Poll',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Colors.blue,
                  fontSize: 16,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: _togglePollForm,
                child: const Icon(Icons.close, color: Colors.blue, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pollQuestionController,
            decoration: InputDecoration(
              hintText: "Ask a question...",
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey[300]!),
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              filled: true,
              fillColor: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          ...List.generate(_pollOptionControllers.length, (index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _pollOptionControllers[index],
                      decoration: InputDecoration(
                        hintText: "Option ${index + 1}",
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                    ),
                  ),
                  if (_pollOptionControllers.length > 2) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                      onTap: () => _removePollOption(index),
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.remove,
                            color: Colors.red, size: 16),
                      ),
                    ),
                  ],
                ],
              ),
            );
          }),
          if (_pollOptionControllers.length < 5) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _addPollOption,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.blue.withOpacity(0.3)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add, color: Colors.blue, size: 16),
                    SizedBox(width: 4),
                    Text(
                      'Add option',
                      style: TextStyle(
                          color: Colors.blue, fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}