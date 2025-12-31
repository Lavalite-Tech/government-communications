import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Unique pulsating online indicator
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

/// Unique typing indicator with floating dots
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

/// Unique arc-based message status indicator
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

enum MessageStatusType {
  sending,
  sent,
  delivered,
  read,
}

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
        paint.color = color;
        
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
        paint.color = Colors.cyan;
        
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

/// Animated status change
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
  }

  @override
  void didUpdateWidget(AnimatedMessageStatus oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status != widget.status) {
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

/// Helper function





// Helper function to convert message timestamps to status
MessageStatusType getMessageStatus(
  bool isMe,
  DateTime? deliveredAt,
  DateTime? readAt,
) {
  if (!isMe) {
    return MessageStatusType.sent; // Don't show status for received messages
  }
  
  if (readAt != null) {
    return MessageStatusType.read;
  } else if (deliveredAt != null) {
    return MessageStatusType.delivered;
  } else {
    return MessageStatusType.sent;
  }
}