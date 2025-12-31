// models/post_model.dart
import 'hashtag_model.dart';
import 'mention_model.dart';
import 'user_model.dart';
import 'poll_option_model.dart';
import 'page_model.dart';

class PostModel {
  final String id;
  final UserModel user;
  final String content;
  final String? mediaUrl;
  final String? mediaType;
  final String? pollQuestion;
  final PageModel? page;
  List<PollOption>? pollOptions;
  bool hasVoted;
  final int likes;
  final int comments;
  final int views;
  final int shares;
  final bool? isLiked;
  final DateTime timestamp;
  final String? userReaction;
  final Map<String, int>? reactionCounts;
  List<HashtagModel>? hashtags;
  List<MentionModel>? mentions;
  final DateTime? scheduledAt;
  final String? status;
  final String? schedulingError;
  
  // ✅ Multi-media support
  final List<String>? mediaUrls;
  final List<String>? mediaTypes;
  final int? mediaCount;

  PostModel({
    required this.id,
    required this.user,
    this.page,
    required this.content,
    this.mediaUrl,
    this.mediaType,
    this.pollQuestion,
    this.pollOptions,
    this.hasVoted = false,
    this.likes = 0,
    this.comments = 0,
    this.views = 0,
    this.shares = 0,
    this.isLiked,
    required this.timestamp,
    this.userReaction,
    this.reactionCounts,
    this.hashtags,
    this.mentions,
    this.scheduledAt,
    this.status,
    this.schedulingError,
    this.mediaUrls,
    this.mediaTypes,
    this.mediaCount,
  });

  // ✅ Enhanced media detection
  bool get hasMedia {
    // Check multi-media first
    if (mediaUrls != null && mediaUrls!.isNotEmpty) {
      return true;
    }
    
    // Fallback to single media
    final hasValidMediaUrl = mediaUrl != null && 
                            mediaUrl!.isNotEmpty && 
                            mediaUrl!.toLowerCase() != 'null';
    
    final hasValidMediaType = mediaType != null && 
                             mediaType!.isNotEmpty && 
                             mediaType!.toLowerCase() != 'null';
    
    return hasValidMediaUrl && hasValidMediaType;
  }

  // ✅ NEW: Check if post has multiple media items
  bool get hasMultipleMedia => 
      mediaUrls != null && mediaUrls!.length > 1;

  // ✅ NEW: Get actual media count
  int get actualMediaCount {
    if (mediaUrls != null && mediaUrls!.isNotEmpty) {
      return mediaUrls!.length;
    }
    if (hasMedia) {
      return 1;
    }
    return 0;
  }

  bool get hasPoll => pollQuestion != null && pollQuestion!.isNotEmpty;

  bool get isScheduled => status == 'scheduled';
  bool get isPublished => status == 'published';
  bool get isDraft => status == 'draft';
  bool get hasFailed => status == 'failed';

  factory PostModel.fromJson(Map<String, dynamic> json) {
    try {
      // Parse reaction counts
      Map<String, int>? parsedReactionCounts;
      if (json['reaction_counts'] != null) {
        parsedReactionCounts = {};
        final reactionCountsData = json['reaction_counts'];
        if (reactionCountsData is Map) {
          reactionCountsData.forEach((key, value) {
            if (value != null) {
              parsedReactionCounts![key.toString()] = _safeParseInt(value);
            }
          });
        }
      }

      // Parse poll options
      List<PollOption>? pollOptions;
      bool hasVoted = false;
      
      if (json['poll_options'] != null && json['poll_options'] is List) {
        try {
          pollOptions = (json['poll_options'] as List)
              .map((option) => PollOption.fromJson(option as Map<String, dynamic>))
              .toList();
          
          hasVoted = json['has_voted'] == true || 
                     json['has_voted'] == 1 ||
                     (pollOptions.isNotEmpty && pollOptions.any((option) => option.isSelected));
        } catch (e) {
          print('Error parsing poll options: $e');
          pollOptions = null;
        }
      } else {
        hasVoted = json['has_voted'] == true || json['has_voted'] == 1;
      }

      // Handle single media URL (backward compatibility)
      String? mediaUrl = json['media_url']?.toString();
      if (mediaUrl != null && mediaUrl.isNotEmpty && !mediaUrl.startsWith('http')) {
        mediaUrl = 'https://mash.lethuhambo.co.za/storage/$mediaUrl';
      }

      // Parse page
      PageModel? page;
      if (json['page'] != null) {
        page = PageModel.fromJson(json['page'] as Map<String, dynamic>);
      }

      // Parse hashtags
      List<HashtagModel>? hashtags;
      if (json['hashtags'] != null && json['hashtags'] is List) {
        try {
          hashtags = (json['hashtags'] as List)
              .map((h) => HashtagModel.fromJson(h as Map<String, dynamic>))
              .toList();
        } catch (e) {
          print('Error parsing hashtags: $e');
          hashtags = null;
        }
      }

      // Parse mentions
      List<MentionModel>? mentions;
      if (json['mentioned_users'] != null && json['mentioned_users'] is List) {
        try {
          mentions = (json['mentioned_users'] as List)
              .map((m) => MentionModel.fromJson(m as Map<String, dynamic>))
              .toList();
        } catch (e) {
          print('Error parsing mentions: $e');
          mentions = null;
        }
      }

      // ✅ FIXED: Parse multi-media arrays with better validation
      List<String>? mediaUrls;
      List<String>? mediaTypes;
      int? mediaCount;

      // Try parsing from 'media' array first (new format)
      if (json['media'] != null && json['media'] is List) {
        final mediaList = json['media'] as List;
        mediaUrls = [];
        mediaTypes = [];
        
        for (var media in mediaList) {
          if (media is Map) {
            final url = media['url']?.toString();
            final type = media['type']?.toString() ?? 'image';
            
            if (url != null && url.isNotEmpty) {
              mediaUrls.add(url);
              mediaTypes.add(type);
            }
          }
        }
        
        if (mediaUrls.isEmpty) {
          mediaUrls = null;
          mediaTypes = null;
        } else {
          mediaCount = mediaUrls.length;
        }
      }
      // Try parsing from separate arrays (alternative format)
      else if (json['media_urls'] != null) {
        mediaUrls = _parseStringList(json['media_urls']);
        mediaTypes = _parseStringList(json['media_types']);
        
        // Ensure both arrays have the same length
        if (mediaUrls != null && mediaTypes != null) {
          if (mediaTypes.length < mediaUrls.length) {
            // Fill missing types with 'image'
            while (mediaTypes.length < mediaUrls.length) {
              mediaTypes.add('image');
            }
          } else if (mediaTypes.length > mediaUrls.length) {
            // Trim excess types
            mediaTypes = mediaTypes.sublist(0, mediaUrls.length);
          }
          mediaCount = mediaUrls.length;
        }
      }

      // Parse media count from JSON if available
      if (mediaCount == null && json['media_count'] != null) {
        mediaCount = _safeParseInt(json['media_count']);
      }

      print('📊 Parsed media data: urls=${mediaUrls?.length ?? 0}, types=${mediaTypes?.length ?? 0}, count=$mediaCount');

      return PostModel(
        id: json['id'].toString(),
        user: UserModel.fromJson(json['user'] as Map<String, dynamic>),
        page: page,
        content: json['content']?.toString() ?? '',
        mediaUrl: mediaUrl,
        mediaType: json['media_type']?.toString(),
        pollQuestion: json['poll_question']?.toString(),
        pollOptions: pollOptions,
        hasVoted: hasVoted,
        likes: _safeParseInt(json['likes_count'] ?? json['likes']),
        comments: _safeParseInt(json['comments_count'] ?? json['comments']),
        views: _safeParseInt(json['views_count'] ?? json['views'] ?? 0),
        shares: _safeParseInt(json['shares_count'] ?? json['shares']),
        isLiked: json['is_liked'] == true || json['is_liked'] == 1,
        timestamp: DateTime.tryParse(json['created_at']?.toString() ?? '') ?? DateTime.now(),
        userReaction: json['user_reaction']?.toString(),
        reactionCounts: parsedReactionCounts,
        hashtags: hashtags,
        mentions: mentions,
        scheduledAt: json['scheduled_at'] != null 
            ? DateTime.tryParse(json['scheduled_at'].toString())
            : null,
        status: json['status']?.toString(),
        schedulingError: json['scheduling_error']?.toString(),
        mediaUrls: mediaUrls,
        mediaTypes: mediaTypes,
        mediaCount: mediaCount,
      );
    } catch (e, stackTrace) {
      print('❌ Error parsing PostModel: $e');
      print('Stack trace: $stackTrace');
      print('JSON data: $json');
      rethrow;
    }
  }

  // ✅ Helper to parse string lists safely
  static List<String>? _parseStringList(dynamic value) {
    if (value == null) return null;
    
    if (value is List) {
      return value
          .where((item) => item != null && item.toString().isNotEmpty)
          .map((item) => item.toString())
          .toList();
    }
    
    return null;
  }

  static int _safeParseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) {
      return int.tryParse(value) ?? 0;
    }
    if (value is double) return value.round();
    return 0;
  }

  PostModel copyWith({
    String? id,
    UserModel? user,
    PageModel? page,
    String? content,
    String? mediaUrl,
    String? mediaType,
    String? pollQuestion,
    List<PollOption>? pollOptions,
    bool? hasVoted,
    int? likes,
    int? comments,
    int? views,
    int? shares,
    bool? isLiked,
    DateTime? timestamp,
    String? userReaction,
    Map<String, int>? reactionCounts,
    List<HashtagModel>? hashtags,
    List<MentionModel>? mentions,
    DateTime? scheduledAt,
    String? status,
    String? schedulingError,
    List<String>? mediaUrls,
    List<String>? mediaTypes,
    int? mediaCount,
  }) {
    return PostModel(
      id: id ?? this.id,
      user: user ?? this.user,
      page: page ?? this.page,
      content: content ?? this.content,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      mediaType: mediaType ?? this.mediaType,
      pollQuestion: pollQuestion ?? this.pollQuestion,
      pollOptions: pollOptions ?? this.pollOptions,
      hasVoted: hasVoted ?? this.hasVoted,
      likes: likes ?? this.likes,
      comments: comments ?? this.comments,
      views: views ?? this.views,
      shares: shares ?? this.shares,
      isLiked: isLiked ?? this.isLiked,
      timestamp: timestamp ?? this.timestamp,
      userReaction: userReaction ?? this.userReaction,
      reactionCounts: reactionCounts ?? this.reactionCounts,
      hashtags: hashtags ?? this.hashtags,
      mentions: mentions ?? this.mentions,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      status: status ?? this.status,
      schedulingError: schedulingError ?? this.schedulingError,
      mediaUrls: mediaUrls ?? this.mediaUrls,
      mediaTypes: mediaTypes ?? this.mediaTypes,
      mediaCount: mediaCount ?? this.mediaCount,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user': user.toJson(),
      'page': page?.toJson(),
      'content': content,
      'media_url': mediaUrl,
      'media_type': mediaType,
      'poll_question': pollQuestion,
      'poll_options': pollOptions?.map((option) => option.toJson()).toList(),
      'has_voted': hasVoted,
      'likes_count': likes,
      'comments_count': comments,
      'views_count': views,
      'shares_count': shares,
      'is_liked': isLiked,
      'created_at': timestamp.toIso8601String(),
      'user_reaction': userReaction,
      'reaction_counts': reactionCounts,
      'hashtags': hashtags?.map((h) => h.toJson()).toList(),
      'mentions': mentions?.map((m) => m.toJson()).toList(),
      'scheduled_at': scheduledAt?.toIso8601String(),
      'status': status,
      'scheduling_error': schedulingError,
      'media_urls': mediaUrls,
      'media_types': mediaTypes,
      'media_count': mediaCount,
    };
  }

  @override
  String toString() {
    return 'PostModel(id: $id, hashtags: ${hashtags?.length ?? 0}, mentions: ${mentions?.length ?? 0}, status: $status, media: ${actualMediaCount})';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PostModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}