// widgets/story_reaction_button.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/story_reactions_service.dart';
import 'reaction_picker.dart';

class StoryReactionButton extends StatefulWidget {
  final String storyId;
  final bool initialIsReacted;
  final String? initialUserReaction;
  final int initialTotalReactions;
  final Map<String, int>? initialReactionCounts;

  const StoryReactionButton({
    Key? key,
    required this.storyId,
    required this.initialIsReacted,
    this.initialUserReaction,
    required this.initialTotalReactions,
    this.initialReactionCounts,
  }) : super(key: key);

  @override
  State<StoryReactionButton> createState() => _StoryReactionButtonState();
}

class _StoryReactionButtonState extends State<StoryReactionButton> {
  late bool isReacted;
  late String? userReaction;
  late int totalReactions;
  late Map<String, int>? reactionCounts;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    isReacted = widget.initialIsReacted;
    userReaction = widget.initialUserReaction;
    totalReactions = widget.initialTotalReactions;
    reactionCounts = widget.initialReactionCounts;
  }

  Future<void> _toggleReaction(ReactionType reactionType) async {
  if (_isLoading) return;

  setState(() {
    _isLoading = true;
  });

  try {
    final storyReactionsService = Provider.of<StoryReactionsService>(context, listen: false);
    final result = await storyReactionsService.toggleReaction(
      widget.storyId,
      reactionType.name,
    );

    if (result['success'] == true && mounted) {
      setState(() {
        isReacted = result['isReacted'] ?? false;
        userReaction = result['userReaction'];
        totalReactions = result['totalReactions'] ?? 0;
        
        // Update reaction counts - now safely handled by the service
        final rawReactionCounts = result['reactionCounts'];
        if (rawReactionCounts is Map<String, int>) {
          reactionCounts = rawReactionCounts;
        } else {
          reactionCounts = {};
        }
      });
    }
  } catch (e) {
    print('Toggle story reaction error: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to react: $e'),
          backgroundColor: Colors.red.shade600,
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () => _toggleReaction(reactionType),
          ),
        ),
      );
    }
  } finally {
    if (mounted) {
      setState(() {
        _isLoading = false;
      });
    }
  }
}

  Map<String, int> _convertToIntMap(dynamic map) {
    final Map<String, int> result = {};
    
    if (map is Map) {
      map.forEach((key, value) {
        final String stringKey = key.toString();
        if (value is int) {
          result[stringKey] = value;
        } else if (value is String) {
          result[stringKey] = int.tryParse(value) ?? 0;
        } else if (value is double) {
          result[stringKey] = value.toInt();
        } else {
          result[stringKey] = 0;
        }
      });
    }
    
    return result;
  }

  void _showReactionPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(50),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: ReactionType.values
                    .map((type) => _buildReactionButton(type))
                    .toList(),
              ),
            ),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReactionButton(ReactionType type) {
    final reaction = ReactionData.getReaction(type);
    final isSelected = userReaction != null && 
        ReactionType.values.firstWhere(
          (e) => e.name == userReaction,
          orElse: () => ReactionType.like,
        ) == type;

    return GestureDetector(
      onTap: () {
        _toggleReaction(type);
        Navigator.pop(context);
      },
      child: Container(
        width: 45,
        height: 45,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isSelected
              ? reaction.color.withOpacity(0.2)
              : Colors.transparent,
        ),
        child: Center(
          child: Text(
            reaction.emoji,
            style: const TextStyle(fontSize: 28),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentReactionData = userReaction != null
        ? ReactionData.getReactionByString(userReaction)
        : null;

    return GestureDetector(
      onTap: () {
        if (isReacted) {
          // Quick toggle - remove reaction
          final currentType = ReactionType.values.firstWhere(
            (e) => e.name == userReaction,
            orElse: () => ReactionType.like,
          );
          _toggleReaction(currentType);
        } else {
          // Quick like
          _toggleReaction(ReactionType.like);
        }
      },
      onLongPress: _showReactionPicker,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isLoading)
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else
              currentReactionData != null
                  ? Text(
                      currentReactionData.emoji,
                      style: const TextStyle(fontSize: 18),
                    )
                  : const Icon(
                      Icons.favorite_border,
                      color: Colors.white,
                      size: 20,
                    ),
            if (totalReactions > 0) ...[
              const SizedBox(width: 6),
              Text(
                _formatCount(totalReactions),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatCount(int count) {
    if (count < 1000) return count.toString();
    if (count < 1000000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '${(count / 1000000).toStringAsFixed(1)}M';
  }
}