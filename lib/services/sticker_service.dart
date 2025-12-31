import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/sticker_model.dart';

class StickerService {
  static const String baseUrl = "https://mash.lethuhambo.co.za/api";
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<Map<String, String>> _getHeaders() async {
    final token = await _storage.read(key: "auth_token");
    return {
      "Accept": "application/json",
      "Content-Type": "application/json",
      if (token != null) "Authorization": "Bearer $token",
    };
  }

  Future<List<StickerPack>> getStickerPacks() async {
  try {
    final headers = await _getHeaders();
    print('🎨 Fetching sticker packs...');
    print('🎨 Headers: $headers');
    
    final response = await http.get(
      Uri.parse('$baseUrl/stickers/packs'),
      headers: headers,
    );

    print('🎨 Response status: ${response.statusCode}');
    print('🎨 Response body: ${response.body}');

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      if (data['status'] == 'success') {
        final packs = (data['data'] as List)
            .map((pack) => StickerPack.fromJson(pack))
            .toList();
        print('🎨 Loaded ${packs.length} sticker packs');
        return packs;
      }
    }
    throw Exception('Failed to load sticker packs');
  } catch (e) {
    print('❌ Error loading sticker packs: $e');
    rethrow;
  }
}

  Future<List<Sticker>> searchStickers(String query) async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/stickers/search?query=${Uri.encodeComponent(query)}'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return (data['data'] as List)
              .map((sticker) => Sticker.fromJson(sticker))
              .toList();
        }
      }
      throw Exception('Failed to search stickers');
    } catch (e) {
      print('Error searching stickers: $e');
      rethrow;
    }
  }

  Future<List<Sticker>> getPopularStickers() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/stickers/popular'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return (data['data'] as List)
              .map((sticker) => Sticker.fromJson(sticker))
              .toList();
        }
      }
      throw Exception('Failed to load popular stickers');
    } catch (e) {
      print('Error loading popular stickers: $e');
      rethrow;
    }
  }

  Future<List<String>> getCategories() async {
    try {
      final headers = await _getHeaders();
      final response = await http.get(
        Uri.parse('$baseUrl/stickers/categories'),
        headers: headers,
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (data['status'] == 'success') {
          return List<String>.from(data['data']);
        }
      }
      throw Exception('Failed to load categories');
    } catch (e) {
      print('Error loading categories: $e');
      rethrow;
    }
  }
}