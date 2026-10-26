import 'package:intl/intl.dart';

class FlaggedMessage {
  final int? id;
  final String sender;
  final String content;
  final int timestamp;
  final String? flaggedKeyword;
  final String? packageName;
  final String? createdAt;

  const FlaggedMessage({
    this.id,
    required this.sender,
    required this.content,
    required this.timestamp,
    this.flaggedKeyword,
    this.packageName,
    this.createdAt,
  });

  DateTime get dateTime => DateTime.fromMillisecondsSinceEpoch(timestamp);

  String get formattedDate {
    final dt = dateTime;
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return 'Today, ${DateFormat('h:mm a').format(dt)}';
    }
    return DateFormat('MMM d, h:mm a').format(dt);
  }

  FlaggedMessage copyWith({
    int? id,
    String? sender,
    String? content,
    int? timestamp,
    String? flaggedKeyword,
    String? packageName,
    String? createdAt,
  }) {
    return FlaggedMessage(
      id: id ?? this.id,
      sender: sender ?? this.sender,
      content: content ?? this.content,
      timestamp: timestamp ?? this.timestamp,
      flaggedKeyword: flaggedKeyword ?? this.flaggedKeyword,
      packageName: packageName ?? this.packageName,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'sender': sender,
      'content': content,
      'timestamp': timestamp,
      'flagged_keyword': flaggedKeyword,
      'package_name': packageName,
      'created_at': createdAt ?? DateTime.now().toIso8601String(),
    };
  }

  factory FlaggedMessage.fromMap(Map<String, dynamic> map) {
    return FlaggedMessage(
      id: map['id'] as int?,
      sender: map['sender'] as String? ?? 'Unknown Sender',
      content: map['content'] as String? ?? '',
      timestamp: map['timestamp'] is int
          ? map['timestamp'] as int
          : int.tryParse(map['timestamp']?.toString() ?? '') ?? DateTime.now().millisecondsSinceEpoch,
      flaggedKeyword: map['flagged_keyword'] as String?,
      packageName: map['package_name'] as String?,
      createdAt: map['created_at'] as String?,
    );
  }

  @override
  String toString() {
    return 'FlaggedMessage(id: $id, sender: $sender, keyword: $flaggedKeyword)';
  }
}
