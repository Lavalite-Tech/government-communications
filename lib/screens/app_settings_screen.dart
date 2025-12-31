// screens/app_settings_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import '../services/online_status_service.dart';

class AppSettingsScreen extends StatelessWidget {
  const AppSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        elevation: 0,
      ),
      body: ListView(
        children: [
          // Theme Section
          _buildSectionHeader('Appearance', isDark),
          _buildThemeSelector(context, themeProvider, isDark),
          
          const SizedBox(height: 24),
          
          // Privacy Section
          _buildSectionHeader('Privacy', isDark),
          _buildOnlineStatusToggle(context, isDark),
          
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: isDark ? Colors.grey[400] : Colors.grey[700],
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildThemeSelector(BuildContext context, ThemeProvider themeProvider, bool isDark) {
    return Column(
      children: [
        _buildThemeOption(
          context,
          themeProvider,
          isDark,
          'Standard',
          'Classic black and white',
          AppThemeMode.standard,
          Icons.brightness_6,
          [Colors.black, Colors.white],
        ),
        _buildThemeOption(
          context,
          themeProvider,
          isDark,
          'Glassmorphism',
          'Modern frosted glass effect',
          AppThemeMode.glassmorphism,
          Icons.blur_on,
          [const Color(0xFF6366F1), const Color(0xFF8B5CF6)],
        ),
        _buildThemeOption(
          context,
          themeProvider,
          isDark,
          'Calm',
          'Peaceful and serene colors',
          AppThemeMode.calm,
          Icons.spa,
          [const Color(0xFF7C9885), const Color(0xFFB4C7C9)],
        ),
        _buildThemeOption(
          context,
          themeProvider,
          isDark,
          'Nature',
          'Inspired by the outdoors',
          AppThemeMode.nature,
          Icons.forest,
          [const Color(0xFF4A7C59), const Color(0xFF8B9D77)],
        ),
        _buildThemeOption(
          context,
          themeProvider,
          isDark,
          'Ocean',
          'Professional deep blue',
          AppThemeMode.ocean,
          Icons.waves,
          [const Color(0xFF2C6E8E), const Color(0xFF5B9DBD)],
        ),
        _buildThemeOption(
          context,
          themeProvider,
          isDark,
          'Sunset',
          'Professional warm tones',
          AppThemeMode.sunset,
          Icons.wb_twilight,
          [const Color(0xFFD97643), const Color(0xFFE8A75D)],
        ),
      ],
    );
  }

  Widget _buildThemeOption(
    BuildContext context,
    ThemeProvider themeProvider,
    bool isDark,
    String name,
    String description,
    AppThemeMode mode,
    IconData icon,
    List<Color> colors,
  ) {
    final isSelected = themeProvider.themeMode == mode;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[850] : Colors.grey[100],
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected
              ? colors[0]
              : (isDark ? Colors.grey[800]! : Colors.grey[300]!),
          width: isSelected ? 2 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => themeProvider.setThemeMode(mode),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Theme Icon with Gradient
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: colors,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    icon,
                    color: Colors.white,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 16),
                // Theme Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                // Dark/Light Toggle
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildModeButton(
                      context,
                      Icons.light_mode,
                      !themeProvider.isDarkMode && isSelected,
                      () {
                        if (isSelected) themeProvider.setTheme(false);
                      },
                      isDark,
                    ),
                    const SizedBox(width: 8),
                    _buildModeButton(
                      context,
                      Icons.dark_mode,
                      themeProvider.isDarkMode && isSelected,
                      () {
                        if (isSelected) themeProvider.setTheme(true);
                      },
                      isDark,
                    ),
                  ],
                ),
                if (isSelected) ...[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.check_circle,
                    color: colors[0],
                    size: 24,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildModeButton(
    BuildContext context,
    IconData icon,
    bool isActive,
    VoidCallback onTap,
    bool isDark,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isActive
              ? (isDark ? Colors.white.withOpacity(0.2) : Colors.black.withOpacity(0.1))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isActive
                ? (isDark ? Colors.white : Colors.black)
                : (isDark ? Colors.grey[700]! : Colors.grey[400]!),
            width: 1,
          ),
        ),
        child: Icon(
          icon,
          size: 18,
          color: isActive
              ? (isDark ? Colors.white : Colors.black)
              : (isDark ? Colors.grey[600] : Colors.grey[500]),
        ),
      ),
    );
  }

  Widget _buildOnlineStatusToggle(BuildContext context, bool isDark) {
    return Consumer<OnlineStatusService>(
      builder: (context, onlineService, child) {
        return Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: isDark ? Colors.grey[850] : Colors.grey[100],
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: onlineService.isOnline
                              ? [Colors.green[400]!, Colors.green[600]!]
                              : [Colors.grey[400]!, Colors.grey[600]!],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        onlineService.isOnline
                            ? Icons.online_prediction
                            : Icons.offline_bolt,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Online Status',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            onlineService.isOnline
                                ? 'You appear online to others'
                                : 'You appear offline to others',
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark ? Colors.grey[400] : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: onlineService.isOnline,
                      onChanged: (value) {
                        if (value) {
                          onlineService.initialize();
                        } else {
                          onlineService.setOffline();
                        }
                      },
                      activeColor: Colors.green,
                    ),
                  ],
                ),
                
                // Status Debug Info (can be removed in production)
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.black.withOpacity(0.3)
                        : Colors.white.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDark ? Colors.grey[800]! : Colors.grey[300]!,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Status Details',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.grey[400] : Colors.grey[700],
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildDebugRow(
                        'Status',
                        onlineService.isOnline ? '🟢 Online' : '🔴 Offline',
                        isDark,
                      ),
                      _buildDebugRow(
                        'Initialized',
                        onlineService.isInitialized ? 'Yes' : 'No',
                        isDark,
                      ),
                      _buildDebugRow(
                        'Updates',
                        '${onlineService.updateCount}',
                        isDark,
                      ),
                      if (onlineService.lastOnlineUpdate != null)
                        _buildDebugRow(
                          'Last Update',
                          _formatDateTime(onlineService.lastOnlineUpdate!),
                          isDark,
                        ),
                      if (onlineService.lastError != null)
                        _buildDebugRow(
                          'Last Error',
                          onlineService.lastError!,
                          isDark,
                          isError: true,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDebugRow(String label, String value, bool isDark, {bool isError = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              '$label:',
              style: TextStyle(
                fontSize: 11,
                color: isDark ? Colors.grey[500] : Colors.grey[600],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: isError
                    ? Colors.red
                    : (isDark ? Colors.grey[300] : Colors.grey[800]),
              ),
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inSeconds < 60) {
      return '${difference.inSeconds}s ago';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }
}