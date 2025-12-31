// widgets/download_progress_overlay.dart
import 'package:flutter/material.dart';

class DownloadProgressOverlay extends StatefulWidget {
  final double progress;
  final bool isComplete;
  final bool hasError;
  final VoidCallback? onDismiss;

  const DownloadProgressOverlay({
    Key? key,
    required this.progress,
    this.isComplete = false,
    this.hasError = false,
    this.onDismiss,
  }) : super(key: key);

  @override
  State<DownloadProgressOverlay> createState() => _DownloadProgressOverlayState();
}

class _DownloadProgressOverlayState extends State<DownloadProgressOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _slideAnimation;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _slideAnimation = Tween<double>(begin: 80, end: 0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _controller.forward();
  }

  @override
  void didUpdateWidget(DownloadProgressOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.isComplete || widget.hasError) && 
        (!oldWidget.isComplete && !oldWidget.hasError)) {
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          _controller.reverse().then((_) {
            widget.onDismiss?.call();
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color getAccentColor() {
      if (widget.hasError) return Colors.red;
      if (widget.isComplete) return Colors.green;
      return Colors.blue;
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _slideAnimation.value),
          child: Opacity(
            opacity: _fadeAnimation.value,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: isDark 
                    ? const Color(0xFF1E1E1E) 
                    : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: getAccentColor().withOpacity(0.3),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: getAccentColor().withOpacity(0.2),
                    blurRadius: 12,
                    spreadRadius: 0,
                    offset: const Offset(0, 4),
                  ),
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  _buildIcon(isDark, getAccentColor()),
                  const SizedBox(width: 12),
                  Expanded(child: _buildProgressSection(isDark, getAccentColor())),
                  const SizedBox(width: 10),
                  _buildStatus(isDark, getAccentColor()),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildIcon(bool isDark, Color accentColor) {
    IconData iconData;
    if (widget.hasError) {
      iconData = Icons.error_outline_rounded;
    } else if (widget.isComplete) {
      iconData = Icons.check_circle_rounded;
    } else {
      iconData = Icons.download_rounded;
    }

    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accentColor.withOpacity(0.8),
            accentColor,
          ],
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(iconData, color: Colors.white, size: 20),
    );
  }

  Widget _buildProgressSection(bool isDark, Color accentColor) {
    String statusText;
    if (widget.hasError) {
      statusText = 'Download Failed';
    } else if (widget.isComplete) {
      statusText = 'Saved to Downloads';
    } else {
      statusText = 'Downloading...';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          statusText,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isDark ? Colors.white : Colors.grey.shade800,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: widget.hasError ? 1.0 : widget.progress.clamp(0.0, 1.0),
            backgroundColor: isDark 
                ? Colors.grey.shade800 
                : Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation<Color>(accentColor),
            minHeight: 4,
          ),
        ),
      ],
    );
  }

  Widget _buildStatus(bool isDark, Color accentColor) {
    if (widget.hasError) {
      return Icon(Icons.close_rounded, color: Colors.red, size: 22);
    }
    if (widget.isComplete) {
      return Icon(Icons.done_rounded, color: Colors.green, size: 22);
    }
    return Text(
      '${(widget.progress * 100).toInt()}%',
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: accentColor,
      ),
    );
  }
}

// Global Download Manager - Singleton pattern
class DownloadManager {
  static final DownloadManager _instance = DownloadManager._internal();
  factory DownloadManager() => _instance;
  DownloadManager._internal();

  OverlayEntry? _overlayEntry;
  double _progress = 0;
  bool _isComplete = false;
  bool _hasError = false;
  VoidCallback? _updateCallback;
  bool _isShowing = false;

  void showDownloadProgress(BuildContext context) {
    // Remove any existing overlay first
    _removeOverlay();
    
    _progress = 0;
    _isComplete = false;
    _hasError = false;
    _isShowing = true;

    _overlayEntry = OverlayEntry(
      builder: (context) => SafeArea(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewPadding.bottom + 16,
            ),
            child: Material(
              color: Colors.transparent,
              child: StatefulBuilder(
                builder: (context, setState) {
                  _updateCallback = () {
                    if (_isShowing) setState(() {});
                  };
                  return DownloadProgressOverlay(
                    progress: _progress,
                    isComplete: _isComplete,
                    hasError: _hasError,
                    onDismiss: _removeOverlay,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    try {
      Overlay.of(context).insert(_overlayEntry!);
    } catch (e) {
      print('Error showing download overlay: $e');
      _isShowing = false;
    }
  }

  void updateProgress(double progress) {
    if (!_isShowing) return;
    _progress = progress.clamp(0.0, 1.0);
    _updateCallback?.call();
  }

  void completeDownload() {
    if (!_isShowing) return;
    _isComplete = true;
    _hasError = false;
    _progress = 1.0;
    _updateCallback?.call();
  }

  void showError() {
    if (!_isShowing) return;
    _hasError = true;
    _isComplete = false;
    _updateCallback?.call();
  }

  void _removeOverlay() {
    _isShowing = false;
    _overlayEntry?.remove();
    _overlayEntry = null;
    _updateCallback = null;
  }

  void dismiss() {
    _removeOverlay();
  }
}