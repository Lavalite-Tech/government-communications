// services/page_service.dart
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as path;
import '../models/page_model.dart';
import '../models/post_model.dart';

class PageService {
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

  /// Get all pages with optional pagination
  Future<Map<String, dynamic>> getPages({int page = 1, String? category, String? search}) async {
    try {
      final headers = await _getHeaders();
      
      Map<String, String> queryParams = {
        'page': page.toString(),
      };
      
      if (category != null && category.isNotEmpty) {
        queryParams['category'] = category;
      }
      
      if (search != null && search.isNotEmpty) {
        queryParams['search'] = search;
      }
      
      final uri = Uri.parse('$baseUrl/pages').replace(queryParameters: queryParams);
      final response = await http.get(uri, headers: headers);

      print('Get pages response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          final List<PageModel> pages = (data['data']['data'] as List)
              .map((pageData) => PageModel.fromJson(pageData))
              .toList();

          return {
            'pages': pages,
            'current_page': data['data']['current_page'],
            'last_page': data['data']['last_page'],
            'total': data['data']['total'],
          };
        }
      } else if (response.statusCode == 401) {
        throw Exception("Session expired");
      }
      
      throw Exception("Failed to load pages");
    } catch (e) {
      print('Error in getPages: $e');
      rethrow;
    }
  }

  /// Get page by ID
  Future<PageModel> getPageById(String pageId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/pages/$pageId'),
        headers: headers,
      );

      print('Get page by ID response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return PageModel.fromJson(data['data']);
        }
      } else if (response.statusCode == 401) {
        throw Exception("Session expired");
      } else if (response.statusCode == 404) {
        throw Exception("Page not found");
      }
      
      throw Exception("Failed to load page");
    } catch (e) {
      print('Error in getPageById: $e');
      rethrow;
    }
  }

  /// Create a new page
  Future<Map<String, dynamic>> createPage({
    required String name,
    required String description,
    required String category,
    String? website,
    String? phone,
    String? email,
    String? address,
    File? profileImage,
    File? coverImage,
  }) async {
    try {
      final headers = await _getHeaders();
      
      var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/pages'));
      request.headers.addAll(headers);

      // Add text fields
      request.fields['name'] = name.trim();
      request.fields['description'] = description.trim();
      request.fields['category'] = category;
      
      if (website?.isNotEmpty == true) request.fields['website'] = website!.trim();
      if (phone?.isNotEmpty == true) request.fields['phone'] = phone!.trim();
      if (email?.isNotEmpty == true) request.fields['email'] = email!.trim();
      if (address?.isNotEmpty == true) request.fields['address'] = address!.trim();

      // Add files if they exist
      if (profileImage != null && profileImage.existsSync()) {
        request.files.add(await http.MultipartFile.fromPath(
          'profile_image',
          profileImage.path,
          filename: path.basename(profileImage.path),
        ));
      }

      if (coverImage != null && coverImage.existsSync()) {
        request.files.add(await http.MultipartFile.fromPath(
          'cover_image',
          coverImage.path,
          filename: path.basename(coverImage.path),
        ));
      }

      print("Creating page with fields: ${request.fields}");

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      print("Create page response status: ${response.statusCode}");
      print("Create page response body: ${response.body}");

      final data = jsonDecode(response.body);
      
      if (response.statusCode == 201) {
        return {
          'success': true,
          'message': data['message'],
          'page': PageModel.fromJson(data['data']),
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to create page',
          'errors': data['errors'],
        };
      }
    } catch (e) {
      print("Error in createPage: $e");
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Update existing page
  Future<Map<String, dynamic>> updatePage({
    required String pageId,
    required String name,
    required String description,
    required String category,
    String? website,
    String? phone,
    String? email,
    String? address,
    File? profileImage,
    File? coverImage,
  }) async {
    try {
      final headers = await _getHeaders();
      
      var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/pages/$pageId'));
      request.headers.addAll(headers);

      // Add method override for PUT
      request.fields['_method'] = 'PUT';
      
      // Add text fields
      request.fields['name'] = name.trim();
      request.fields['description'] = description.trim();
      request.fields['category'] = category;
      
      if (website?.isNotEmpty == true) request.fields['website'] = website!.trim();
      if (phone?.isNotEmpty == true) request.fields['phone'] = phone!.trim();
      if (email?.isNotEmpty == true) request.fields['email'] = email!.trim();
      if (address?.isNotEmpty == true) request.fields['address'] = address!.trim();

      // Add files if they exist
      if (profileImage != null && profileImage.existsSync()) {
        request.files.add(await http.MultipartFile.fromPath(
          'profile_image',
          profileImage.path,
          filename: path.basename(profileImage.path),
        ));
      }

      if (coverImage != null && coverImage.existsSync()) {
        request.files.add(await http.MultipartFile.fromPath(
          'cover_image',
          coverImage.path,
          filename: path.basename(coverImage.path),
        ));
      }

      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      print("Update page response status: ${response.statusCode}");
      print("Update page response body: ${response.body}");

      final data = jsonDecode(response.body);
      
      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'],
          'page': PageModel.fromJson(data['data']),
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to update page',
          'errors': data['errors'],
        };
      }
    } catch (e) {
      print("Error in updatePage: $e");
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Delete page
  Future<Map<String, dynamic>> deletePage(String pageId) async {
    try {
      final headers = await _getHeaders();
      final response = await http.delete(
        Uri.parse('$baseUrl/pages/$pageId'),
        headers: headers,
      );

      print('Delete page response: ${response.statusCode}');

      final data = jsonDecode(response.body);
      
      if (response.statusCode == 200) {
        return {
          'success': true,
          'message': data['message'] ?? 'Page deleted successfully',
        };
      } else {
        return {
          'success': false,
          'message': data['message'] ?? 'Failed to delete page',
        };
      }
    } catch (e) {
      print('Error in deletePage: $e');
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Follow/Unfollow page
  Future<Map<String, dynamic>> togglePageFollow(String pageId) async {
    try {
      final headers = await _getHeaders(isJson: true);
      final response = await http.post(
        Uri.parse('$baseUrl/pages/$pageId/toggle-follow'),
        headers: headers,
      );

      print('Toggle follow response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'success': data['status'] == 'success',
          'message': data['message'],
          'is_following': data['is_following'],
        };
      } else if (response.statusCode == 401) {
        throw Exception("Session expired");
      }
      
      throw Exception("Failed to toggle follow");
    } catch (e) {
      print('Error in togglePageFollow: $e');
      return {
        'success': false,
        'message': 'Error: $e',
      };
    }
  }

  /// Get page posts
  Future<Map<String, dynamic>> getPagePosts(String pageId, {int page = 1}) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/pages/$pageId/posts?page=$page'),
        headers: headers,
      );

      print('Get page posts response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          final List<PostModel> posts = (data['data']['data'] as List)
              .map((postData) => PostModel.fromJson(postData))
              .toList();

          return {
            'posts': posts,
            'current_page': data['data']['current_page'],
            'last_page': data['data']['last_page'],
            'total': data['data']['total'],
          };
        }
      } else if (response.statusCode == 401) {
        throw Exception("Session expired");
      }
      
      throw Exception("Failed to load page posts");
    } catch (e) {
      print('Error in getPagePosts: $e');
      rethrow;
    }
  }

  /// Get my pages (pages owned by current user)
  Future<List<PageModel>> getMyPages() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/my-pages'),
        headers: headers,
      );

      print('Get my pages response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return (data['data'] as List)
              .map((pageData) => PageModel.fromJson(pageData))
              .toList();
        }
      } else if (response.statusCode == 401) {
        throw Exception("Session expired");
      }
      
      throw Exception("Failed to load my pages");
    } catch (e) {
      print('Error in getMyPages: $e');
      rethrow;
    }
  }

  /// Get page categories
  Future<List<String>> getPageCategories() async {
    return [
      'business',
      'entertainment',
      'education',
      'health',
      'technology',
      'sports',
      'food',
      'travel',
      'lifestyle',
      'other',
    ];
  }

  /// Search pages
  Future<List<PageModel>> searchPages(String query) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/pages/search?q=$query'),
        headers: headers,
      );

      print('Search pages response: ${response.statusCode}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return (data['data'] as List)
              .map((pageData) => PageModel.fromJson(pageData))
              .toList();
        }
      } else if (response.statusCode == 401) {
        throw Exception("Session expired");
      }
      
      throw Exception("Failed to search pages");
    } catch (e) {
      print('Error in searchPages: $e');
      rethrow;
    }
  }

  /// Create a post on a page
Future<Map<String, dynamic>> createPagePost({
  required String pageId,
  String? content,
  List<int>? mediaBytes,
  String? mediaFileName,
  String? mediaType,
  String? pollQuestion,
  List<String>? pollOptions,
}) async {
  try {
    final headers = await _getHeaders();
    
    var request = http.MultipartRequest('POST', Uri.parse('$baseUrl/pages/$pageId/posts'));
    request.headers.addAll(headers);

    // Add text fields
    if (content != null && content.isNotEmpty) {
      request.fields['content'] = content.trim();
    }
    
    if (mediaType != null) {
      request.fields['media_type'] = mediaType;
    }
    
    if (pollQuestion != null && pollQuestion.isNotEmpty) {
      request.fields['poll_question'] = pollQuestion.trim();
    }

    if (pollOptions != null) {
      for (int i = 0; i < pollOptions.length; i++) {
        if (pollOptions[i].isNotEmpty) {
          request.fields['poll_options[$i]'] = pollOptions[i];
        }
      }
    }
    
    // Handle media upload
    if (mediaBytes != null && mediaFileName != null) {
      try {
        var multipartFile = http.MultipartFile.fromBytes(
          "media",
          mediaBytes,
          filename: mediaFileName,
        );
        request.files.add(multipartFile);
      } catch (e) {
        print('Error adding media file: $e');
      }
    }

    print("Creating page post for page: $pageId");

    var streamedResponse = await request.send();
    var response = await http.Response.fromStream(streamedResponse);

    print("Create page post response status: ${response.statusCode}");
    print("Create page post response body: ${response.body}");

    final data = jsonDecode(response.body);
    
    if (response.statusCode == 201) {
      return {
        'success': true,
        'message': data['message'],
        'post': PostModel.fromJson(data['data']),
      };
    } else {
      return {
        'success': false,
        'message': data['message'] ?? 'Failed to create page post',
        'errors': data['errors'],
      };
    }
  } catch (e) {
    print("Error in createPagePost: $e");
    return {
      'success': false,
      'message': 'Error: $e',
    };
  }
}

  // inside class PageService
/// Generate soccer posts
Future<Map<String, dynamic>> generateSoccerPosts({
  String? pageId,
  String competition = 'PL',
  int days = 3,
}) async {
  try {
    final headers = await _getHeaders(isJson: true);
    final body = {
      'competition': competition,
      'days': days,
      if (pageId != null) 'page_id': pageId,
    };

    final response = await http.post(
      Uri.parse('$baseUrl/soccer/generate-posts'),
      headers: headers,
      body: jsonEncode(body),
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data['status'] == 'success') {
      return {'success': true, 'data': data['data']};
    }
    return {'success': false, 'message': data['message'] ?? 'Failed'};
  } catch (e) {
    print('Error in generateSoccerPosts: $e');
    return {'success': false, 'message': 'Error: $e'};
  }
}

/// Get soccer competitions
Future<Map<String, dynamic>> getSoccerCompetitions() async {
  try {
    final headers = await _getHeaders();
    final response = await http.get(
      Uri.parse('$baseUrl/soccer/competitions'),
      headers: headers,
    );

    final data = jsonDecode(response.body);
    if (response.statusCode == 200 && data['status'] == 'success') {
      return {'success': true, 'data': data['data']};
    }
    return {'success': false, 'message': data['message'] ?? 'Failed'};
  } catch (e) {
    print('Error in getSoccerCompetitions: $e');
    return {'success': false, 'message': 'Error: $e'};
  }
}





}