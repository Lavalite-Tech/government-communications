// Swipeable Message Widget - Fixed version

import 'package:flutter/material.dart';

class SwipeableMessageWidget extends StatefulWidget {
  final Widget child;
  final bool isMe;
  final VoidCallback onSwipeComplete;
  final VoidCallback? onLongPress;

  const SwipeableMessageWidget({
    Key? key,
    required this.child,
    required this.isMe,
    required this.onSwipeComplete,
    this.onLongPress,
  }) : super(key: key);

  @override
  _SwipeableMessageWidgetState createState() => _SwipeableMessageWidgetState();
}

class _SwipeableMessageWidgetState extends State<SwipeableMessageWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<Offset> _animation;
  double _dragExtent = 0;
  bool _dragUnderway = false;
  double _containerWidth = 0; // ✅ ADD THIS to store width
  
  static const double _kSwipeThreshold = 80.0;
  static const double _kMaxSwipe = 100.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _animation = Tween<Offset>(
      begin: Offset.zero,
      end: Offset.zero,
    ).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleDragStart(DragStartDetails details) {
    _dragUnderway = true;
    _controller.stop();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!_dragUnderway) return;

    final delta = details.primaryDelta ?? 0;
    final direction = widget.isMe ? -1 : 1;
    
    setState(() {
      _dragExtent += delta * direction;
      _dragExtent = _dragExtent.clamp(0.0, _kMaxSwipe);
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_dragUnderway) return;
    
    _dragUnderway = false;

    if (_dragExtent >= _kSwipeThreshold) {
      // Trigger reply
      widget.onSwipeComplete();
      _animateToReset();
    } else {
      // Reset position
      _animateToReset();
    }
  }

  void _animateToReset() {
    // ✅ FIX: Use stored width instead of context.size
    if (_containerWidth == 0) return; // Safety check
    
    _animation = Tween<Offset>(
      begin: Offset(_dragExtent / _containerWidth, 0),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    ));

    _controller.forward(from: 0).then((_) {
      if (mounted) {
        setState(() {
          _dragExtent = 0;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // ✅ FIX: Use LayoutBuilder to get the width safely
    return LayoutBuilder(
      builder: (context, constraints) {
        // Store the width for use in calculations
        _containerWidth = constraints.maxWidth;
        
        final direction = widget.isMe ? -1 : 1;
        final offset = Offset(_dragExtent / _containerWidth * direction, 0);
        final replyIconOpacity = (_dragExtent / _kSwipeThreshold).clamp(0.0, 1.0);

        return GestureDetector(
          onHorizontalDragStart: _handleDragStart,
          onHorizontalDragUpdate: _handleDragUpdate,
          onHorizontalDragEnd: _handleDragEnd,
          onLongPress: widget.onLongPress,
          child: Stack(
            alignment: widget.isMe ? Alignment.centerLeft : Alignment.centerRight,
            children: [
              // Reply icon that appears during swipe
              Positioned(
                left: widget.isMe ? null : 20,
                right: widget.isMe ? 20 : null,
                child: Opacity(
                  opacity: replyIconOpacity,
                  child: Icon(
                    Icons.reply_rounded,
                    color: Colors.white.withOpacity(0.7),
                    size: 24,
                  ),
                ),
              ),
              // Message content
              AnimatedBuilder(
                animation: _controller,
                builder: (context, child) {
                  // ✅ FIX: Calculate offset properly using stored width
                  final animatedOffset = _dragUnderway 
                      ? offset 
                      : Offset(_animation.value.dx * _containerWidth, _animation.value.dy);
                  
                  return Transform.translate(
                    offset: animatedOffset,
                    child: child,
                  );
                },
                child: widget.child,
              ),
            ],
          ),
        );
      },
    );
  }
}