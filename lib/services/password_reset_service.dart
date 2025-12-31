// services/password_reset_service.dart
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class PasswordResetService extends ChangeNotifier {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  bool _isLoading = false;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;

  Map<String, String> get _headers => {
        "Accept": "application/json",
        "Content-Type": "application/json",
      };

  /// Send password reset OTP to email
  Future<Map<String, dynamic>> sendResetLink(String email) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      print('📧 Sending reset link to: $email');

      final response = await http.post(
        Uri.parse('$baseUrl/password/forgot'),
        headers: _headers,
        body: jsonEncode({'email': email}),
      ).timeout(const Duration(seconds: 15));

      print('📧 Response status: ${response.statusCode}');
      print('📧 Response body: ${response.body}');

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['status'] == 'success') {
        _isLoading = false;
        notifyListeners();
        return {
          'success': true,
          'message': data['message'],
          'email': email,
          'otp': data['data']?['otp'], // For testing only
        };
      } else {
        _error = data['message'] ?? 'Failed to send reset link';
        _isLoading = false;
        notifyListeners();
        return {
          'success': false,
          'message': _error,
        };
      }
    } catch (e) {
      print('❌ Send reset link error: $e');
      _error = 'Network error: $e';
      _isLoading = false;
      notifyListeners();
      return {
        'success': false,
        'message': _error,
      };
    }
  }

  /// Verify OTP code
  Future<Map<String, dynamic>> verifyOtp(String email, String otp) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      print('🔐 Verifying OTP for: $email');

      final response = await http.post(
        Uri.parse('$baseUrl/password/verify-otp'),
        headers: _headers,
        body: jsonEncode({
          'email': email,
          'otp': otp,
        }),
      ).timeout(const Duration(seconds: 15));

      print('🔐 Response status: ${response.statusCode}');
      print('🔐 Response body: ${response.body}');

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['status'] == 'success') {
        _isLoading = false;
        notifyListeners();
        return {
          'success': true,
          'message': data['message'],
          'reset_token': data['data']['reset_token'],
          'email': data['data']['email'],
        };
      } else {
        _error = data['message'] ?? 'Invalid OTP code';
        _isLoading = false;
        notifyListeners();
        return {
          'success': false,
          'message': _error,
        };
      }
    } catch (e) {
      print('❌ Verify OTP error: $e');
      _error = 'Network error: $e';
      _isLoading = false;
      notifyListeners();
      return {
        'success': false,
        'message': _error,
      };
    }
  }

  /// Reset password with token
  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String resetToken,
    required String password,
    required String passwordConfirmation,
  }) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      print('🔑 Resetting password for: $email');

      final response = await http.post(
        Uri.parse('$baseUrl/password/reset'),
        headers: _headers,
        body: jsonEncode({
          'email': email,
          'reset_token': resetToken,
          'password': password,
          'password_confirmation': passwordConfirmation,
        }),
      ).timeout(const Duration(seconds: 15));

      print('🔑 Response status: ${response.statusCode}');
      print('🔑 Response body: ${response.body}');

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['status'] == 'success') {
        _isLoading = false;
        notifyListeners();
        return {
          'success': true,
          'message': data['message'],
        };
      } else {
        _error = data['message'] ?? 'Failed to reset password';
        _isLoading = false;
        notifyListeners();
        return {
          'success': false,
          'message': _error,
        };
      }
    } catch (e) {
      print('❌ Reset password error: $e');
      _error = 'Network error: $e';
      _isLoading = false;
      notifyListeners();
      return {
        'success': false,
        'message': _error,
      };
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }
}