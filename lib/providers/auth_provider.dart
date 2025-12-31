import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../services/api_service.dart';
import 'package:provider/provider.dart';
import 'package:flutter/material.dart';

class AuthProvider with ChangeNotifier {
  final String _baseUrl = "https://mash.lethuhambo.co.za/api";
  String? _token;
  Map<String, dynamic>? _user;
  bool _isLoading = false;
  bool _hasInitialized = false;
  String? _error;

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  bool get isAuthenticated => _token != null && _user != null;
  bool get isLoading => _isLoading;
  bool get hasInitialized => _hasInitialized;
  String? get error => _error;
  Map<String, dynamic>? get user => _user;

  AuthProvider() {
    _initializeAuth();
  }

  Future<void> _initializeAuth() async {
    _isLoading = true;
    notifyListeners();

    try {
      await _loadAuthData();
      
      if (_token != null) {
        final isValid = await _verifyToken();
        if (!isValid) {
          await _clearAuthData();
        }
      }
    } catch (e) {
      print('Auth initialization error: $e');
      await _clearAuthData();
    } finally {
      _hasInitialized = true;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadAuthData() async {
    try {
      _token = await _storage.read(key: 'auth_token');
      final userString = await _storage.read(key: 'user_data');
      
      if (userString != null) {
        _user = jsonDecode(userString);
      }
      
      print('Loaded auth data - Token: ${_token != null ? "Present" : "Missing"}, User: ${_user != null ? "Present" : "Missing"}');
    } catch (e) {
      print('Error loading auth data: $e');
      _token = null;
      _user = null;
    }
  }

  Future<bool> _verifyToken() async {
    if (_token == null) return false;

    try {
      final response = await http.get(
        Uri.parse("$_baseUrl/me"),
        headers: {
          "Content-Type": "application/json",
          "Accept": "application/json",
          "Authorization": "Bearer $_token",
        },
      ).timeout(const Duration(seconds: 10)); // Add timeout

      if (response.statusCode == 200) {
        final userData = jsonDecode(response.body);
        _user = userData;
        await _storage.write(key: 'user_data', value: jsonEncode(_user));
        print('Token verification successful');
        return true;
      } else if (response.statusCode == 401) {
        print('Token verification failed: Unauthorized');
        return false;
      }
      
      print('Token verification failed: ${response.statusCode}');
      return false;
    } catch (e) {
      print('Token verification error: $e');
      return false;
    }
  }

  Future<void> _clearAuthData() async {
    try {
      await _storage.delete(key: 'auth_token');
      await _storage.delete(key: 'user_data');
      _token = null;
      _user = null;
    } catch (e) {
      print('Error clearing auth data: $e');
    }
  }

  String? _extractToken(Map<String, dynamic> responseData) {
    return responseData['token'];
  }

  Map<String, dynamic>? _extractUser(Map<String, dynamic> responseData) {
    return responseData['user'];
  }

  Future<void> _saveAuthData(
      String token, Map<String, dynamic> user, BuildContext context) async {
    try {
      _token = token;
      _user = user;

      await _storage.write(key: 'auth_token', value: token);
      await _storage.write(key: 'user_data', value: jsonEncode(user));

      final apiService = Provider.of<ApiService>(context, listen: false);
      apiService.setToken(token);

      print('Auth data saved successfully');
      notifyListeners();
    } catch (e) {
      print('Error saving auth data: $e');
      throw Exception('Failed to save authentication data');
    }
  }

  // 🆕 NEW: HTTP request with retry logic
  Future<http.Response> _makeRequestWithRetry(
    Future<http.Response> Function() requestFunction, {
    int maxRetries = 3,
    Duration retryDelay = const Duration(seconds: 2),
  }) async {
    int attempt = 0;
    
    while (attempt < maxRetries) {
      try {
        attempt++;
        print('🔄 HTTP Request attempt $attempt/$maxRetries');
        
        final response = await requestFunction().timeout(
          const Duration(seconds: 15),
          onTimeout: () {
            throw TimeoutException('Request timeout after 15 seconds');
          },
        );
        
        // Success - return response
        return response;
        
      } on SocketException catch (e) {
        print('❌ Socket error on attempt $attempt: $e');
        
        if (attempt >= maxRetries) {
          throw Exception('Network error: Unable to connect to server. Please check your internet connection.');
        }
        
        // Wait before retrying
        await Future.delayed(retryDelay * attempt);
        
      } on TimeoutException catch (e) {
        print('❌ Timeout on attempt $attempt: $e');
        
        if (attempt >= maxRetries) {
          throw Exception('Request timeout. The server is taking too long to respond.');
        }
        
        await Future.delayed(retryDelay * attempt);
        
      } on HttpException catch (e) {
        print('❌ HTTP error on attempt $attempt: $e');
        
        if (attempt >= maxRetries) {
          throw Exception('Network error: $e');
        }
        
        await Future.delayed(retryDelay * attempt);
        
      } catch (e) {
        print('❌ Unexpected error on attempt $attempt: $e');
        
        // Don't retry on unexpected errors
        rethrow;
      }
    }
    
    throw Exception('Failed after $maxRetries attempts');
  }

  Future<Map<String, dynamic>> loginUser(
      String email, String password, BuildContext context) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // 🆕 Use retry logic
      final response = await _makeRequestWithRetry(() {
        return http.post(
          Uri.parse("$_baseUrl/login"),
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

      print("Login response code: ${response.statusCode}");

      final responseData = jsonDecode(response.body);

      if (response.statusCode == 200 && responseData['status'] == 'success') {
        final token = _extractToken(responseData);
        final user = _extractUser(responseData) ?? {};

        if (token != null) {
          await _saveAuthData(token, user, context);
          _isLoading = false;
          notifyListeners();
          return {'status': 'success', 'token': token, 'user': user};
        } else {
          _error = 'No authentication token received';
        }
      } else {
        _error = responseData['message'] ?? 'Login failed';
      }
    } on SocketException catch (e) {
      print('Login socket error: $e');
      _error = 'Network error: Unable to connect to server. Please check your internet connection.';
    } on TimeoutException catch (e) {
      print('Login timeout: $e');
      _error = 'Request timeout. The server is taking too long to respond.';
    } catch (e) {
      print('Login error: $e');
      _error = e.toString().replaceFirst('Exception: ', '');
    }

    _isLoading = false;
    notifyListeners();
    return {'status': 'error', 'message': _error ?? 'Unknown error'};
  }

  Future<Map<String, dynamic>> registerUser(
      Map<String, dynamic> data, BuildContext context) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // 🆕 Use retry logic
      final response = await _makeRequestWithRetry(() {
        return http.post(
          Uri.parse("$_baseUrl/register"),
          headers: {
            "Content-Type": "application/json",
            "Accept": "application/json",
          },
          body: jsonEncode(data),
        );
      });

      print("Register response code: ${response.statusCode}");

      final responseData = jsonDecode(response.body);

      if ((response.statusCode == 200 || response.statusCode == 201) &&
          responseData['status'] == 'success') {
        final token = _extractToken(responseData);
        final user = _extractUser(responseData) ?? {};

        if (token != null) {
          await _saveAuthData(token, user, context);
          _isLoading = false;
          notifyListeners();
          return {'status': 'success', 'token': token, 'user': user};
        } else {
          _error = 'No authentication token received';
        }
      } else {
        _error = responseData['message'] ?? 'Registration failed';
      }
    } on SocketException catch (e) {
      print('Register socket error: $e');
      _error = 'Network error: Unable to connect to server. Please check your internet connection.';
    } on TimeoutException catch (e) {
      print('Register timeout: $e');
      _error = 'Request timeout. The server is taking too long to respond.';
    } catch (e) {
      print('Register error: $e');
      _error = e.toString().replaceFirst('Exception: ', '');
    }

    _isLoading = false;
    notifyListeners();
    return {'status': 'error', 'message': _error ?? 'Unknown error'};
  }

  Future<void> logout(BuildContext context) async {
    _isLoading = true;
    notifyListeners();

    if (_token != null) {
      try {
        await http.post(
          Uri.parse("$_baseUrl/logout"),
          headers: {
            "Content-Type": "application/json",
            "Accept": "application/json",
            "Authorization": "Bearer $_token",
          },
        ).timeout(const Duration(seconds: 10));
      } catch (e) {
        print('Server logout error: $e');
      }
    }

    await _clearAuthData();

    try {
      final apiService = Provider.of<ApiService>(context, listen: false);
      apiService.setToken('');
    } catch (e) {
      print('Error clearing ApiService token: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  String? getToken() => _token;

  Future<void> refreshAuth() async {
    if (!_hasInitialized) return;
    await _initializeAuth();
  }

  Future<Map<String, String>> _getHeaders() async {
    return {
      "Content-Type": "application/json",
      "Accept": "application/json",
      if (_token != null) "Authorization": "Bearer $_token",
    };
  }

  Future<void> loadUserData() async {
    try {
      final response = await http.get(
        Uri.parse("$_baseUrl/me"),
        headers: await _getHeaders(),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        _user = data is Map<String, dynamic> && data.containsKey('data')
            ? data['data']
            : data;

        await _storage.write(key: 'user_data', value: jsonEncode(_user));

        notifyListeners();
      } else {
        print('Failed to load user data: ${response.statusCode}');
      }
    } catch (e) {
      print('Error loading user data: $e');
    }
  }
}