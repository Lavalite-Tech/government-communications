import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../providers/chat_settings_provider.dart';
import '../providers/auth_provider.dart';
import '../models/chat_settings_model.dart';
import '../widgets/background_selector.dart';

class ChatSettingsScreen extends StatefulWidget {
  const ChatSettingsScreen({super.key});

  @override
  State<ChatSettingsScreen> createState() => _ChatSettingsScreenState();
}

class _ChatSettingsScreenState extends State<ChatSettingsScreen> with SingleTickerProviderStateMixin {
  final ImagePicker _imagePicker = ImagePicker();
  bool _isInitialized = false;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _animationController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isInitialized) {
      _initializeSettings();
      _isInitialized = true;
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _initializeSettings() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final settingsProvider = Provider.of<ChatSettingsProvider>(context, listen: false);
    final userId = authProvider.user?['id']?.toString();
    
    if (userId != null && !settingsProvider.isInitialized) {
      settingsProvider.initialize(userId);
    }
  }

  Future<void> _pickBackgroundImage() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 80,
      );

      if (image != null && mounted) {
        // Copy image to permanent location
        final appDir = await getApplicationDocumentsDirectory();
        final fileName = 'chat_background_${DateTime.now().millisecondsSinceEpoch}.jpg';
        final permanentPath = '${appDir.path}/$fileName';
        
        // Copy the file
        final File tempFile = File(image.path);
        final File permanentFile = await tempFile.copy(permanentPath);
        
        print('Background image saved to: $permanentPath');
        print('File exists: ${await permanentFile.exists()}');
        
        final settingsProvider = Provider.of<ChatSettingsProvider>(context, listen: false);
        await settingsProvider.updateBackgroundSettings(
          useCustomBackground: true,
          backgroundImagePath: permanentPath,
        );
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Background image updated'),
              backgroundColor: Colors.green.shade600,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          );
        }
      }
    } catch (e) {
      print('Error picking background image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to pick image: $e'),
            backgroundColor: Colors.red.shade600,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  void _showColorPickerDialog({
  required Color currentColor,
  required Function(Color) onColorChanged,
  required String title,
}) {
  Color selectedColor = currentColor;
  
  showDialog(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          title,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: SingleChildScrollView(
          child: ColorPickerGrid(
            currentColor: selectedColor,
            onColorChanged: (color) {
              setState(() {
                selectedColor = color;
              });
              // Call the callback immediately for real-time updates
              onColorChanged(color);
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Done',
              style: TextStyle(color: Theme.of(context).colorScheme.primary),
            ),
          ),
        ],
      ),
    ),
  );
}

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: isDark
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0A0A0A),
                    Color(0xFF1A1A2E),
                    Color(0xFF16213E),
                  ],
                )
              : const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFF8FAFC),
                    Color(0xFFE2E8F0),
                    Color(0xFFCBD5E1),
                  ],
                ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Custom AppBar
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.arrow_back,
                        color: theme.colorScheme.onSurface,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Chat Settings',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onSurface,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: Icon(
                        Icons.restore,
                        color: theme.colorScheme.onSurface,
                      ),
                      onPressed: _showResetDialog,
                      tooltip: 'Reset to Defaults',
                    ),
                  ],
                ),
              ),
              
              // Main Content
              Expanded(
                child: FadeTransition(
                  opacity: _fadeAnimation,
                  child: Consumer<ChatSettingsProvider>(
                    builder: (context, settingsProvider, child) {
                      final settings = settingsProvider.currentSettings;
                      return ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          // Background Settings
                          _buildModernCard(
                            title: 'Chat Background',
                            icon: Icons.wallpaper,
                            child: Column(
                              children: [
                                // Background Preview with "Choose" button
                                if (settings.useCustomBackground && settings.backgroundImagePath != null) 
                                  Column(
                                    children: [
                                      // Background Preview
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(16),
                                        child: Container(
                                          height: 150,
                                          decoration: BoxDecoration(
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withOpacity(0.2),
                                                blurRadius: 10,
                                                offset: const Offset(0, 4),
                                              ),
                                            ],
                                          ),
                                          child: Stack(
                                            children: [
                                              // Background image (asset or file)
                                              settings.backgroundImagePath!.startsWith('assets/')
                                                ? Image.asset(
                                                    settings.backgroundImagePath!,
                                                    width: double.infinity,
                                                    height: 150,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (context, error, stackTrace) {
                                                      return Container(
                                                        color: Colors.grey,
                                                        child: const Center(
                                                          child: Icon(Icons.error),
                                                        ),
                                                      );
                                                    },
                                                  )
                                                : Image.file(
                                                    File(settings.backgroundImagePath!),
                                                    width: double.infinity,
                                                    height: 150,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (context, error, stackTrace) {
                                                      return Container(
                                                        color: Colors.grey,
                                                        child: const Center(
                                                          child: Icon(Icons.error),
                                                        ),
                                                      );
                                                    },
                                                  ),
                                              Container(
                                                color: Colors.black.withOpacity(settings.backgroundOpacity),
                                              ),
                                              const Center(
                                                child: Text(
                                                  'Background Preview',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                      
                                      // Background Opacity
                                      Text(
                                        'Overlay Darkness',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Icon(Icons.brightness_high, 
                                            color: theme.colorScheme.onSurface.withOpacity(0.6),
                                            size: 20,
                                          ),
                                          Expanded(
                                            child: SliderTheme(
                                              data: SliderTheme.of(context).copyWith(
                                                activeTrackColor: theme.colorScheme.primary,
                                                inactiveTrackColor: theme.colorScheme.onSurface.withOpacity(0.2),
                                                thumbColor: theme.colorScheme.primary,
                                                overlayColor: theme.colorScheme.primary.withOpacity(0.2),
                                                trackHeight: 4,
                                              ),
                                              child: Slider(
                                                value: settings.backgroundOpacity,
                                                min: 0.1,
                                                max: 0.8,
                                                divisions: 7,
                                                label: '${(settings.backgroundOpacity * 100).round()}%',
                                                onChanged: (value) {
                                                  settingsProvider.updateBackgroundSettings(
                                                    backgroundOpacity: value,
                                                  );
                                                },
                                              ),
                                            ),
                                          ),
                                          Icon(Icons.brightness_low,
                                            color: theme.colorScheme.onSurface.withOpacity(0.6),
                                            size: 20,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 16),
                                      
                                      // Action Buttons
                                      Row(
                                        children: [
                                          Expanded(
                                            child: _buildActionButton(
                                              icon: Icons.collections,
                                              label: 'Choose',
                                              onPressed: () async {
                                                await showModalBottomSheet(
                                                  context: context,
                                                  backgroundColor: Colors.transparent,
                                                  isScrollControlled: true,
                                                  builder: (context) => BackgroundSelector(
                                                    currentBackground: settings.backgroundImagePath,
                                                    onBackgroundSelected: (selectedPath) async {
                                                      if (selectedPath == null) {
                                                        // Remove background (use gradient)
                                                        await settingsProvider.updateBackgroundSettings(
                                                          useCustomBackground: false,
                                                          backgroundImagePath: null,
                                                        );
                                                      } else {
                                                        // Apply selected background
                                                        await settingsProvider.updateBackgroundSettings(
                                                          useCustomBackground: true,
                                                          backgroundImagePath: selectedPath,
                                                        );
                                                      }
                                                      if (mounted) {
                                                        ScaffoldMessenger.of(context).showSnackBar(
                                                          SnackBar(
                                                            content: Text(
                                                              selectedPath == null 
                                                                ? 'Background removed' 
                                                                : 'Background updated',
                                                            ),
                                                            backgroundColor: Colors.green.shade600,
                                                            behavior: SnackBarBehavior.floating,
                                                            shape: RoundedRectangleBorder(
                                                              borderRadius: BorderRadius.circular(12),
                                                            ),
                                                          ),
                                                        );
                                                      }
                                                    },
                                                  ),
                                                );
                                              },
                                              gradient: LinearGradient(
                                                colors: [
                                                  theme.colorScheme.primary,
                                                  theme.colorScheme.primary.withOpacity(0.7),
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Expanded(
                                            child: _buildActionButton(
                                              icon: Icons.photo_library,
                                              label: 'Custom',
                                              onPressed: _pickBackgroundImage,
                                              gradient: LinearGradient(
                                                colors: [
                                                  Colors.purple,
                                                  Colors.purple.withOpacity(0.7),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  )
                                else
                                  // No background selected - show button to choose one
                                  Column(
                                    children: [
                                      Container(
                                        height: 150,
                                        decoration: BoxDecoration(
                                          gradient: isDark
                                              ? const LinearGradient(
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                  colors: [
                                                    Color(0xFF0A0A0A),
                                                    Color(0xFF1A1A2E),
                                                    Color(0xFF16213E),
                                                  ],
                                                )
                                              : const LinearGradient(
                                                  begin: Alignment.topLeft,
                                                  end: Alignment.bottomRight,
                                                  colors: [
                                                    Color(0xFFF8FAFC),
                                                    Color(0xFFE2E8F0),
                                                    Color(0xFFCBD5E1),
                                                  ],
                                                ),
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        child: const Center(
                                          child: Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.wallpaper, size: 48, color: Colors.white54),
                                              SizedBox(height: 8),
                                              Text(
                                                'No Background Selected',
                                                style: TextStyle(
                                                  color: Colors.white70,
                                                  fontSize: 16,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      _buildActionButton(
                                        icon: Icons.add_photo_alternate,
                                        label: 'Choose Background',
                                        onPressed: () async {
                                          await showModalBottomSheet(
                                            context: context,
                                            backgroundColor: Colors.transparent,
                                            isScrollControlled: true,
                                            builder: (context) => BackgroundSelector(
                                              currentBackground: settings.backgroundImagePath,
                                              onBackgroundSelected: (selectedPath) async {
                                                if (selectedPath != null) {
                                                  await settingsProvider.updateBackgroundSettings(
                                                    useCustomBackground: true,
                                                    backgroundImagePath: selectedPath,
                                                  );
                                                  if (mounted) {
                                                    ScaffoldMessenger.of(context).showSnackBar(
                                                      SnackBar(
                                                        content: const Text('Background updated'),
                                                        backgroundColor: Colors.green.shade600,
                                                        behavior: SnackBarBehavior.floating,
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius: BorderRadius.circular(12),
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                }
                                              },
                                            ),
                                          );
                                        },
                                        gradient: LinearGradient(
                                          colors: [
                                            theme.colorScheme.primary,
                                            theme.colorScheme.primary.withOpacity(0.7),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                          
                          const SizedBox(height: 16),
                          
                          // Bubble Colors
                          _buildModernCard(
                            title: 'Bubble Colors',
                            icon: Icons.palette,
                            child: Column(
                              children: [
                                _buildColorPickerTile(
                                  title: 'My Bubble Color',
                                  currentColor: settings.senderBubbleColor,
                                  onTap: () => _showColorPickerDialog(
                                    currentColor: settings.senderBubbleColor,
                                    onColorChanged: (color) async {
                                      await settingsProvider.updateBubbleColors(
                                        senderBubbleColor: color,
                                        receiverBubbleColor: settings.receiverBubbleColor,
                                        senderTextColor: _getContrastTextColor(color),
                                        receiverTextColor: settings.receiverTextColor,
                                      );
                                    },
                                    title: 'Choose Your Bubble Color',
                                  ),
                                ),
                                
                                const SizedBox(height: 12),
                                
                                _buildColorPickerTile(
                                  title: 'Their Bubble Color',
                                  currentColor: settings.receiverBubbleColor,
                                  onTap: () => _showColorPickerDialog(
                                    currentColor: settings.receiverBubbleColor,
                                    onColorChanged: (color) async {
                                      await settingsProvider.updateBubbleColors(
                                        senderBubbleColor: settings.senderBubbleColor,
                                        receiverBubbleColor: color,
                                        senderTextColor: settings.senderTextColor,
                                        receiverTextColor: _getContrastTextColor(color),
                                      );
                                    },
                                    title: 'Choose Their Bubble Color',
                                  ),
                                ),
                                
                                const SizedBox(height: 20),
                                Text(
                                  'Preview',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _buildBubblePreview(settings),
                              ],
                            ),
                          ),
                          
                          const SizedBox(height: 16),
                          
                          // Message Styling
                          _buildModernCard(
                            title: 'Message Styling',
                            icon: Icons.format_paint,
                            child: Column(
                              children: [
                                // Bubble Style
                                _buildDropdownField(
                                  label: 'Bubble Style',
                                  value: settings.bubbleStyle,
                                  items: const [
                                    {'value': 'rounded', 'label': 'Rounded'},
                                    {'value': 'square', 'label': 'Square'},
                                    {'value': 'custom', 'label': 'Chat Tail'},
                                  ],
                                  onChanged: (value) async {
                                    if (value != null) {
                                      await settingsProvider.updateAppearanceSettings(
                                        bubbleStyle: value,
                                      );
                                    }
                                  },
                                ),
                                
                                const SizedBox(height: 20),
                                
                                // Font Size
                                Text(
                                  'Font Size',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Text(
                                      'A',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: theme.colorScheme.onSurface.withOpacity(0.6),
                                      ),
                                    ),
                                    Expanded(
                                      child: SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          activeTrackColor: theme.colorScheme.primary,
                                          inactiveTrackColor: theme.colorScheme.onSurface.withOpacity(0.2),
                                          thumbColor: theme.colorScheme.primary,
                                          overlayColor: theme.colorScheme.primary.withOpacity(0.2),
                                          trackHeight: 4,
                                        ),
                                        child: Slider(
                                          value: settings.fontSize,
                                          min: 12.0,
                                          max: 24.0,
                                          divisions: 12,
                                          label: settings.fontSize.round().toString(),
                                          onChanged: (value) async {
                                            await settingsProvider.updateAppearanceSettings(
                                              fontSize: value,
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                    Text(
                                      'A',
                                      style: TextStyle(
                                        fontSize: 24,
                                        color: theme.colorScheme.onSurface.withOpacity(0.6),
                                      ),
                                    ),
                                  ],
                                ),
                                
                                const SizedBox(height: 16),
                                
                                // Font Family
                                _buildDropdownField(
                                  label: 'Font Family',
                                  value: settings.fontFamily,
                                  items: const [
                                    {'value': 'Roboto', 'label': 'Roboto'},
                                    {'value': 'Arial', 'label': 'Arial'},
                                    {'value': 'Helvetica', 'label': 'Helvetica'},
                                    {'value': 'Times New Roman', 'label': 'Times New Roman'},
                                    {'value': 'Courier New', 'label': 'Courier New'},
                                  ],
                                  onChanged: (value) async {
                                    if (value != null) {
                                      await settingsProvider.updateAppearanceSettings(
                                        fontFamily: value,
                                      );
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                          
                          const SizedBox(height: 16),
                          
                          // Notifications
                          _buildModernCard(
                            title: 'Notifications',
                            icon: Icons.notifications_outlined,
                            child: Column(
                              children: [
                                _buildSwitchTile(
                                  title: 'Message Sound',
                                  subtitle: 'Play sound for new messages',
                                  value: settings.enableMessageSound,
                                  onChanged: (value) async {
                                    await settingsProvider.updateNotificationSettings(
                                      enableMessageSound: value,
                                    );
                                  },
                                ),
                                const SizedBox(height: 8),
                                _buildSwitchTile(
                                  title: 'Vibration',
                                  subtitle: 'Vibrate on new messages',
                                  value: settings.enableVibration,
                                  onChanged: (value) async {
                                    await settingsProvider.updateNotificationSettings(
                                      enableVibration: value,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          
                          const SizedBox(height: 32),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModernCard({
    required String title,
    required IconData icon,
    required Widget child,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withOpacity(isDark ? 0.3 : 0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.colorScheme.onSurface.withOpacity(0.1),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  icon,
                  color: theme.colorScheme.primary,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                title,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }

  Widget _buildSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required Function(bool) onChanged,
  }) {
    final theme = Theme.of(context);
    
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withOpacity(0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: theme.colorScheme.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildColorPickerTile({
    required String title,
    required Color currentColor,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface.withOpacity(0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: currentColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: theme.colorScheme.onSurface.withOpacity(0.2),
                  width: 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: currentColor.withOpacity(0.4),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: theme.colorScheme.onSurface.withOpacity(0.4),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDropdownField({
    required String label,
    required String value,
    required List<Map<String, String>> items,
    required Function(String?) onChanged,
  }) {
    final theme = Theme.of(context);
    
    return DropdownButtonFormField<String>(
      value: value,
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: theme.colorScheme.surface.withOpacity(0.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: theme.colorScheme.onSurface.withOpacity(0.1),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: theme.colorScheme.primary,
            width: 2,
          ),
        ),
        labelStyle: TextStyle(
          color: theme.colorScheme.onSurface.withOpacity(0.6),
        ),
      ),
      dropdownColor: theme.colorScheme.surface,
      style: TextStyle(
        color: theme.colorScheme.onSurface,
        fontSize: 16,
      ),
      items: items.map((item) {
        return DropdownMenuItem<String>(
          value: item['value'],
          child: Text(item['label']!),
        );
      }).toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    required LinearGradient gradient,
  }) {
    return Container(
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: gradient.colors.first.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBubblePreview(ChatSettings settings) {
    return Column(
      children: [
        // Sender bubble preview
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.6,
            ),
            decoration: BoxDecoration(
              color: settings.senderBubbleColor,
              borderRadius: _getBubbleRadius(settings.bubbleStyle, true),
              boxShadow: [
                BoxShadow(
                  color: settings.senderBubbleColor.withOpacity(0.3),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              'Hello! 👋',
              style: TextStyle(
                color: settings.senderTextColor,
                fontSize: settings.fontSize,
                fontFamily: settings.fontFamily,
              ),
            ),
          ),
        ),
        
        // Receiver bubble preview
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.6,
            ),
            decoration: BoxDecoration(
              color: settings.receiverBubbleColor,
              borderRadius: _getBubbleRadius(settings.bubbleStyle, false),
              boxShadow: [
                BoxShadow(
                  color: settings.receiverBubbleColor.withOpacity(0.3),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Text(
              'Hi there! 😊',
              style: TextStyle(
                color: settings.receiverTextColor,
                fontSize: settings.fontSize,
                fontFamily: settings.fontFamily,
              ),
            ),
          ),
        ),
      ],
    );
  }

  BorderRadius _getBubbleRadius(String style, bool isSender) {
    switch (style) {
      case 'square':
        return BorderRadius.circular(4);
      case 'custom':
        return BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: isSender ? const Radius.circular(16) : const Radius.circular(4),
          bottomRight: isSender ? const Radius.circular(4) : const Radius.circular(16),
        );
      case 'rounded':
      default:
        return BorderRadius.circular(16);
    }
  }

  Color _getContrastTextColor(Color backgroundColor) {
    final luminance = backgroundColor.computeLuminance();
    return luminance > 0.5 ? Colors.black : Colors.white;
  }

  void _showResetDialog() {
    final theme = Theme.of(context);
    final settingsProvider = Provider.of<ChatSettingsProvider>(context, listen: false);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: theme.colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Reset Settings',
          style: TextStyle(
            color: theme.colorScheme.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Are you sure you want to reset all chat settings to default?',
          style: TextStyle(
            color: theme.colorScheme.onSurface.withOpacity(0.8),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.6)),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await settingsProvider.resetToDefaults();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('Settings reset to default'),
                    backgroundColor: Colors.green.shade600,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
  }
}

// Enhanced Color Picker Grid Widget
class ColorPickerGrid extends StatelessWidget {
  final Color currentColor;
  final Function(Color) onColorChanged;

  const ColorPickerGrid({
    super.key,
    required this.currentColor,
    required this.onColorChanged,
  });

  static final List<Color> _colors = [
    const Color(0xFF007AFF), // iOS Blue
    const Color(0xFF5856D6), // Purple
    const Color(0xFFAF52DE), // Violet
    const Color(0xFFFF2D55), // Pink
    const Color(0xFFFF3B30), // Red
    const Color(0xFFFF9500), // Orange
    const Color(0xFFFFCC00), // Yellow
    const Color(0xFF34C759), // Green
    const Color(0xFF00C7BE), // Teal
    const Color(0xFF32ADE6), // Light Blue
    const Color(0xFF5AC8FA), // Cyan
    Colors.indigo,
    Colors.deepPurple,
    Colors.pink.shade400,
    Colors.red.shade600,
    Colors.deepOrange,
    Colors.amber,
    Colors.lime,
    Colors.lightGreen,
    Colors.teal.shade600,
    Colors.cyan.shade600,
    const Color(0xFF8E8E93), // Gray
    const Color(0xFF636366), // Dark Gray
    Colors.black,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Container(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: _colors.map((color) {
          final isSelected = currentColor.value == color.value;
          
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onColorChanged(color);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected 
                      ? theme.colorScheme.primary
                      : Colors.transparent,
                  width: 3,
                ),
                boxShadow: [
                  if (isSelected)
                    BoxShadow(
                      color: color.withOpacity(0.5),
                      blurRadius: 8,
                      spreadRadius: 2,
                    ),
                ],
              ),
              child: isSelected
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 24,
                    )
                  : null,
            ),
          );
        }).toList(),
      ),
    );
  }
}