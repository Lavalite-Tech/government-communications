// widgets/reaction_picker.dart
import 'package:flutter/material.dart';
import 'dart:math' as math;

enum ReactionType {
  like,
  love,
  haha,
  wow,
  sad,
  angry,
  care,
}

class Reaction {
  final ReactionType type;
  final String emoji;
  final String label;
  final Color color;

  const Reaction({
    required this.type,
    required this.emoji,
    required this.label,
    required this.color,
  });
}

class ReactionData {
  static const Map<ReactionType, Reaction> reactions = {
    ReactionType.like: Reaction(
      type: ReactionType.like,
      emoji: '👍',
      label: 'Like',
      color: Color(0xFF2196F3),
    ),
    ReactionType.love: Reaction(
      type: ReactionType.love,
      emoji: '❤️',
      label: 'Love',
      color: Color(0xFFE91E63),
    ),
    ReactionType.haha: Reaction(
      type: ReactionType.haha,
      emoji: '😂',
      label: 'Haha',
      color: Color(0xFFFFB300),
    ),
    ReactionType.wow: Reaction(
      type: ReactionType.wow,
      emoji: '😮',
      label: 'Wow',
      color: Color(0xFFFFB300),
    ),
    ReactionType.sad: Reaction(
      type: ReactionType.sad,
      emoji: '😢',
      label: 'Sad',
      color: Color(0xFFFFB300),
    ),
    ReactionType.angry: Reaction(
      type: ReactionType.angry,
      emoji: '😠',
      label: 'Angry',
      color: Color(0xFFFF5722),
    ),
    ReactionType.care: Reaction(
      type: ReactionType.care,
      emoji: '🤗',
      label: 'Care',
      color: Color(0xFFFFB300),
    ),
  };

  static Reaction getReaction(ReactionType type) {
    return reactions[type]!;
  }

  static Reaction? getReactionByString(String? type) {
    if (type == null) return null;
    try {
      final reactionType = ReactionType.values.firstWhere(
        (e) => e.name == type,
        orElse: () => ReactionType.like,
      );
      return reactions[reactionType];
    } catch (e) {
      return null;
    }
  }
}

class ReactionPicker extends StatefulWidget {
  final Function(ReactionType) onReactionSelected;
  final ReactionType? currentReaction;

  const ReactionPicker({
    Key? key,
    required this.onReactionSelected,
    this.currentReaction,
  }) : super(key: key);

  @override
  State<ReactionPicker> createState() => _ReactionPickerState();
}

class _ReactionPickerState extends State<ReactionPicker>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _scaleAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.elasticOut,
    );

    _slideAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Transform.translate(
            offset: Offset(0, 20 * (1 - _slideAnimation.value)),
            child: Opacity(
              opacity: _slideAnimation.value,
              child: Container(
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
                  mainAxisSize: MainAxisSize.min,
                  children: ReactionType.values
                      .map((type) => _buildReactionButton(type))
                      .toList(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildReactionButton(ReactionType type) {
    final reaction = ReactionData.getReaction(type);
    final isSelected = widget.currentReaction == type;

    return _ReactionButton(
      reaction: reaction,
      isSelected: isSelected,
      onTap: () {
        widget.onReactionSelected(type);
        Navigator.pop(context);
      },
    );
  }
}

class _ReactionButton extends StatefulWidget {
  final Reaction reaction;
  final bool isSelected;
  final VoidCallback onTap;

  const _ReactionButton({
    Key? key,
    required this.reaction,
    required this.isSelected,
    required this.onTap,
  }) : super(key: key);

  @override
  State<_ReactionButton> createState() => _ReactionButtonState();
}

class _ReactionButtonState extends State<_ReactionButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _hoverController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _bounceAnimation;

  @override
  void initState() {
    super.initState();
    _hoverController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.3).animate(
      CurvedAnimation(parent: _hoverController, curve: Curves.easeInOut),
    );

    _bounceAnimation = Tween<double>(begin: 0.0, end: -10.0).animate(
      CurvedAnimation(parent: _hoverController, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _hoverController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _hoverController.forward(),
      onTapUp: (_) {
        _hoverController.reverse();
        widget.onTap();
      },
      onTapCancel: () => _hoverController.reverse(),
      child: MouseRegion(
        onEnter: (_) => _hoverController.forward(),
        onExit: (_) => _hoverController.reverse(),
        child: AnimatedBuilder(
          animation: _hoverController,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(0, _bounceAnimation.value),
              child: Transform.scale(
                scale: _scaleAnimation.value,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 45,
                        height: 45,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.isSelected
                              ? widget.reaction.color.withOpacity(0.2)
                              : Colors.transparent,
                        ),
                        child: Center(
                          child: Text(
                            widget.reaction.emoji,
                            style: const TextStyle(fontSize: 28),
                          ),
                        ),
                      ),
                      if (_hoverController.value > 0.5) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: widget.reaction.color,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            widget.reaction.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class ReactionButton extends StatefulWidget {
  final bool isReacted;
  final String? currentReaction;
  final int reactionCount;
  final Map<String, int>? reactionCounts;
  final Function(ReactionType) onReactionSelected;
  final VoidCallback? onShowReactions;

  const ReactionButton({
    Key? key,
    required this.isReacted,
    this.currentReaction,
    required this.reactionCount,
    this.reactionCounts,
    required this.onReactionSelected,
    this.onShowReactions,
  }) : super(key: key);

  @override
  State<ReactionButton> createState() => _ReactionButtonState2();
}

class _ReactionButtonState2 extends State<ReactionButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  OverlayEntry? _overlayEntry;
  bool _isShowingPicker = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.elasticOut),
    );
  }

  @override
  void dispose() {
    _removeOverlay();
    _animationController.dispose();
    super.dispose();
  }

  void _showReactionPicker() {
  if (_isShowingPicker) return;
  
  _isShowingPicker = true;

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
                  .map((type) => _buildBottomSheetReactionButton(type))
                  .toList(),
            ),
          ),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: () {
              Navigator.pop(context);
              _isShowingPicker = false;
            },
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
  ).then((_) {
    _isShowingPicker = false;
  });
}

Widget _buildBottomSheetReactionButton(ReactionType type) {
  final reaction = ReactionData.getReaction(type);
  final isSelected = widget.currentReaction != null && 
      ReactionType.values.firstWhere(
        (e) => e.name == widget.currentReaction,
        orElse: () => ReactionType.like,
      ) == type;

  return GestureDetector(
    onTap: () {
      widget.onReactionSelected(type);
      Navigator.pop(context);
      _isShowingPicker = false;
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

  void _removeOverlay() {
    if (_isShowingPicker) {
      _overlayEntry?.remove();
      _overlayEntry = null;
      _isShowingPicker = false;
    }
  }

  void _onTap() {
    if (_isShowingPicker) {
      _removeOverlay();
      return;
    }

    if (widget.isReacted) {
      // Quick toggle - remove reaction
      final currentType = ReactionType.values.firstWhere(
        (e) => e.name == widget.currentReaction,
        orElse: () => ReactionType.like,
      );
      widget.onReactionSelected(currentType);
    } else {
      // Quick like
      widget.onReactionSelected(ReactionType.like);
    }
    _animationController.forward().then((_) => _animationController.reverse());
  }

  @override
  Widget build(BuildContext context) {
    final currentReactionData = widget.currentReaction != null
        ? ReactionData.getReactionByString(widget.currentReaction)
        : null;

    return GestureDetector(
      onTap: _onTap,
      onLongPress: () {
        print('🎯 Long press detected - showing reaction picker');
        _showReactionPicker();
      },
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _scaleAnimation,
              builder: (context, child) {
                return Transform.scale(
                  scale: _scaleAnimation.value,
                  child: currentReactionData != null
                      ? Text(
                          currentReactionData.emoji,
                          style: const TextStyle(fontSize: 20),
                        )
                      : Icon(
                          Icons.favorite_border,
                          color: Colors.grey.shade600,
                          size: 22,
                        ),
                );
              },
            ),
            if (widget.reactionCount > 0) ...[
              const SizedBox(width: 6),
              Text(
                _formatCount(widget.reactionCount),
                style: TextStyle(
                  color: widget.isReacted
                      ? (currentReactionData?.color ?? Colors.red.shade500)
                      : Colors.grey.shade600,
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

// Enhanced Reaction Summary Widget that shows all reaction types with counts
class ReactionSummary extends StatelessWidget {
  final Map<String, int> reactionCounts;
  final int totalCount;
  final VoidCallback? onTap;
  final bool showAllReactions; // New parameter to control display mode

  const ReactionSummary({
    Key? key,
    required this.reactionCounts,
    required this.totalCount,
    this.onTap,
    this.showAllReactions = true, // Default to showing all reactions
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final reactionsWithCounts = _getReactionsWithCounts();

    if (reactionsWithCounts.isEmpty) return const SizedBox.shrink();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Show all reactions with their counts
            ...reactionsWithCounts.map((reactionWithCount) {
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _buildReactionWithCount(
                  reactionWithCount['reaction'] as Reaction,
                  reactionWithCount['count'] as int,
                  reactionWithCount['percentage'] as double,
                ),
              );
            }).toList(),
            
            // Total count
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _formatCount(totalCount),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReactionWithCount(Reaction reaction, int count, double percentage) {
    return Tooltip(
      message: '${reaction.label}: $count (${percentage.toStringAsFixed(1)}%)',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: reaction.color.withOpacity(0.3),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              reaction.emoji,
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(width: 4),
            Text(
              _formatCount(count),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _getReactionsWithCounts() {
    final List<Map<String, dynamic>> reactionsWithCounts = [];

    // Get all reactions that have counts
    reactionCounts.forEach((reactionType, count) {
      if (count > 0) {
        final reaction = ReactionData.getReactionByString(reactionType);
        if (reaction != null) {
          final percentage = totalCount > 0 ? (count / totalCount) * 100 : 0;
          reactionsWithCounts.add({
            'reaction': reaction,
            'count': count,
            'percentage': percentage,
          });
        }
      }
    });

    // Sort by count (highest first)
    reactionsWithCounts.sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));

    return reactionsWithCounts;
  }

  String _formatCount(int count) {
    if (count < 1000) return count.toString();
    if (count < 1000000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '${(count / 1000000).toStringAsFixed(1)}M';
  }
}

// Alternative Compact Reaction Summary (shows top 3 with overflow indicator)
class CompactReactionSummary extends StatelessWidget {
  final Map<String, int> reactionCounts;
  final int totalCount;
  final VoidCallback? onTap;
  final int maxVisibleReactions;

  const CompactReactionSummary({
    Key? key,
    required this.reactionCounts,
    required this.totalCount,
    this.onTap,
    this.maxVisibleReactions = 3,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final reactionsWithCounts = _getReactionsWithCounts();
    final visibleReactions = reactionsWithCounts.take(maxVisibleReactions).toList();
    final hasMoreReactions = reactionsWithCounts.length > maxVisibleReactions;

    if (reactionsWithCounts.isEmpty) return const SizedBox.shrink();

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Stacked reaction emojis
            ...visibleReactions.asMap().entries.map((entry) {
              final index = entry.key;
              final reactionWithCount = entry.value;
              final reaction = reactionWithCount['reaction'] as Reaction;
              
              return Transform.translate(
                offset: Offset(-4.0 * index, 0),
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: Colors.white, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 2,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Text(
                      reaction.emoji,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              );
            }).toList(),

            // More indicator if there are additional reactions
            if (hasMoreReactions) ...[
              Transform.translate(
                offset: Offset(-4.0 * maxVisibleReactions, 0),
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.grey.shade300,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Center(
                    child: Text(
                      '+${reactionsWithCounts.length - maxVisibleReactions}',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                ),
              ),
            ],

            const SizedBox(width: 6),
            Text(
              _formatCount(totalCount),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _getReactionsWithCounts() {
    final List<Map<String, dynamic>> reactionsWithCounts = [];

    reactionCounts.forEach((reactionType, count) {
      if (count > 0) {
        final reaction = ReactionData.getReactionByString(reactionType);
        if (reaction != null) {
          reactionsWithCounts.add({
            'reaction': reaction,
            'count': count,
          });
        }
      }
    });

    // Sort by count (highest first)
    reactionsWithCounts.sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));

    return reactionsWithCounts;
  }

  String _formatCount(int count) {
    if (count < 1000) return count.toString();
    if (count < 1000000) return '${(count / 1000).toStringAsFixed(1)}K';
    return '${(count / 1000000).toStringAsFixed(1)}M';
  }
}