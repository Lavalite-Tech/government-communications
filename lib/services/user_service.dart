// services/user_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as path;

class UserService {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<Map<String, String>> _getHeaders({bool isJson = false}) async {
    final token = await _storage.read(key: "auth_token");
    final headers = {
      "Accept": "application/json",
      if (token != null) "Authorization": "Bearer $token",
    };
    if (isJson) headers["Content-Type"] = "application/json";
    return headers;
  }

  // services/user_service.dart - Update the updateProfile method
Future<Map<String, dynamic>> updateProfile({
  required String name,
  String? surname,
  String? phoneNumber,
  String? bio,
  String? gender,
  int? age,
  File? profileImage,
  File? coverImage,
}) async {
  try {
    name = name.trim();
    surname = surname?.trim();
    phoneNumber = phoneNumber?.trim();
    bio = bio?.trim();
    gender = gender?.trim();

    // Decide whether to send JSON or Multipart
    final useMultipart = profileImage != null || coverImage != null;

    if (!useMultipart) {
      // JSON POST if no files - USE CORRECT ENDPOINT
      final headers = await _getHeaders(isJson: true);
      final body = {
        'name': name,
        if (surname?.isNotEmpty ?? false) 'surname': surname,
        if (phoneNumber?.isNotEmpty ?? false) 'phone_number': phoneNumber,
        if (bio?.isNotEmpty ?? false) 'bio': bio,
        if (gender?.isNotEmpty ?? false) 'gender': gender,
        if (age != null) 'age': age.toString(),
      };

      print("DEBUG: Sending JSON request with body: $body");

      // USE THE CORRECT ENDPOINT: '/user/profile/update'
      final response = await http.post(
        Uri.parse('$baseUrl/user/profile/update'), // CORRECT ENDPOINT
        headers: headers,
        body: jsonEncode(body),
      );

      print("DEBUG: Response status code: ${response.statusCode}");
      print("DEBUG: Response body: ${response.body}");

      final data = jsonDecode(response.body);
      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'Profile updated successfully',
          'user': data['data'] ?? data,
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to update profile',
        };
      }
    }

    // Multipart POST if files exist - USE CORRECT ENDPOINT
    final headers = await _getHeaders();
    // USE THE CORRECT ENDPOINT: '/user/profile/update'
    var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/user/profile/update')); // CORRECT ENDPOINT
    request.headers.addAll(headers);

    // Add fields only if not empty
    request.fields['name'] = name;
    if (surname?.isNotEmpty ?? false) request.fields['surname'] = surname!;
    if (phoneNumber?.isNotEmpty ?? false) request.fields['phone_number'] = phoneNumber!;
    if (bio?.isNotEmpty ?? false) request.fields['bio'] = bio!;
    if (gender?.isNotEmpty ?? false) request.fields['gender'] = gender!;
    if (age != null) request.fields['age'] = age.toString();

    // Add files if they exist
    if (profileImage != null && profileImage.existsSync()) {
      print("DEBUG: Adding profile image: ${profileImage.path}");
      request.files.add(await http.MultipartFile.fromPath(
        'profile_image',
        profileImage.path,
        filename: path.basename(profileImage.path),
      ));
    }

    if (coverImage != null && coverImage.existsSync()) {
      print("DEBUG: Adding cover image: ${coverImage.path}");
      request.files.add(await http.MultipartFile.fromPath(
        'cover_image',
        coverImage.path,
        filename: path.basename(coverImage.path),
      ));
    }

    print("DEBUG: Sending multipart request with fields: ${request.fields} and files: ${request.files.map((f) => f.filename).toList()}");

    var streamedResponse = await request.send();
    var response = await http.Response.fromStream(streamedResponse);

    print("DEBUG: Response status code: ${response.statusCode}");
    print("DEBUG: Response body: ${response.body}");

    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return {
        'success': true,
        'message': data['message'] ?? 'Profile updated successfully',
        'user': data['data'] ?? data,
      };
    } else {
      return {
        'success': false,
        'message': data['message'] ?? 'Failed to update profile',
      };
    }
  } catch (e, stackTrace) {
    print("DEBUG: Exception in updateProfile: $e");
    print(stackTrace);
    return {
      'success': false,
      'message': 'Error: $e',
    };
  }
}

// Update password method - USE CORRECT ENDPOINT
Future<Map<String, dynamic>> updatePassword({
  required String currentPassword,
  required String newPassword,
}) async {
  try {
    final headers = await _getHeaders(isJson: true);
    final body = jsonEncode({
      'current_password': currentPassword.trim(),
      'new_password': newPassword.trim(),
    });

    print("DEBUG: Sending password update request with body: $body");

    // USE THE CORRECT ENDPOINT: '/user/password/update'
    final response = await http.post(
      Uri.parse('$baseUrl/user/password/update'), // CORRECT ENDPOINT
      headers: headers,
      body: body,
    );

    print("DEBUG: Response status code: ${response.statusCode}");
    print("DEBUG: Response body: ${response.body}");

    final data = jsonDecode(response.body);
    if (response.statusCode == 200) {
      return {'success': true, 'message': data['message'] ?? 'Password updated successfully'};
    } else {
      return {'success': false, 'message': data['message'] ?? 'Failed to update password'};
    }
  } catch (e, stackTrace) {
    print("DEBUG: Exception caught: $e");
    print(stackTrace);
    return {'success': false, 'message': 'Error: $e'};
  }
}

}
