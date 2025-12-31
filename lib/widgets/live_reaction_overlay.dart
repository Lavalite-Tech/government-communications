import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math' as math;
import '../widgets/reaction_picker.dart';
import '../models/story_reaction_model.dart';

// Add this widget to show floating reactions like Instagram/TikTok Live
class LiveReactionOverlay extends StatefulWidget {
  final String storyId;
  final String currentUserId;
  final bool isOwnStory;

  const LiveReactionOverlay({
    Key? key,
    required this.storyId,
    required this.currentUserId,
    required this.isOwnStory,
  }) : super(key: key);

  @override
  State<LiveReactionOverlay> createState() => _LiveReactionOverlayState();
}

class _LiveReactionOverlayState extends State<LiveReactionOverlay> {
  final List<FloatingReaction> _activeReactions = [];
  Timer? _pollTimer;
  DateTime? _lastPollTime;

  @override
  void initState() {
    super.initState();
    if (widget.isOwnStory) {
      _startPolling();
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    _lastPollTime = DateTime.now();
    // Poll every 2 seconds for new reactions
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      _fetchNewReactions();
    });
  }

  Future<void> _fetchNewReactions() async {
    // TODO: Implement API call to get reactions since _lastPollTime
    // For now, this is a placeholder
    // You would call your StoryReactionsService here
    _lastPollTime = DateTime.now();
  }

  void addReaction(String emoji, String? username) {
    if (!mounted) return;
    
    final random = math.Random();
    final startX = random.nextDouble() * MediaQuery.of(context).size.width * 0.8;
    
    setState(() {
      _activeReactions.add(
        FloatingReaction(
          emoji: emoji,
          username: username,
          startX: startX,
          onComplete: () {
            setState(() {
              _activeReactions.removeWhere((r) => r.emoji == emoji && r.startX == startX);
            });
          },
        ),
      );
    });

    // Auto-remove after animation completes
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) {
        setState(() {
          _activeReactions.removeWhere((r) => r.emoji == emoji && r.startX == startX);
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isOwnStory || _activeReactions.isEmpty) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: Stack(
        children: _activeReactions.map((reaction) => reaction).toList(),
      ),
    );
  }
}

class FloatingReaction extends StatefulWidget {
  final String emoji;
  final String? username;
  final double startX;
  final VoidCallback onComplete;

  const FloatingReaction({
    Key? key,
    required this.emoji,
    this.username,
    required this.startX,
    required this.onComplete,
  }) : super(key: key);

  @override
  State<FloatingReaction> createState() => _FloatingReactionState();
}

class _FloatingReactionState extends State<FloatingReaction>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _positionAnimation;
  late Animation<double> _opacityAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<double> _rotationAnimation;
  final math.Random _random = math.Random();

  @override
  void initState() {
    super.initState();
    
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 3000 + _random.nextInt(1000)),
    );

    _positionAnimation = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    ));

    _opacityAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 20.0,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 60.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 20.0,
      ),
    ]).animate(_controller);

    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.5, end: 1.2)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 30.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.2, end: 1.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 20.0,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.8)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 50.0,
      ),
    ]).animate(_controller);

    _rotationAnimation = Tween<double>(
      begin: -0.1 + _random.nextDouble() * 0.2,
      end: -0.2 + _random.nextDouble() * 0.4,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeInOut,
    ));

    _controller.forward().then((_) => widget.onComplete());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Positioned(
          left: widget.startX,
          bottom: screenHeight * _positionAnimation.value - 100,
          child: Opacity(
            opacity: _opacityAnimation.value,
            child: Transform.scale(
              scale: _scaleAnimation.value,
              child: Transform.rotate(
                angle: _rotationAnimation.value,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Emoji
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Text(
                        widget.emoji,
                        style: const TextStyle(fontSize: 32),
                      ),
                    ),
                    
                    // Username (optional)
                    if (widget.username != null && _controller.value < 0.5) ...[
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          widget.username!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}