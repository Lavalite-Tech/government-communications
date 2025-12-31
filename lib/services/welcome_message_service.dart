import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import '../models/welcome_message_model.dart';

class WelcomeMessageService extends ChangeNotifier {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  String? _token;
  
  // Message type constants
  static const String TYPE_TIME_BASED = 'time_based';
  static const String TYPE_TRENDING = 'trending';
  static const String TYPE_USER_ACTIVITY = 'user_activity';
  static const String TYPE_SOCIAL = 'social';
  static const String TYPE_APP_STATS = 'app_stats';
  static const String TYPE_MOTIVATIONAL = 'motivational';

  final List<WelcomeMessage> _messageHistory = [];
  WelcomeMessage? _currentMessage;
  bool _isLoading = false;

  WelcomeMessage? get currentMessage => _currentMessage;
  bool get isLoading => _isLoading;

  void setToken(String? token) {
    _token = token?.isEmpty == true ? null : token;
  }

  Map<String, String> get _headers => {
    "Accept": "application/json",
    "Content-Type": "application/json",
    if (_token != null && _token!.isNotEmpty)
      "Authorization": "Bearer $_token",
  };

  /// Get a personalized welcome message
  Future<WelcomeMessage?> getPersonalizedWelcomeMessage() async {
    if (_token == null) return null;

    _isLoading = true;
    notifyListeners();

    try {
      final response = await http.get(
        Uri.parse('$baseUrl/welcome-message/personalized'),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == 'success') {
          final message = WelcomeMessage.fromJson(data['data']);
          
          // Store in history and set as current
          _messageHistory.add(message);
          if (_messageHistory.length > 10) {
            _messageHistory.removeAt(0);
          }
          
          _currentMessage = message;
          _isLoading = false;
          notifyListeners();
          return message;
        }
      }
      
      // If API fails, generate a client-side message
      return await _generateClientSideMessage();
      
    } catch (e) {
      print('❌ Error getting welcome message: $e');
      return await _generateClientSideMessage();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Generate a message client-side when API is unavailable
  Future<WelcomeMessage?> _generateClientSideMessage() async {
    try {
      // Get current time for time-based messages
      final hour = DateTime.now().hour;
      String timeGreeting;
      
      if (hour < 12) {
        timeGreeting = 'Good morning';
      } else if (hour < 17) {
        timeGreeting = 'Good afternoon';
      } else if (hour < 21) {
        timeGreeting = 'Good evening';
      } else {
        timeGreeting = 'Hello night owl 🦉';
      }

      // Simple client-side message generation
      final messages = [
        '$timeGreeting! Ready to connect?',
        '$timeGreeting! What\'s on your mind?',
        '$timeGreeting! Share your story today.',
        'Welcome back! Your community awaits.',
        'Ready for some inspiration?',
      ];

      final randomIndex = DateTime.now().millisecond % messages.length;
      final message = WelcomeMessage(
        id: 'client_${DateTime.now().millisecondsSinceEpoch}',
        message: messages[randomIndex],
        type: TYPE_MOTIVATIONAL,
        createdAt: DateTime.now(),
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );

      _currentMessage = message;
      notifyListeners();
      return message;
      
    } catch (e) {
      print('❌ Error generating client-side message: $e');
      return null;
    }
  }

  /// Track message interaction (when user sees/engages with message)
  Future<void> trackMessageInteraction(String messageId, {String action = 'view'}) async {
    try {
      await http.post(
        Uri.parse('$baseUrl/welcome-message/$messageId/interaction'),
        headers: _headers,
        body: json.encode({'action': action}),
      );
    } catch (e) {
      print('❌ Error tracking message interaction: $e');
    }
  }

  /// Clear current message
  void clearCurrentMessage() {
    _currentMessage = null;
    notifyListeners();
  }

  /// Get message history
  List<WelcomeMessage> getMessageHistory() {
    return List.from(_messageHistory);
  }

  /// Check if we should show a new message (based on timing and history)
  bool shouldShowNewMessage() {
    if (_currentMessage == null) return true;
    if (_currentMessage!.isExpired) return true;
    
    // Don't show same message within 2 hours
    final lastShown = _currentMessage!.createdAt;
    return DateTime.now().difference(lastShown).inHours >= 2;
  }
}