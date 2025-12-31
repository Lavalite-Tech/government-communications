// services/admin_auth_service.dart
import 'dart:convert';
import 'dart:io';
import 'dart:async';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class AdminAuthService {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  /// Login admin user with retry logic
  Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      print('🔐 Admin Login attempt for: $email');

      final response = await _makeRequestWithRetry(() {
        return http.post(
          Uri.parse("$baseUrl/login"),
          headers: {
            "Content-Type": "application/json",
            "Accept": "application/json",
          },
          body: jsonEncode({
            "email": email,
            "password": password,
          }),
        );
      });

      print('📥 Admin Login response: ${response.statusCode}');
      print('📥 Response body: ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['status'] == 'success') {
          final user = data['user'];
          final token = data['token'];

          // Check if user is admin
          if (user != null && user['role'] == 'admin') {
            // Store admin credentials
            await _storage.write(key: 'admin_token', value: token);
            await _storage.write(key: 'admin_user', value: jsonEncode(user));

            print('✅ Admin login successful');
            return {
              'success': true,
              'user': user,
              'token': token,
            };
          } else {
            print('❌ User is not an admin');
            return {
              'success': false,
              'message': 'Access denied. Admin privileges required.',
            };
          }
        }
      }

      // Handle error response
      final errorData = jsonDecode(response.body);
      return {
        'success': false,
        'message': errorData['message'] ?? 'Login failed',
      };
    } on SocketException catch (e) {
      print('❌ Network error: $e');
      return {
        'success': false,
        'message': 'Network error. Please check your internet connection.',
      };
    } on TimeoutException catch (e) {
      print('❌ Timeout: $e');
      return {
        'success': false,
        'message': 'Request timeout. Please try again.',
      };
    } catch (e) {
      print('❌ Login error: $e');
      return {
        'success': false,
        'message': 'An error occurred: ${e.toString()}',
      };
    }
  }

  /// HTTP request with retry logic
  Future<http.Response> _makeRequestWithRetry(
    Future<http.Response> Function() requestFunction, {
    int maxRetries = 3,
    Duration retryDelay = const Duration(seconds: 2),
  }) async {
    int attempt = 0;

    while (attempt < maxRetries) {
      try {
        attempt++;
        print('🔄 Request attempt $attempt/$maxRetries');

        final response = await requestFunction().timeout(
          const Duration(seconds: 15),
          onTimeout: () {
            throw TimeoutException('Request timeout after 15 seconds');
          },
        );

        return response;
      } on SocketException catch (e) {
        print('❌ Socket error on attempt $attempt: $e');

        if (attempt >= maxRetries) {
          throw Exception(
              'Network error: Unable to connect to server. Please check your internet connection.');
        }

        await Future.delayed(retryDelay * attempt);
      } on TimeoutException catch (e) {
        print('❌ Timeout on attempt $attempt: $e');

        if (attempt >= maxRetries) {
          throw Exception(
              'Request timeout. The server is taking too long to respond.');
        }

        await Future.delayed(retryDelay * attempt);
      } catch (e) {
        print('❌ Unexpected error on attempt $attempt: $e');
        rethrow;
      }
    }

    throw Exception('Failed after $maxRetries attempts');
  }

  /// Check if admin is logged in
  Future<bool> isAdminLoggedIn() async {
    try {
      final token = await _storage.read(key: 'admin_token');
      final userString = await _storage.read(key: 'admin_user');

      if (token != null && userString != null) {
        final user = jsonDecode(userString);
        return user['role'] == 'admin';
      }

      return false;
    } catch (e) {
      print('❌ Error checking admin status: $e');
      return false;
    }
  }

  /// Get stored admin user
  Future<Map<String, dynamic>?> getAdminUser() async {
    try {
      final userString = await _storage.read(key: 'admin_user');
      if (userString != null) {
        return jsonDecode(userString);
      }
      return null;
    } catch (e) {
      print('❌ Error getting admin user: $e');
      return null;
    }
  }

  /// Get admin token
  Future<String?> getAdminToken() async {
    try {
      return await _storage.read(key: 'admin_token');
    } catch (e) {
      print('❌ Error getting admin token: $e');
      return null;
    }
  }

  /// Logout admin
  Future<void> logout() async {
    try {
      // Optional: Call server logout endpoint
      final token = await getAdminToken();
      if (token != null) {
        try {
          await http.post(
            Uri.parse("$baseUrl/logout"),
            headers: {
              "Content-Type": "application/json",
              "Accept": "application/json",
              "Authorization": "Bearer $token",
            },
          ).timeout(const Duration(seconds: 10));
        } catch (e) {
          print('⚠️ Server logout error: $e');
        }
      }

      // Clear local storage
      await _storage.delete(key: 'admin_token');
      await _storage.delete(key: 'admin_user');

      print('✅ Admin logged out successfully');
    } catch (e) {
      print('❌ Error during logout: $e');
    }
  }

  /// Verify admin token
  Future<bool> verifyAdminToken() async {
    try {
      final token = await getAdminToken();
      if (token == null) return false;

      final response = await http.get(
        Uri.parse("$baseUrl/me"),
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "Authorization": "Bearer $token",
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final userData = jsonDecode(response.body);
        return userData['role'] == 'admin';
      }

      return false;
    } catch (e) {
      print('❌ Token verification error: $e');
      return false;
    }
  }
}