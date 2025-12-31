import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

class InAppUpdateService {
  static bool _isCheckingForUpdate = false;
  static DateTime? _lastUpdateCheck;
  static const _updateCheckInterval = Duration(hours: 6); // Check every 6 hours

  /// Check for available updates on app launch
  /// Returns true if update is available and handled, false otherwise
  static Future<bool> checkForUpdateOnLaunch(BuildContext context) async {
    // Prevent multiple simultaneous checks
    if (_isCheckingForUpdate) {
      print('⏳ Update check already in progress');
      return false;
    }

    // Throttle update checks (don't check too frequently)
    if (_lastUpdateCheck != null &&
        DateTime.now().difference(_lastUpdateCheck!) < _updateCheckInterval) {
      print('⏭️ Skipping update check - checked recently');
      return false;
    }

    _isCheckingForUpdate = true;
    _lastUpdateCheck = DateTime.now();

    try {
      print('🔍 Checking for in-app updates...');

      // Check for update availability
      final updateInfo = await InAppUpdate.checkForUpdate();

      if (updateInfo.updateAvailability == UpdateAvailability.updateAvailable) {
        print('✅ Update available: ${updateInfo.availableVersionCode}');

        // Determine update priority/urgency
        final isUrgent = updateInfo.immediateUpdateAllowed;
        final isFlexible = updateInfo.flexibleUpdateAllowed;

        if (isUrgent) {
          // Critical update - force immediate update
          print('🚨 CRITICAL UPDATE - Starting immediate update');
          await _performImmediateUpdate(context);
          return true;
        } else if (isFlexible) {
          // Optional update - show flexible update
          print('📱 OPTIONAL UPDATE - Starting flexible update');
          await _performFlexibleUpdate(context);
          return true;
        } else {
          print('⚠️ Update available but not allowed by policy');
          return false;
        }
      } else if (updateInfo.updateAvailability ==
          UpdateAvailability.updateNotAvailable) {
        print('✅ App is up to date');
        return false;
      } else if (updateInfo.updateAvailability ==
          UpdateAvailability.developerTriggeredUpdateInProgress) {
        print('⏳ Update already in progress');
        return true;
      } else {
        print('⚠️ Unknown update availability status');
        return false;
      }
    } catch (e, stack) {
      print('❌ Error checking for updates: $e');
      FirebaseCrashlytics.instance.recordError(
        e,
        stack,
        reason: 'In-app update check failed',
      );
      return false;
    } finally {
      _isCheckingForUpdate = false;
    }
  }

  /// Perform immediate update (blocking, for critical updates)
  static Future<void> _performImmediateUpdate(BuildContext context) async {
    try {
      // Show a loading dialog
      if (context.mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => const AlertDialog(
            title: Text('Critical Update Required'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text(
                  'A critical update is being installed.\nPlease wait...',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        );
      }

      // Start immediate update
      final result = await InAppUpdate.performImmediateUpdate();

      print('📥 Immediate update result: $result');

      // The app will restart automatically after update
      // This code won't be reached if update succeeds
    } catch (e, stack) {
      print('❌ Immediate update failed: $e');
      FirebaseCrashlytics.instance.recordError(
        e,
        stack,
        reason: 'Immediate update failed',
      );

      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        _showUpdateErrorDialog(context, isImmediate: true);
      }
    }
  }

  /// Perform flexible update (non-blocking, user can continue using app)
  static Future<void> _performFlexibleUpdate(BuildContext context) async {
    try {
      // Start flexible update
      final result = await InAppUpdate.startFlexibleUpdate();

      print('📥 Flexible update started: $result');

      if (result == AppUpdateResult.success) {
        // Update downloaded successfully
        print('✅ Update downloaded, showing install prompt');
        
        // Wait a moment before showing completion dialog
        await Future.delayed(const Duration(seconds: 1));

        if (context.mounted) {
          _showInstallUpdateDialog(context);
        }
      } else if (result == AppUpdateResult.userDeniedUpdate) {
        print('⚠️ User cancelled the update');
        if (context.mounted) {
          _showUpdateReminderSnackbar(context);
        }
      } else if (result == AppUpdateResult.inAppUpdateFailed) {
        print('❌ Flexible update failed');
        if (context.mounted) {
          _showUpdateErrorDialog(context, isImmediate: false);
        }
      }
    } catch (e, stack) {
      print('❌ Flexible update error: $e');
      FirebaseCrashlytics.instance.recordError(
        e,
        stack,
        reason: 'Flexible update failed',
      );

      if (context.mounted) {
        _showUpdateErrorDialog(context, isImmediate: false);
      }
    }
  }

  /// Show dialog to install completed flexible update
  static void _showInstallUpdateDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.system_update, color: Colors.green),
            SizedBox(width: 12),
            Text('Update Ready'),
          ],
        ),
        content: const Text(
          'A new version has been downloaded and is ready to install.\n\n'
          'The app will restart to complete the installation.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _showUpdateReminderSnackbar(context);
            },
            child: const Text('Later'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(context).pop();
              try {
                await InAppUpdate.completeFlexibleUpdate();
                // App will restart after this
              } catch (e) {
                print('❌ Failed to complete update: $e');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            child: const Text('Install Now'),
          ),
        ],
      ),
    );
  }

  /// Show error dialog when update fails
  static void _showUpdateErrorDialog(
    BuildContext context, {
    required bool isImmediate,
  }) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red),
            SizedBox(width: 12),
            Text('Update Failed'),
          ],
        ),
        content: Text(
          isImmediate
              ? 'Failed to install the critical update. Please try updating from the Play Store.'
              : 'Failed to download the update. Please check your connection and try again later.',
        ),
        actions: [
          if (!isImmediate)
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          if (isImmediate)
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                // Optionally open Play Store
                // You can add play_store_open functionality here
              },
              child: const Text('Open Play Store'),
            ),
        ],
      ),
    );
  }

  /// Show snackbar reminder for later update
  static void _showUpdateReminderSnackbar(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Update available. Install anytime from Settings.'),
        action: SnackBarAction(
          label: 'Install',
          onPressed: () async {
            try {
              await InAppUpdate.completeFlexibleUpdate();
            } catch (e) {
              print('❌ Failed to complete update: $e');
            }
          },
        ),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  /// Manual update check (can be called from settings)
  static Future<void> checkForUpdateManually(BuildContext context) async {
    // Show loading indicator
    if (context.mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Checking for updates...'),
            ],
          ),
        ),
      );
    }

    try {
      final updateInfo = await InAppUpdate.checkForUpdate();

      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog
      }

      if (updateInfo.updateAvailability == UpdateAvailability.updateAvailable) {
        if (updateInfo.flexibleUpdateAllowed) {
          await _performFlexibleUpdate(context);
        } else if (updateInfo.immediateUpdateAllowed) {
          await _performImmediateUpdate(context);
        }
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('You\'re already on the latest version!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error checking for updates: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}