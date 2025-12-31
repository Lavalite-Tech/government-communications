import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import '../providers/page_provider.dart';
import '../providers/auth_provider.dart';
import '../models/post_model.dart';
import 'package:path/path.dart' as path;

class CreatePagePostCard extends StatefulWidget {
  final String pageId;
  final Function(PostModel) onPostCreated;

  const CreatePagePostCard({
    Key? key,
    required this.pageId,
    required this.onPostCreated,
  }) : super(key: key);

  @override
  State<CreatePagePostCard> createState() => _CreatePagePostCardState();
}

class _CreatePagePostCardState extends State<CreatePagePostCard> {
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _pollQuestionController = TextEditingController();
  final List<TextEditingController> _pollOptionControllers = [
    TextEditingController(),
    TextEditingController(),
  ];

  File? _selectedMedia;
  List<int>? _mediaBytes;
  String? _mediaFileName;
  String? _mediaType;
  bool _isCreating = false;
  bool _showPollForm = false;
  final ImagePicker _picker = ImagePicker();

  /// Get user's profile image URL from AuthProvider
  String _getUserProfileImage(AuthProvider authProvider) {
    final user = authProvider.user;
    final profileImagePath = user?['profile_image'];
    
    if (profileImagePath != null && profileImagePath.toString().isNotEmpty) {
      return 'https://mash.lethuhambo.co.za/storage/$profileImagePath';
    }
    
    return 'https://lavalite.co.za/workspace/index.php/apps/files_sharing/publicpreview/AoHJkoqYrbC4zQX?file=/&fileId=782&x=1440&y=900&a=true&etag=139a02e8121d8a04c128988378a3f91a';
  }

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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to pick media: $e")),
      );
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

          setState(() {
            _selectedMedia = file;
            _mediaBytes = bytes;
            _mediaFileName = fileName;
            _mediaType = "audio";
            _showPollForm = false;
          });
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to pick audio: $e")),
      );
    }
  }

  Future<void> _handlePickedFile(XFile? picked, String type) async {
    if (picked != null && picked.path.isNotEmpty) {
      File file = File(picked.path);
      if (await file.exists()) {
        List<int> bytes = await file.readAsBytes();
        String fileName = path.basename(picked.path);

        setState(() {
          _selectedMedia = file;
          _mediaBytes = bytes;
          _mediaFileName = fileName;
          _mediaType = type;
          _showPollForm = false;
        });
      }
    }
  }

  void _clearMedia() {
    setState(() {
      _selectedMedia = null;
      _mediaBytes = null;
      _mediaFileName = null;
      _mediaType = null;
    });
  }

  void _togglePollForm() {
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

  void _addPollOption() {
    if (_pollOptionControllers.length < 5) {
      setState(() {
        _pollOptionControllers.add(TextEditingController());
      });
    }
  }

  void _removePollOption(int index) {
    if (_pollOptionControllers.length > 2) {
      setState(() {
        _pollOptionControllers[index].dispose();
        _pollOptionControllers.removeAt(index);
      });
    }
  }

  Future<void> _createPost() async {
    bool hasContent = _textController.text.trim().isNotEmpty;
    bool hasMedia = _mediaBytes != null;
    bool hasPoll = _showPollForm &&
        _pollQuestionController.text.trim().isNotEmpty &&
        _pollOptionControllers
                .where((c) => c.text.trim().isNotEmpty)
                .length >=
            2;

    if (!hasContent && !hasMedia && !hasPoll) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text("Write something, select media, or create a poll")),
      );
      return;
    }

    setState(() => _isCreating = true);

    try {
      final pageProvider = Provider.of<PageProvider>(context, listen: false);
      
      List<String>? pollOptions;
      String? pollQuestion;

      if (hasPoll) {
        pollQuestion = _pollQuestionController.text.trim();
        pollOptions = _pollOptionControllers
            .map((c) => c.text.trim())
            .where((text) => text.isNotEmpty)
            .toList();
      }

      final result = await pageProvider.createPagePost(
        pageId: widget.pageId,
        content: _textController.text.trim(),
        mediaBytes: _mediaBytes,
        mediaFileName: _mediaFileName,
        mediaType: _mediaType,
        pollQuestion: pollQuestion,
        pollOptions: pollOptions,
      );

      if (result['success'] == true) {
        final post = result['post'] as PostModel;
        widget.onPostCreated(post);

        setState(() {
          _textController.clear();
          _selectedMedia = null;
          _mediaBytes = null;
          _mediaFileName = null;
          _mediaType = null;
          _showPollForm = false;
          _pollQuestionController.clear();
          _pollOptionControllers
            ..clear()
            ..add(TextEditingController())
            ..add(TextEditingController());
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Page post created successfully")),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to create post: ${result['message']}")),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to create post: $e")),
      );
    } finally {
      setState(() => _isCreating = false);
    }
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
                // User avatar + text field
                Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundImage: NetworkImage(
                        _getUserProfileImage(authProvider),
                      ),
                      backgroundColor: Colors.transparent,
                      onBackgroundImageError: (_, __) {
                        print("Error loading profile image");
                      },
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        maxLines: null,
                        decoration: InputDecoration(
                          hintText: "What's happening on your page?",
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(color: Colors.grey[300]!),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                if (_mediaBytes != null) _buildMediaPreview(),
                if (_showPollForm) _buildPollForm(),
                const SizedBox(height: 16),

                // Action buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildIconButton(
                      icon: Icons.photo_outlined,
                      color: Colors.green,
                      onPressed: _isCreating ? null : () => _pickMedia("image"),
                      tooltip: "Add Image",
                    ),
                    _buildIconButton(
                      icon: Icons.videocam_outlined,
                      color: Colors.purple,
                      onPressed: _isCreating ? null : () => _pickMedia("video"),
                      tooltip: "Add Video",
                    ),
                    _buildIconButton(
                      icon: Icons.audiotrack_outlined,
                      color: Colors.orange,
                      onPressed: _isCreating ? null : () => _pickMedia("audio"),
                      tooltip: "Add Audio",
                    ),
                    _buildIconButton(
                      icon: Icons.poll_outlined,
                      color: Colors.blue,
                      onPressed: _isCreating ? null : _togglePollForm,
                      tooltip: "Create Poll",
                      isActive: _showPollForm,
                    ),
                    _buildIconButton(
                      icon: Icons.send,
                      color: Colors.red,
                      onPressed: _isCreating ? null : _createPost,
                      tooltip: "Post to Page",
                      showLoading: _isCreating,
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

  Widget _buildIconButton({
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
    required String tooltip,
    bool isActive = false,
    bool showLoading = false,
  }) {
    return Tooltip(
      message: tooltip,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: isActive ? color.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: isActive ? Border.all(color: color, width: 1) : null,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(12),
            child: showLoading
                ? Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: color,
                      ),
                    ),
                  )
                : Icon(
                    icon,
                    color: onPressed != null ? color : Colors.grey[400],
                    size: 24,
                  ),
          ),
        ),
      ),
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
            Container(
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
            ? Image.file(
                _selectedMedia!,
                fit: BoxFit.cover,
              )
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

  @override
  void dispose() {
    _textController.dispose();
    _pollQuestionController.dispose();
    for (var controller in _pollOptionControllers) {
      controller.dispose();
    }
    super.dispose();
  }
}