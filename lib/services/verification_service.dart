// services/verification_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart';

class VerificationService extends ChangeNotifier {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  
  String? _token;
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  // ADD THIS METHOD
  void setToken(String token) {
    _token = token;
    notifyListeners();
  }

  Future<Map<String, String>> _getHeaders() async {
    // Try to use the set token first, otherwise read from storage
    final token = _token ?? await _storage.read(key: "auth_token");
    
    if (token == null || token.isEmpty) {
      print('⚠️ No authentication token found in VerificationService');
    }
    
    return {
      "Accept": "application/json",
      "Content-Type": "application/json",
      if (token != null) "Authorization": "Bearer $token",
    };
  }

  Future<Map<String, dynamic>> applyForVerification({
    required String fullName,
    required String category,
    required String reason,
    File? identityDocument,
    File? proofDocument,
    String? websiteUrl,
    String? socialMediaLinks,
  }) async {
    _isLoading = true;
    notifyListeners();
    
    try {
      final headers = await _getHeaders();
      
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('$baseUrl/verification/apply'),
      );

      headers.remove('Content-Type');
      request.headers.addAll(headers);

      request.fields['full_name'] = fullName;
      request.fields['category'] = category;
      request.fields['reason'] = reason;
      
      if (websiteUrl != null && websiteUrl.isNotEmpty) {
        request.fields['website_url'] = websiteUrl;
      }
      
      if (socialMediaLinks != null && socialMediaLinks.isNotEmpty) {
        request.fields['social_media_links'] = socialMediaLinks;
      }

      if (identityDocument != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'identity_document',
            identityDocument.path,
          ),
        );
      }

      if (proofDocument != null) {
        request.files.add(
          await http.MultipartFile.fromPath(
            'proof_document',
            proofDocument.path,
          ),
        );
      }

      print('🔄 Sending verification application...');
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      print('📥 Response status: ${response.statusCode}');
      print('📥 Response body: ${response.body}');

      _isLoading = false;
      notifyListeners();
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to apply: ${response.body}');
      }
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      print('❌ Error applying for verification: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getVerificationStatus() async {
    _isLoading = true;
    notifyListeners();
    
    try {
      final headers = await _getHeaders();
      
      print('🔄 Fetching verification status...');
      print('🔑 Headers: ${headers.keys.join(", ")}');
      
      final response = await http.get(
        Uri.parse('$baseUrl/verification/status'),
        headers: headers,
      );

      print('📥 Status response: ${response.statusCode}');
      print('📥 Status body: ${response.body}');

      _isLoading = false;
      notifyListeners();
      
      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to get status: ${response.body}');
      }
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      print('❌ Error getting verification status: $e');
      rethrow;
    }
  }

  Future<bool> isUserVerified(String userId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/users/$userId/verification'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['data']['is_verified'] == true;
      }
      return false;
    } catch (e) {
      print('❌ Error checking user verification: $e');
      return false;
    }
  }

  Future<Map<String, dynamic>> cancelApplication() async {
    _isLoading = true;
    notifyListeners();
    
    try {
      final headers = await _getHeaders();
      
      print('🔄 Cancelling verification application...');
      
      final response = await http.delete(
        Uri.parse('$baseUrl/verification/cancel'),
        headers: headers,
      );

      print('📥 Cancel response: ${response.statusCode}');
      print('📥 Cancel body: ${response.body}');

      _isLoading = false;
      notifyListeners();
      
      if (response.statusCode == 200) {
        return json.decode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to cancel: ${response.body}');
      }
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      print('❌ Error canceling application: $e');
      rethrow;
    }
  }
}