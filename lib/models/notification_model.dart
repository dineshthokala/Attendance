import 'dart:convert';

/// Represents an in-app notification shown in the notification center.
class AppNotification {
  final String id;
  final String title;
  final String body;
  final String type; // 'overtime', 'shift_complete', 'missed_checkout', 'sync', 'info'
  final DateTime timestamp;
  bool isRead;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.timestamp,
    this.isRead = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'body': body,
        'type': type,
        'timestamp': timestamp.toIso8601String(),
        'isRead': isRead,
      };

  factory AppNotification.fromMap(Map<String, dynamic> map) {
    return AppNotification(
      id: map['id'] as String,
      title: map['title'] as String,
      body: map['body'] as String,
      type: map['type'] as String,
      timestamp: DateTime.parse(map['timestamp'] as String),
      isRead: map['isRead'] as bool? ?? false,
    );
  }

  String toJson() => jsonEncode(toMap());

  factory AppNotification.fromJson(String json) =>
      AppNotification.fromMap(jsonDecode(json) as Map<String, dynamic>);
}
