// widgets/camera_tips_dialog.dart
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CameraTipsDialog extends StatelessWidget {
  const CameraTipsDialog({Key? key}) : super(key: key);

  static const String _shownKey = 'camera_tips_shown';

  /// Show tips dialog only once (first time user opens camera)
  static Future<void> showIfNeeded(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    final hasShown = prefs.getBool(_shownKey) ?? false;

    if (!hasShown && context.mounted) {
      await showDialog(
        context: context,
        builder: (context) => const CameraTipsDialog(),
      );
      await prefs.setBool(_shownKey, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.blue.shade700,
              Colors.purple.shade700,
            ],
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.camera_alt,
                color: Colors.white,
                size: 50,
              ),
            ),
            
            const SizedBox(height: 16),
            
            const Text(
              'Create Amazing Reels!',
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            
            const SizedBox(height: 24),
            
            // Tips
            _buildTip(
              icon: Icons.smartphone_rounded,
              title: 'Hold Vertically',
              description: 'Record in portrait mode for best results',
            ),
            
            const SizedBox(height: 16),
            
            _buildTip(
              icon: Icons.wb_sunny_outlined,
              title: 'Good Lighting',
              description: 'Natural light makes your reels look professional',
            ),
            
            const SizedBox(height: 16),
            
            _buildTip(
              icon: Icons.timer,
              title: 'Keep It Short',
              description: '15-30 seconds is perfect for engagement',
            ),
            
            const SizedBox(height: 16),
            
            _buildTip(
              icon: Icons.edit,
              title: 'Edit Like a Pro',
              description: 'Add music, filters, text and more after recording',
            ),
            
            const SizedBox(height: 24),
            
            // Action buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white, width: 2),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    child: const Text(
                      'Got It!',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            
            const SizedBox(height: 8),
            
            TextButton(
              onPressed: () {
                // Reset the flag to show tips again
                SharedPreferences.getInstance().then((prefs) {
                  prefs.setBool(_shownKey, false);
                });
                Navigator.pop(context);
              },
              child: const Text(
                'Show tips again next time',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTip({
    required IconData icon,
    required String title,
    required String description,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            color: Colors.white,
            size: 24,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                description,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// USAGE: In create_reel_screen.dart initState(), add this:

/*
@override
void initState() {
  super.initState();
  WidgetsBinding.instance.addObserver(this);
  
  // Show tips on first launch
  WidgetsBinding.instance.addPostFrameCallback((_) {
    CameraTipsDialog.showIfNeeded(context);
  });
  
  _initializeCamera();
}
*/