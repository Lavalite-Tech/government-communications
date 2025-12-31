// models/page_model.dart
import 'user_model.dart';

enum PageCategory {
  business,
  entertainment,
  education,
  health,
  technology,
  sports,
  food,
  travel,
  lifestyle,
  other
}

class PageModel {
  final String id;
  final String name;
  final String description;
  final String? profileImage;
  final String? coverImage;
  final String category;
  final String? website;
  final String? phone;
  final String? email;
  final String? address;
  final UserModel owner;
  final int followersCount;
  final int postsCount;
  final bool isFollowing;
  final bool isVerified;
  final String? verificationBadgeType; // ADD THIS PROPERTY
  final DateTime createdAt;
  final DateTime updatedAt;

  PageModel({
    required this.id,
    required this.name,
    required this.description,
    this.profileImage,
    this.coverImage,
    required this.category,
    this.website,
    this.phone,
    this.email,
    this.address,
    required this.owner,
    this.followersCount = 0,
    this.postsCount = 0,
    this.isFollowing = false,
    this.isVerified = false,
    this.verificationBadgeType, // ADD THIS PARAMETER
    required this.createdAt,
    required this.updatedAt,
  });

  factory PageModel.fromJson(Map<String, dynamic> json) {
    // Handle profile image URL construction
    String? profileImageUrl;
    final profileImagePath = json['profile_image']?.toString();
    
    if (profileImagePath != null && profileImagePath.isNotEmpty) {
      if (profileImagePath.startsWith('http')) {
        profileImageUrl = profileImagePath;
      } else {
        profileImageUrl = 'https://mash.lethuhambo.co.za/storage/$profileImagePath';
      }
    }

    // Handle cover image URL construction
    String? coverImageUrl;
    final coverImagePath = json['cover_image']?.toString();
    
    if (coverImagePath != null && coverImagePath.isNotEmpty) {
      if (coverImagePath.startsWith('http')) {
        coverImageUrl = coverImagePath;
      } else {
        coverImageUrl = 'https://mash.lethuhambo.co.za/storage/$coverImagePath';
      }
    }

    return PageModel(
      id: json['id'].toString(),
      name: json['name'] ?? '',
      description: json['description'] ?? '',
      profileImage: profileImageUrl,
      coverImage: coverImageUrl,
      category: json['category'] ?? 'other',
      website: json['website'],
      phone: json['phone'],
      email: json['email'],
      address: json['address'],
      owner: UserModel.fromJson(json['owner'] ?? {}),
      followersCount: int.tryParse(json['followers_count']?.toString() ?? '0') ?? 0,
      postsCount: int.tryParse(json['posts_count']?.toString() ?? '0') ?? 0,
      isFollowing: json['is_following'] ?? false,
      isVerified: json['is_verified'] ?? false,
      verificationBadgeType: json['verification_badge_type']?.toString(), // ADD THIS
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      updatedAt: json['updated_at'] != null 
          ? DateTime.parse(json['updated_at'])
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'profile_image': profileImage,
      'cover_image': coverImage,
      'category': category,
      'website': website,
      'phone': phone,
      'email': email,
      'address': address,
      'owner': owner.toJson(),
      'followers_count': followersCount,
      'posts_count': postsCount,
      'is_following': isFollowing,
      'is_verified': isVerified,
      'verification_badge_type': verificationBadgeType, // ADD THIS
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  PageCategory get categoryEnum {
    switch (category.toLowerCase()) {
      case 'business':
        return PageCategory.business;
      case 'entertainment':
        return PageCategory.entertainment;
      case 'education':
        return PageCategory.education;
      case 'health':
        return PageCategory.health;
      case 'technology':
        return PageCategory.technology;
      case 'sports':
        return PageCategory.sports;
      case 'food':
        return PageCategory.food;
      case 'travel':
        return PageCategory.travel;
      case 'lifestyle':
        return PageCategory.lifestyle;
      default:
        return PageCategory.other;
    }
  }

  String get profileImageUrl {
    return profileImage ?? 'https://lavalite.co.za/workspace/index.php/apps/files_sharing/publicpreview/AoHJkoqYrbC4zQX?file=/&fileId=782&x=1440&y=900&a=true&etag=139a02e8121d8a04c128988378a3f91a';
  }

  String? get coverImageUrl {
    return coverImage;
  }

  PageModel copyWith({
    String? id,
    String? name,
    String? description,
    String? profileImage,
    String? coverImage,
    String? category,
    String? website,
    String? phone,
    String? email,
    String? address,
    UserModel? owner,
    int? followersCount,
    int? postsCount,
    bool? isFollowing,
    bool? isVerified,
    String? verificationBadgeType, // ADD THIS
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PageModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      profileImage: profileImage ?? this.profileImage,
      coverImage: coverImage ?? this.coverImage,
      category: category ?? this.category,
      website: website ?? this.website,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      owner: owner ?? this.owner,
      followersCount: followersCount ?? this.followersCount,
      postsCount: postsCount ?? this.postsCount,
      isFollowing: isFollowing ?? this.isFollowing,
      isVerified: isVerified ?? this.isVerified,
      verificationBadgeType: verificationBadgeType ?? this.verificationBadgeType, // ADD THIS
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}