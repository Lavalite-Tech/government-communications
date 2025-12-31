// models/user_model.dart
import '../utils/image_helper.dart';

class UserModel {
  final String id;
  final String name;
  final String? username;
  final String email;
  final String profileImage;
  final String? surname;
  final String? phoneNumber;
  final String? gender;
  final int? age;
  final String role;
  final String? bio;
  final String? coverImage;
  final bool? isVerified;  // ADD THIS
  final String? verificationBadgeType;

  UserModel({
    required this.id,
    required this.name,
    this.username,
    required this.email,
    required this.profileImage,
    this.surname,
    this.phoneNumber,
    this.gender,
    this.age,
    this.role = "user",
    this.bio,
    this.coverImage,
    this.isVerified,  // ADD THIS
    this.verificationBadgeType,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    
    
    // Use ImageHelper for profile image
    final profileImagePath = json['profile_image_url'] ?? 
                             json['profile_image'] ?? 
                             '';
    final profileImageUrl = ImageHelper.getProfileImageUrl(profileImagePath);

    // Use ImageHelper for cover image
    final coverImagePath = json['cover_image_url'] ?? json['cover_image'];
    final coverImageUrl = ImageHelper.getCoverImageUrl(coverImagePath);

    

    

    return UserModel(
      id: json['id']?.toString() ?? '0',
      name: json['name']?.toString() ?? 'Unknown',
      username: json['username']?.toString(),
      email: json['email']?.toString() ?? '',
      profileImage: profileImageUrl,
      surname: json['surname']?.toString(),
      phoneNumber: json['phone_number']?.toString(),
      gender: json['gender']?.toString(),
      age: json['age'] != null ? int.tryParse(json['age'].toString()) : null,
      role: json['role']?.toString() ?? 'user',
      bio: json['bio']?.toString(),
      coverImage: coverImageUrl,
      isVerified: json['is_verified'] == true,  // ADD THIS
      verificationBadgeType: json['verification_badge_type']?.toString(),  // ADD THIS
    );
  }

  // Add a getter for display username
  String get displayUsername => username ?? email;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'surname': surname,
      'username': username,
      'email': email,
      'profile_image': profileImage,
      'phone_number': phoneNumber,
      'gender': gender,
      'age': age,
      'role': role,
      'bio': bio,
      'cover_image': coverImage,
      'is_verified': isVerified,  // ADD THIS
      'verification_badge_type': verificationBadgeType,
    };
  }

  UserModel copyWith({
    String? id,
    String? name,
    String? username,
    String? email,
    String? profileImage,
    String? surname,
    String? phoneNumber,
    String? gender,
    int? age,
    String? role,
    String? bio,
    String? coverImage,
    bool? isVerified,  // ADD THIS
    String? verificationBadgeType,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      username: username ?? this.username,
      email: email ?? this.email,
      profileImage: profileImage ?? this.profileImage,
      surname: surname ?? this.surname,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      gender: gender ?? this.gender,
      age: age ?? this.age,
      role: role ?? this.role,
      bio: bio ?? this.bio,
      coverImage: coverImage ?? this.coverImage,
      isVerified: isVerified ?? this.isVerified,  // ADD THIS
      verificationBadgeType: verificationBadgeType ?? this.verificationBadgeType,
    );
  }
}