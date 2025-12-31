import 'dart:ui';

import 'package:flutter/foundation.dart';
import '../services/chat_settings_service.dart';
import '../models/chat_settings_model.dart';

class ChatSettingsProvider with ChangeNotifier {
  final ChatSettingsService _settingsService = ChatSettingsService();
  ChatSettings _currentSettings = ChatSettings.defaultSettings();
  bool _isInitialized = false;
  String? _currentUserId;

  ChatSettings get currentSettings => _currentSettings;
  bool get isInitialized => _isInitialized;

  // Default background path
  static const String defaultBackgroundPath = 'assets/images/backgrounds/green.jpg';

  Future<void> initialize(String userId) async {
    if (_isInitialized && _currentUserId == userId) {
      print('⏭️ Already initialized for user $userId - skipping');
      return;
    }

    _currentUserId = userId;
    try {
      print('🔄 Initializing settings for user: $userId');
      
      // Always try to load existing settings from database first
      _currentSettings = await _settingsService.getSettings(userId);
      
      print('📦 Loaded settings from database:');
      print('   - Has ID: ${_currentSettings.id != null}');
      print('   - Use custom background: ${_currentSettings.useCustomBackground}');
      print('   - Background path: ${_currentSettings.backgroundImagePath}');
      
      // ✅ FIX: Only set default background if this is a COMPLETELY NEW USER
      // Check if settings were actually found in database by checking if id exists
      if (_currentSettings.id == null) {
        // This is a brand new user with no saved settings at all
        print('🆕 No existing settings in database - creating defaults');
        _currentSettings = ChatSettings.defaultSettings().copyWith(
          userId: userId,
          useCustomBackground: true,
          backgroundImagePath: defaultBackgroundPath,
        );
        
        // Save the new default settings to database
        await _settingsService.saveSettings(_currentSettings);
        print('💾 Saved new default settings to database');
      } else {
        // ✅ Settings exist in database - use them exactly as they are
        print('✅ Using existing settings from database (ID: ${_currentSettings.id})');
      }
      
      _isInitialized = true;
      notifyListeners();
      print('✅ Settings initialization complete');
    } catch (e) {
      print('❌ Error initializing settings: $e');
      print('   Creating fallback default settings');
      
      // Only on error, create default settings
      _currentSettings = ChatSettings.defaultSettings().copyWith(
        userId: userId,
        useCustomBackground: true,
        backgroundImagePath: defaultBackgroundPath,
      );
      _isInitialized = true;
      notifyListeners();
    }
  }

  Future<void> updateBackgroundSettings({
    bool? useCustomBackground,
    String? backgroundImagePath,
    double? backgroundOpacity,
  }) async {
    try {
      print('🔄 Updating background settings...');
      print('   - Current ID: ${_currentSettings.id}');
      print('   - Use custom: $useCustomBackground');
      print('   - Path: $backgroundImagePath');
      print('   - Opacity: $backgroundOpacity');
      
      // Create updated settings - PRESERVE the ID
      _currentSettings = _currentSettings.copyWith(
        useCustomBackground: useCustomBackground,
        backgroundImagePath: backgroundImagePath,
        backgroundOpacity: backgroundOpacity,
      );

      print('   - Updated settings ID: ${_currentSettings.id}');

      // Notify listeners BEFORE saving to database for immediate UI update
      notifyListeners();

      // ✅ Save to database and get back settings with ID
      _currentSettings = await _settingsService.saveSettings(_currentSettings);
      
      print('✅ Background settings saved to database');
      print('   - Saved with ID: ${_currentSettings.id}');
      print('   - Current use custom: ${_currentSettings.useCustomBackground}');
      print('   - Current path: ${_currentSettings.backgroundImagePath}');
      
      // Notify again after save to ensure consistency
      notifyListeners();
    } catch (e) {
      print('❌ Error updating background settings: $e');
      rethrow;
    }
  }

  Future<void> updateBubbleColors({
    required Color senderBubbleColor,
    required Color receiverBubbleColor,
    required Color senderTextColor,
    required Color receiverTextColor,
  }) async {
    try {
      // Create updated settings - PRESERVE the ID
      _currentSettings = _currentSettings.copyWith(
        senderBubbleColor: senderBubbleColor,
        receiverBubbleColor: receiverBubbleColor,
        senderTextColor: senderTextColor,
        receiverTextColor: receiverTextColor,
      );

      // Notify listeners BEFORE saving for immediate UI update
      notifyListeners();

      // ✅ Save to database and get back settings with ID
      _currentSettings = await _settingsService.saveSettings(_currentSettings);
      
      print('✅ Bubble colors updated (ID: ${_currentSettings.id})');
      
      // Notify again after save
      notifyListeners();
    } catch (e) {
      print('❌ Error updating bubble colors: $e');
      rethrow;
    }
  }

  Future<void> updateAppearanceSettings({
    String? bubbleStyle,
    double? fontSize,
    String? fontFamily,
  }) async {
    try {
      // Create updated settings - PRESERVE the ID
      _currentSettings = _currentSettings.copyWith(
        bubbleStyle: bubbleStyle,
        fontSize: fontSize,
        fontFamily: fontFamily,
      );

      // Notify listeners BEFORE saving for immediate UI update
      notifyListeners();

      // ✅ Save to database and get back settings with ID
      _currentSettings = await _settingsService.saveSettings(_currentSettings);
      
      print('✅ Appearance settings updated (ID: ${_currentSettings.id})');
      
      // Notify again after save
      notifyListeners();
    } catch (e) {
      print('❌ Error updating appearance settings: $e');
      rethrow;
    }
  }

  Future<void> updateNotificationSettings({
    bool? enableMessageSound,
    bool? enableVibration,
  }) async {
    try {
      // Create updated settings - PRESERVE the ID
      _currentSettings = _currentSettings.copyWith(
        enableMessageSound: enableMessageSound,
        enableVibration: enableVibration,
      );

      // Notify listeners BEFORE saving for immediate UI update
      notifyListeners();

      // ✅ Save to database and get back settings with ID
      _currentSettings = await _settingsService.saveSettings(_currentSettings);
      
      print('✅ Notification settings updated (ID: ${_currentSettings.id})');
      
      // Notify again after save
      notifyListeners();
    } catch (e) {
      print('❌ Error updating notification settings: $e');
      rethrow;
    }
  }

  Future<void> deleteBackgroundImage() async {
    try {
      if (_currentUserId == null) return;

      // Update local state to use default background
      _currentSettings = _currentSettings.copyWith(
        useCustomBackground: true,
        backgroundImagePath: defaultBackgroundPath,
      );

      // Notify listeners immediately
      notifyListeners();

      // ✅ Save to database and get back settings with ID
      _currentSettings = await _settingsService.saveSettings(_currentSettings);
      
      print('✅ Background reset to default (ID: ${_currentSettings.id})');
      
      // Notify again after save
      notifyListeners();
    } catch (e) {
      print('❌ Error deleting background image: $e');
      rethrow;
    }
  }

  Future<void> resetToDefaults() async {
    try {
      if (_currentUserId == null) return;

      // Get default settings but PRESERVE the ID and user ID
      _currentSettings = ChatSettings.defaultSettings().copyWith(
        id: _currentSettings.id, // ✅ PRESERVE THE ID
        userId: _currentUserId,
        useCustomBackground: true,
        backgroundImagePath: defaultBackgroundPath,
      );

      // Notify listeners immediately
      notifyListeners();

      // ✅ Save to database and get back settings with ID
      _currentSettings = await _settingsService.saveSettings(_currentSettings);
      
      print('✅ Settings reset to defaults (ID: ${_currentSettings.id})');
      
      // Notify again after reset
      notifyListeners();
    } catch (e) {
      print('❌ Error resetting settings: $e');
      rethrow;
    }
  }

  // Helper method to check if background is an asset
  bool isBackgroundAsset() {
    return _currentSettings.backgroundImagePath?.startsWith('assets/') ?? false;
  }

  // Helper method to reload settings from database (useful for debugging)
  Future<void> reloadSettings() async {
    if (_currentUserId == null) return;
    
    try {
      _currentSettings = await _settingsService.getSettings(_currentUserId!);
      notifyListeners();
      print('✅ Settings reloaded from database (ID: ${_currentSettings.id})');
      print('   - Use custom background: ${_currentSettings.useCustomBackground}');
      print('   - Background path: ${_currentSettings.backgroundImagePath}');
    } catch (e) {
      print('❌ Error reloading settings: $e');
    }
  }

  // ✅ ADD: Method to verify settings persistence (for debugging)
  Future<void> verifySettingsPersistence() async {
    if (_currentUserId == null) return;
    
    try {
      print('🔍 Verifying settings persistence...');
      final dbSettings = await _settingsService.getSettings(_currentUserId!);
      
      print('   - Memory ID: ${_currentSettings.id}');
      print('   - DB ID: ${dbSettings.id}');
      print('   - Memory background: ${_currentSettings.backgroundImagePath}');
      print('   - DB background: ${dbSettings.backgroundImagePath}');
      print('   - Memory use custom: ${_currentSettings.useCustomBackground}');
      print('   - DB use custom: ${dbSettings.useCustomBackground}');
      
      if (_currentSettings.backgroundImagePath != dbSettings.backgroundImagePath) {
        print('⚠️ MISMATCH DETECTED - Settings in memory differ from database!');
      } else {
        print('✅ Settings match between memory and database');
      }
    } catch (e) {
      print('❌ Error verifying settings: $e');
    }
  }
}