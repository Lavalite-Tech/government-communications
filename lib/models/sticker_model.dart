import 'dart:convert';

class Sticker {
  final String id;
  final String name;
  final String fileUrl;
  final String? thumbnailUrl;
  final String category;
  final List<String> tags;
  final bool isAnimated;
  final String fileType; // NEW: 'gif', 'json', 'png', etc.
  final int usageCount;

  Sticker({
    required this.id,
    required this.name,
    required this.fileUrl,
    this.thumbnailUrl,
    required this.category,
    required this.tags,
    required this.isAnimated,
    required this.fileType,
    required this.usageCount,
  });

  factory Sticker.fromJson(Map<String, dynamic> json) {
    List<String> parseTags(dynamic tagsData) {
      if (tagsData == null) return [];
      
      if (tagsData is List) {
        return List<String>.from(tagsData);
      } else if (tagsData is String) {
        try {
          final decoded = jsonDecode(tagsData);
          if (decoded is List) {
            return List<String>.from(decoded);
          }
        } catch (e) {
          print('Error parsing tags: $e');
        }
      }
      
      return [];
    }

    return Sticker(
      id: json['id'].toString(),
      name: json['name'] ?? '',
      fileUrl: json['file_url'] ?? '',
      thumbnailUrl: json['thumbnail_url'],
      category: json['category'] ?? 'general',
      tags: parseTags(json['tags']),
      isAnimated: json['is_animated'] ?? false,
      fileType: json['file_type'] ?? 'gif', // NEW
      usageCount: json['usage_count'] ?? 0,
    );
  }

  // Helper methods
  bool get isGif => fileType == 'gif' || fileUrl.toLowerCase().endsWith('.gif');
  bool get isLottie => fileType == 'json' || fileUrl.toLowerCase().endsWith('.json');
}

class StickerPack {
  final String id;
  final String name;
  final String? iconUrl;
  final String? description;
  final List<Sticker> stickers;

  StickerPack({
    required this.id,
    required this.name,
    this.iconUrl,
    this.description,
    required this.stickers,
  });

  factory StickerPack.fromJson(Map<String, dynamic> json) {
    return StickerPack(
      id: json['id'].toString(),
      name: json['name'] ?? '',
      iconUrl: json['icon_url'],
      description: json['description'],
      stickers: json['stickers'] != null
          ? (json['stickers'] as List)
              .map((s) => Sticker.fromJson(s))
              .toList()
          : [],
    );
  }
}