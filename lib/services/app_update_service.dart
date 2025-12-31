// services/app_update_service.dart - Simple version without in_app_update
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

class AppUpdateService {
  static const String _lastUpdateCheckKey = 'last_update_check';
  static const Duration _checkInterval = Duration(hours: 24);
  static const String versionCheckUrl = 'https://mash.lethuhambo.co.za/api/app/version';
  static const String playStoreUrl = 'https://play.google.com/store/apps/details?id=com.lavalite.mash_social_media';

  /// Check for app updates
  static Future<void> checkForUpdate(BuildContext context, {bool forceCheck = false}) async {
    try {
      if (!forceCheck && !await _shouldCheckForUpdate()) {
        return;
      }

      final packageInfo = await PackageInfo.fromPlatform();
      final currentBuildNumber = int.parse(packageInfo.buildNumber);
      
      final response = await http.get(
        Uri.parse(versionCheckUrl),
        headers: {'Accept': 'application/json'},
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        
        String latestVersion;
        int latestBuildNumber;
        
        if (data['status'] == 'success') {
          latestVersion = data['data']['version'] as String;
          latestBuildNumber = data['data']['build_number'] as int;
        } else {
          latestVersion = data['version'] as String;
          latestBuildNumber = data['build_number'] as int;
        }
        
        if (latestBuildNumber > currentBuildNumber && context.mounted) {
          _showUpdateDialog(context, packageInfo.version, latestVersion);
        }
      }
      
      await _saveLastCheckTime();
    } catch (e) {
      debugPrint('❌ Error checking for update: $e');
    }
  }

  static Future<void> _showUpdateDialog(
    BuildContext context,
    String currentVersion,
    String latestVersion,
  ) async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.system_update, color: Colors.blue),
            SizedBox(width: 12),
            Text('Update Available'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('A new version is available!'),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Current:'),
                Text(currentVersion, style: const TextStyle(fontWeight: FontWeight.bold)),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Latest:'),
                Text(latestVersion, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Later'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              launchUrl(Uri.parse(playStoreUrl), mode: LaunchMode.externalApplication);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  static Future<bool> _shouldCheckForUpdate() async {
    final prefs = await SharedPreferences.getInstance();
    final lastCheck = prefs.getInt(_lastUpdateCheckKey);
    if (lastCheck == null) return true;
    final difference = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(lastCheck));
    return difference >= _checkInterval;
  }

  static Future<void> _saveLastCheckTime() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_lastUpdateCheckKey, DateTime.now().millisecondsSinceEpoch);
  }
}