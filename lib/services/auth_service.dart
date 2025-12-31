import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AuthService extends ChangeNotifier {
  static const String _baseUrl = "https://mash.lethuhambo.co.za/api";
  static const String _tokenKey = 'auth_token';
  static const String _userKey = 'user_data';
  
  String? _token;
  Map<String, dynamic>? _userData;
  bool _isLoading = false;

  // Getters
  String? get token => _token;
  Map<String, dynamic>? get userData => _userData;
  bool get isAuthenticated => _token != null;
  bool get isLoading => _isLoading;

  // Initialize service - load token from storage
  Future<void> initialize() async {
    _setLoading(true);
    try {
      final prefs = await SharedPreferences.getInstance();
      _token = prefs.getString(_tokenKey);
      
      final userDataString = prefs.getString(_userKey);
      if (userDataString != null) {
        _userData = jsonDecode(userDataString);
      }

      // Verify token is still valid if exists
      if (_token != null) {
        final result = await _verifyToken();
        if (!result) {
          await logout();
        }
      }
    } catch (e) {
      print('AuthService initialization error: $e');
      await logout(); // Clear any corrupted data
    } finally {
      _setLoading(false);
    }
  }

  void _setLoading(bool loading) {
    _isLoading = loading;
    notifyListeners();
  }

  // Get authorization headers
  Map<String, String> get _headers {
    Map<String, String> headers = {
      "Content-Type": "application/json",
      "Accept": "application/json",
    };
    
    if (_token != null) {
      headers["Authorization"] = "Bearer $_token";
    }
    
    return headers;
  }

  // Save authentication data
  Future<void> _saveAuthData(String token, Map<String, dynamic> user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
      await prefs.setString(_userKey, jsonEncode(user));
      
      _token = token;
      _userData = user;
      notifyListeners();
    } catch (e) {
      print('Error saving auth data: $e');
      throw Exception('Failed to save authentication data');
    }
  }

  // Clear authentication data
  Future<void> _clearAuthData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
      await prefs.remove(_userKey);
      
      _token = null;
      _userData = null;
      notifyListeners();
    } catch (e) {
      print('Error clearing auth data: $e');
    }
  }

  // Verify token validity
  Future<bool> _verifyToken() async {
    if (_token == null) return false;
    
    try {
      final response = await http.get(
        Uri.parse("$_baseUrl/user"),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          _userData = data['data']['user'];
          notifyListeners();
          return true;
        }
      }
      return false;
    } catch (e) {
      print('Token verification error: $e');
      return false;
    }
  }

  // Register new user
  Future<AuthResult> register(Map<String, dynamic> userData) async {
    _setLoading(true);
    
    try {
      final response = await http.post(
        Uri.parse("$_baseUrl/register"),
        headers: _headers,
        body: jsonEncode(userData),
      );

      print("Register response code: ${response.statusCode}");
      print("Register response body: ${response.body}");

      final data = jsonDecode(response.body);

      if (response.statusCode == 201 && data['status'] == 'success') {
        // Auto-login after successful registration
        await _saveAuthData(data['data']['token'], data['data']['user']);
        
        return AuthResult(
          success: true,
          message: data['message'] ?? 'Registration successful',
          user: data['data']['user'],
        );
      } else {
        return AuthResult(
          success: false,
          message: data['message'] ?? 'Registration failed',
          errors: data['errors'],
        );
      }
    } catch (e) {
      print("Register error: $e");
      return AuthResult(
        success: false,
        message: "Network error: $e",
      );
    } finally {
      _setLoading(false);
    }
  }

  // Login user
  Future<AuthResult> login(String email, String password) async {
    _setLoading(true);
    
    try {
      final response = await http.post(
        Uri.parse("$_baseUrl/login"),
        headers: _headers,
        body: jsonEncode({
          "email": email,
          "password": password,
        }),
      );

      print("Login response code: ${response.statusCode}");
      print("Login response body: ${response.body}");

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 && data['status'] == 'success') {
        await _saveAuthData(data['data']['token'], data['data']['user']);
        
        return AuthResult(
          success: true,
          message: data['message'] ?? 'Login successful',
          user: data['data']['user'],
        );
      } else {
        return AuthResult(
          success: false,
          message: data['message'] ?? 'Login failed',
        );
      }
    } catch (e) {
      print("Login error: $e");
      return AuthResult(
        success: false,
        message: "Network error: $e",
      );
    } finally {
      _setLoading(false);
    }
  }

  // Logout user
  Future<void> logout() async {
    _setLoading(true);
    
    try {
      if (_token != null) {
        // Attempt to logout on server
        await http.post(
          Uri.parse("$_baseUrl/logout"),
          headers: _headers,
        );
      }
    } catch (e) {
      print("Logout API error: $e");
      // Continue with local logout even if API fails
    }
    
    await _clearAuthData();
    _setLoading(false);
  }

  // Refresh user data
  Future<bool> refreshUserData() async {
    if (!isAuthenticated) return false;
    
    try {
      final response = await http.get(
        Uri.parse("$_baseUrl/user"),
        headers: _headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          _userData = data['data']['user'];
          
          // Update stored user data
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_userKey, jsonEncode(_userData));
          
          notifyListeners();
          return true;
        }
      } else if (response.statusCode == 401) {
        // Token expired
        await logout();
      }
      
      return false;
    } catch (e) {
      print('Refresh user data error: $e');
      return false;
    }
  }

  // Generic API request method
  Future<Map<String, dynamic>> makeAuthenticatedRequest(
    String endpoint,
    String method, {
    Map<String, dynamic>? data,
  }) async {
    if (!isAuthenticated) {
      throw Exception('User not authenticated');
    }

    try {
      Uri uri = Uri.parse("$_baseUrl$endpoint");
      http.Response response;

      switch (method.toUpperCase()) {
        case 'GET':
          response = await http.get(uri, headers: _headers);
          break;
        case 'POST':
          response = await http.post(
            uri,
            headers: _headers,
            body: data != null ? jsonEncode(data) : null,
          );
          break;
        case 'PUT':
          response = await http.put(
            uri,
            headers: _headers,
            body: data != null ? jsonEncode(data) : null,
          );
          break;
        case 'DELETE':
          response = await http.delete(uri, headers: _headers);
          break;
        default:
          throw Exception('Unsupported HTTP method: $method');
      }

      if (response.statusCode == 401) {
        // Token expired, logout user
        await logout();
        throw Exception('Session expired');
      }

      return jsonDecode(response.body);
    } catch (e) {
      print('API request error: $e');
      rethrow;
    }
  }
}

// Result class for authentication operations
class AuthResult {
  final bool success;
  final String message;
  final Map<String, dynamic>? user;
  final Map<String, dynamic>? errors;

  AuthResult({
    required this.success,
    required this.message,
    this.user,
    this.errors,
  });

  @override
  String toString() {
    return 'AuthResult{success: $success, message: $message, user: $user, errors: $errors}';
  }
}