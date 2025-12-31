// models/poll_option_model.dart
class PollOption {
  final String id;
  final String text;
  final int voteCount;
  final bool isSelected;

  PollOption({
    required this.id,
    required this.text,
    required this.voteCount,
    this.isSelected = false,
  });

  factory PollOption.fromJson(Map<String, dynamic> json) {
    return PollOption(
      id: json['id'].toString(),
      text: json['option_text']?.toString() ?? '',
      voteCount: _safeParseInt(json['vote_count']),
      isSelected: json['is_selected'] == true,
    );
  }

  // Helper method to safely parse integers from various types
  static int _safeParseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is String) {
      return int.tryParse(value) ?? 0;
    }
    if (value is double) return value.round();
    return 0;
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'option_text': text,
      'vote_count': voteCount,
      'is_selected': isSelected,
    };
  }

  PollOption copyWith({
    String? id,
    String? text,
    int? voteCount,
    bool? isSelected,
  }) {
    return PollOption(
      id: id ?? this.id,
      text: text ?? this.text,
      voteCount: voteCount ?? this.voteCount,
      isSelected: isSelected ?? this.isSelected,
    );
  }
}