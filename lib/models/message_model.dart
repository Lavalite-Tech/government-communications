import 'sticker_model.dart';
import 'user_model.dart';

enum MediaType {
  image,
  video,
  audio,
  voiceNote,
  document,
}

enum MessageStatus {
  sending,
  sent,
  delivered,
  read,
  failed,
}

// ADD THIS CLASS - MessageReaction
class MessageReaction {
  final String id;
  final String userId;
  final String emoji;
  final DateTime createdAt;
  final String? userName;

  MessageReaction({
    required this.id,
    required this.userId,
    required this.emoji,
    required this.createdAt,
    this.userName,
  });

  factory MessageReaction.fromJson(Map<String, dynamic> json) {
    return MessageReaction(
      id: json['id'].toString(),
      userId: json['user_id'].toString(),
      emoji: json['emoji'],
      createdAt: DateTime.parse(json['created_at']),
      userName: json['user_name'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'emoji': emoji,
      'created_at': createdAt.toIso8601String(),
      'user_name': userName,
    };
  }
}

class Message {
  final String id;
  final String conversationId;
  final String senderId;
  final String? message;
  final DateTime createdAt;
  final DateTime? deliveredAt;
  final DateTime? readAt;
  final UserModel? sender;
  final Sticker? sticker; 
  
  // Media fields
  final String? mediaUrl;
  final String? fullMediaUrl;
  final MediaType? mediaType;
  final int? mediaSize;
  final String? mediaName;
  final int? duration;
  final String? thumbnailUrl;
  final String? fullThumbnailUrl;
  final String? formattedSize;
  final String? formattedDuration;

  // NEW: Reply fields
  final String? replyToMessageId;
  final Message? replyToMessage;

  final List<MessageReaction> reactions;
  
  // NEW: Forward/Pin fields
  final bool isForwarded;
  final bool isPinned;

  Message({
    required this.id,
    required this.conversationId,
    required this.senderId,
    this.message,
    required this.createdAt,
    this.deliveredAt,
    this.readAt,
    this.sender,
    this.mediaUrl,
    this.fullMediaUrl,
    this.mediaType,
    this.mediaSize,
    this.mediaName,
    this.duration,
    this.thumbnailUrl,
    this.fullThumbnailUrl,
    this.formattedSize,
    this.formattedDuration,
    this.sticker,
    this.replyToMessageId,
    this.replyToMessage,
    this.reactions = const [],
    this.isForwarded = false,
    this.isPinned = false,
  });

  factory Message.fromJson(Map<String, dynamic> json) {
    MediaType? mediaType;
    if (json['media_type'] != null) {
      switch (json['media_type']) {
        case 'image':
          mediaType = MediaType.image;
          break;
        case 'video':
          mediaType = MediaType.video;
          break;
        case 'audio':
          mediaType = MediaType.audio;
          break;
        case 'voice_note':
          mediaType = MediaType.voiceNote;
          break;
        case 'document':
          mediaType = MediaType.document;
          break;
      }
    }

    return Message(
      id: json['id'].toString(),
      conversationId: json['conversation_id'].toString(),
      senderId: json['sender_id'].toString(),
      message: json['message'],
      createdAt: DateTime.parse(json['created_at']),
      deliveredAt: json['delivered_at'] != null ? DateTime.parse(json['delivered_at']) : null,
      readAt: json['read_at'] != null ? DateTime.parse(json['read_at']) : null,
      sender: json['sender'] != null ? UserModel.fromJson(json['sender']) : null,
      mediaUrl: json['media_url'],
      fullMediaUrl: json['full_media_url'],
      mediaType: mediaType,
      mediaSize: json['media_size'] != null ? int.tryParse(json['media_size'].toString()) : null,
      mediaName: json['media_name'],
      duration: json['duration'] != null ? int.tryParse(json['duration'].toString()) : null,
      thumbnailUrl: json['thumbnail_url'],
      fullThumbnailUrl: json['full_thumbnail_url'],
      formattedSize: json['formatted_size'],
      formattedDuration: json['formatted_duration'],
      sticker: json['sticker'] != null 
          ? Sticker.fromJson(json['sticker']) 
          : null,  // ADD THIS
      replyToMessageId: json['reply_to_message_id']?.toString(),
      replyToMessage: json['reply_to_message'] != null 
          ? Message.fromJson(json['reply_to_message']) 
          : null,
      reactions: json['reactions'] != null 
          ? (json['reactions'] as List)
              .map((r) => MessageReaction.fromJson(r))
              .toList()
          : [],
      isForwarded: json['is_forwarded'] ?? false,
      isPinned: json['is_pinned'] ?? false,
    
    );
  }

  bool get hasSticker => sticker != null;

  // Get message status based on timestamps
  MessageStatus getStatus(String currentUserId) {
    if (senderId != currentUserId) {
      return MessageStatus.sent; // Don't show status for received messages
    }
    
    if (readAt != null) {
      return MessageStatus.read;
    } else if (deliveredAt != null) {
      return MessageStatus.delivered;
    } else {
      return MessageStatus.sent;
    }
  }

  Map<String, dynamic> toJson() {
    String? mediaTypeString;
    if (mediaType != null) {
      switch (mediaType!) {
        case MediaType.image:
          mediaTypeString = 'image';
          break;
        case MediaType.video:
          mediaTypeString = 'video';
          break;
        case MediaType.audio:
          mediaTypeString = 'audio';
          break;
        case MediaType.voiceNote:
          mediaTypeString = 'voice_note';
          break;
        case MediaType.document:
          mediaTypeString = 'document';
          break;
      }
    }

    return {
      'id': id,
      'conversation_id': conversationId,
      'sender_id': senderId,
      'message': message,
      'created_at': createdAt.toIso8601String(),
      'read_at': readAt?.toIso8601String(),
      'media_url': mediaUrl,
      'media_type': mediaTypeString,
      'media_size': mediaSize,
      'media_name': mediaName,
      'duration': duration,
      'thumbnail_url': thumbnailUrl,
    };
  }

  // Helper methods
  bool get hasMedia => mediaUrl != null && mediaUrl!.isNotEmpty;
  bool get isTextOnly => !hasMedia && (message?.isNotEmpty ?? false);
  bool get isImage => mediaType == MediaType.image;
  bool get isVideo => mediaType == MediaType.video;
  bool get isAudio => mediaType == MediaType.audio;
  bool get isVoiceNote => mediaType == MediaType.voiceNote;
  bool get isDocument => mediaType == MediaType.document;

  String get displayText {
    if (message?.isNotEmpty ?? false) return message!;
    if (isVoiceNote) return 'Voice message';
    if (isImage) return 'Photo';
    if (isVideo) return 'Video';
    if (isAudio) return 'Audio';
    if (isDocument) return mediaName ?? 'Document';
    return 'Media';
  }

  Duration get audioDuration {
    if (duration != null) {
      return Duration(seconds: duration!);
    }
    return Duration.zero;
  }

  Message copyWith({
    DateTime? deliveredAt,
    DateTime? readAt,
  }) {
    return Message(
      id: id,
      conversationId: conversationId,
      senderId: senderId,
      message: message,
      createdAt: createdAt,
      deliveredAt: deliveredAt ?? this.deliveredAt,
      readAt: readAt ?? this.readAt,
      sender: sender,
      mediaUrl: mediaUrl,
      fullMediaUrl: fullMediaUrl,
      mediaType: mediaType,
      mediaSize: mediaSize,
      mediaName: mediaName,
      duration: duration,
      thumbnailUrl: thumbnailUrl,
      fullThumbnailUrl: fullThumbnailUrl,
      formattedSize: formattedSize,
      formattedDuration: formattedDuration,
    );
  }

  String formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
  }

  String formatDuration(int seconds) {
    final duration = Duration(seconds: seconds);
    final minutes = duration.inMinutes;
    final secs = duration.inSeconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }
}