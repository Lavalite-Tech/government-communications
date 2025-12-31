import 'dart:ui';
import 'package:flutter/material.dart';

class ChatSettings {
  final int? id;
  final String? userId;
  final Color senderBubbleColor;
  final Color receiverBubbleColor;
  final Color senderTextColor;
  final Color receiverTextColor;
  final bool useCustomBackground;
  final String? backgroundImagePath;
  final double backgroundOpacity;
  final bool enableMessageSound;
  final bool enableVibration;
  final String bubbleStyle; // 'rounded', 'square', 'custom'
  final double fontSize;
  final String fontFamily;

  ChatSettings({
    this.id,
    this.userId,
    required this.senderBubbleColor,
    required this.receiverBubbleColor,
    required this.senderTextColor,
    required this.receiverTextColor,
    this.useCustomBackground = false,
    this.backgroundImagePath,
    this.backgroundOpacity = 0.3,
    this.enableMessageSound = true,
    this.enableVibration = true,
    this.bubbleStyle = 'rounded',
    this.fontSize = 14.0,
    this.fontFamily = 'Roboto',
  });

  factory ChatSettings.defaultSettings() {
    return ChatSettings(
      senderBubbleColor: const Color(0xFF007AFF),
      receiverBubbleColor: const Color(0xFFE9E9EB),
      senderTextColor: Colors.white,
      receiverTextColor: Colors.black,
      useCustomBackground: false,
      backgroundOpacity: 0.3,
      enableMessageSound: true,
      enableVibration: true,
      bubbleStyle: 'rounded',
      fontSize: 14.0,
      fontFamily: 'Roboto',
    );
  }

  Map<String, dynamic> toJson() {
    // NEVER include id in JSON - let database manage it
    return {
      'user_id': userId,
      'sender_bubble_color': senderBubbleColor.value,
      'receiver_bubble_color': receiverBubbleColor.value,
      'sender_text_color': senderTextColor.value,
      'receiver_text_color': receiverTextColor.value,
      'use_custom_background': useCustomBackground ? 1 : 0,
      'background_image_path': backgroundImagePath,
      'background_opacity': backgroundOpacity,
      'enable_message_sound': enableMessageSound ? 1 : 0,
      'enable_vibration': enableVibration ? 1 : 0,
      'bubble_style': bubbleStyle,
      'font_size': fontSize,
      'font_family': fontFamily,
    };
  }

  factory ChatSettings.fromJson(Map<String, dynamic> json) {
    return ChatSettings(
      id: json['id'] as int?,
      userId: json['user_id'] as String?,
      senderBubbleColor: Color(_parseColorValue(json['sender_bubble_color'])),
      receiverBubbleColor: Color(_parseColorValue(json['receiver_bubble_color'])),
      senderTextColor: Color(_parseColorValue(json['sender_text_color'])),
      receiverTextColor: Color(_parseColorValue(json['receiver_text_color'])),
      useCustomBackground: _parseBool(json['use_custom_background']),
      backgroundImagePath: json['background_image_path'] as String?,
      backgroundOpacity: _parseDouble(json['background_opacity'], 0.3),
      enableMessageSound: _parseBool(json['enable_message_sound'], defaultValue: true),
      enableVibration: _parseBool(json['enable_vibration'], defaultValue: true),
      bubbleStyle: json['bubble_style'] as String? ?? 'rounded',
      fontSize: _parseDouble(json['font_size'], 14.0),
      fontFamily: json['font_family'] as String? ?? 'Roboto',
    );
  }

  // Helper method to parse color values safely
  static int _parseColorValue(dynamic value) {
    if (value == null) return 0xFF007AFF; // Default blue
    if (value is int) return value;
    if (value is String) return int.tryParse(value) ?? 0xFF007AFF;
    return 0xFF007AFF;
  }

  // Helper method to parse boolean values from SQLite (0/1)
  static bool _parseBool(dynamic value, {bool defaultValue = false}) {
    if (value == null) return defaultValue;
    if (value is bool) return value;
    if (value is int) return value == 1;
    if (value is String) return value == '1' || value.toLowerCase() == 'true';
    return defaultValue;
  }

  // Helper method to parse double values safely
  static double _parseDouble(dynamic value, double defaultValue) {
    if (value == null) return defaultValue;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? defaultValue;
    return defaultValue;
  }

  ChatSettings copyWith({
    int? id,
    String? userId,
    Color? senderBubbleColor,
    Color? receiverBubbleColor,
    Color? senderTextColor,
    Color? receiverTextColor,
    bool? useCustomBackground,
    String? backgroundImagePath,
    double? backgroundOpacity,
    bool? enableMessageSound,
    bool? enableVibration,
    String? bubbleStyle,
    double? fontSize,
    String? fontFamily,
  }) {
    return ChatSettings(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      senderBubbleColor: senderBubbleColor ?? this.senderBubbleColor,
      receiverBubbleColor: receiverBubbleColor ?? this.receiverBubbleColor,
      senderTextColor: senderTextColor ?? this.senderTextColor,
      receiverTextColor: receiverTextColor ?? this.receiverTextColor,
      useCustomBackground: useCustomBackground ?? this.useCustomBackground,
      backgroundImagePath: backgroundImagePath ?? this.backgroundImagePath,
      backgroundOpacity: backgroundOpacity ?? this.backgroundOpacity,
      enableMessageSound: enableMessageSound ?? this.enableMessageSound,
      enableVibration: enableVibration ?? this.enableVibration,
      bubbleStyle: bubbleStyle ?? this.bubbleStyle,
      fontSize: fontSize ?? this.fontSize,
      fontFamily: fontFamily ?? this.fontFamily,
    );
  }

  @override
  String toString() {
    return 'ChatSettings(id: $id, userId: $userId, useCustomBackground: $useCustomBackground, backgroundPath: $backgroundImagePath)';
  }
}