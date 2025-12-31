import 'package:flutter/material.dart';
import '../services/hashtag_mention_service.dart';
import '../services/user_search_service.dart';
import '../models/hashtag_model.dart';
import '../models/user_model.dart';
import 'package:provider/provider.dart';

class HashtagInputField extends StatefulWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String? hintText;
  final int? maxLines;
  final Function(String)? onChanged;

  const HashtagInputField({
    Key? key,
    required this.controller,
    required this.focusNode,
    this.hintText,
    this.maxLines,
    this.onChanged,
  }) : super(key: key);

  @override
  State<HashtagInputField> createState() => _HashtagInputFieldState();
}

class _HashtagInputFieldState extends State<HashtagInputField> {
  OverlayEntry? _overlayEntry;
  List<dynamic> _suggestions = [];
  bool _showSuggestions = false;
  String _currentQuery = '';
  bool _isHashtag = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    _removeOverlay();
    super.dispose();
  }

  void _onTextChanged() {
    final text = widget.controller.text;
    final selection = widget.controller.selection;
    
    if (selection.baseOffset == -1) return;

    // Find the word being typed
    final cursorPos = selection.baseOffset;
    int start = cursorPos;
    
    // Find start of word
    while (start > 0 && !RegExp(r'\s').hasMatch(text[start - 1])) {
      start--;
    }

    final currentWord = text.substring(start, cursorPos);

    if (currentWord.startsWith('#') && currentWord.length > 1) {
      // Hashtag suggestion
      _isHashtag = true;
      _currentQuery = currentWord.substring(1);
      _fetchHashtagSuggestions(_currentQuery);
    } else if (currentWord.startsWith('@') && currentWord.length > 1) {
      // Mention suggestion
      _isHashtag = false;
      _currentQuery = currentWord.substring(1);
      _fetchMentionSuggestions(_currentQuery);
    } else {
      _removeOverlay();
    }

    if (widget.onChanged != null) {
      widget.onChanged!(text);
    }
  }

  Future<void> _fetchHashtagSuggestions(String query) async {
    try {
      final service = Provider.of<HashtagMentionService>(context, listen: false);
      final hashtags = await service.searchHashtags(query, limit: 10);
      
      if (mounted) {
        setState(() {
          _suggestions = hashtags;
          _showSuggestions = hashtags.isNotEmpty;
        });
        
        if (_showSuggestions) {
          _showOverlay();
        } else {
          _removeOverlay();
        }
      }
    } catch (e) {
      print('Error fetching hashtag suggestions: $e');
    }
  }

  Future<void> _fetchMentionSuggestions(String query) async {
    try {
      final service = Provider.of<UserSearchService>(context, listen: false);
      final users = await service.searchUsers(query);
      
      if (mounted) {
        setState(() {
          _suggestions = users;
          _showSuggestions = users.isNotEmpty;
        });
        
        if (_showSuggestions) {
          _showOverlay();
        } else {
          _removeOverlay();
        }
      }
    } catch (e) {
      print('Error fetching mention suggestions: $e');
    }
  }

  void _showOverlay() {
    _removeOverlay();

    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final size = renderBox.size;
    final offset = renderBox.localToGlobal(Offset.zero);

    _overlayEntry = OverlayEntry(
      builder: (context) => Positioned(
        left: offset.dx,
        top: offset.dy - 200, // Show above the text field
        width: size.width,
        child: Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: BoxConstraints(maxHeight: 200),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: ListView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: _suggestions.length,
              itemBuilder: (context, index) {
                final suggestion = _suggestions[index];
                
                if (_isHashtag) {
                  final hashtag = suggestion as HashtagModel;
                  return _buildHashtagSuggestion(hashtag);
                } else {
                  final user = suggestion as UserModel;
                  return _buildMentionSuggestion(user);
                }
              },
            ),
          ),
        ),
      ),
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  Widget _buildHashtagSuggestion(HashtagModel hashtag) {
    return ListTile(
      dense: true,
      leading: Icon(Icons.tag, color: Colors.blue.shade600, size: 20),
      title: Text(
        '#${hashtag.name}',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text('${hashtag.usageCount} posts'),
      onTap: () => _insertSuggestion('#${hashtag.name}'),
    );
  }

  Widget _buildMentionSuggestion(UserModel user) {
    return ListTile(
      dense: true,
      leading: CircleAvatar(
        radius: 16,
        backgroundImage: user.profileImage.isNotEmpty
            ? NetworkImage(user.profileImage)
            : null,
        child: user.profileImage.isEmpty
            ? Icon(Icons.person, size: 16)
            : null,
      ),
      title: Text(
        user.name,
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text('@${user.displayUsername}'),
      onTap: () => _insertSuggestion('@${user.displayUsername}'),
    );
  }

  void _insertSuggestion(String suggestion) {
    final text = widget.controller.text;
    final selection = widget.controller.selection;
    final cursorPos = selection.baseOffset;
    
    // Find the start of the current word
    int start = cursorPos;
    while (start > 0 && !RegExp(r'\s').hasMatch(text[start - 1])) {
      start--;
    }

    // Replace the current word with the suggestion
    final newText = text.substring(0, start) + suggestion + ' ' + text.substring(cursorPos);
    final newCursorPos = start + suggestion.length + 1;

    widget.controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newCursorPos),
    );

    _removeOverlay();
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    setState(() {
      _showSuggestions = false;
      _suggestions = [];
    });
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      maxLines: widget.maxLines,
      decoration: InputDecoration(
        hintText: widget.hintText ?? 'Write something...',
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}