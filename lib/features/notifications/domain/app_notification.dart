class AppNotification {
  const AppNotification({
    required this.id,
    required this.eventType,
    required this.title,
    required this.payload,
    required this.createdAt,
    required this.readAt,
  });

  final String id;
  final String eventType;
  final String title;
  final Map<String, Object?> payload;
  final DateTime? createdAt;
  final DateTime? readAt;

  bool get isRead => readAt != null;

  String get detail {
    for (final key in const ['detail', 'message', 'body', 'status']) {
      final value = payload[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.replaceAll('_', ' ');
      }
    }
    return eventType
        .split(RegExp(r'[._\s]+'))
        .where((part) => part.isNotEmpty)
        .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }

  AppNotification markRead(DateTime at) => AppNotification(
    id: id,
    eventType: eventType,
    title: title,
    payload: payload,
    createdAt: createdAt,
    readAt: at,
  );

  factory AppNotification.fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final eventType = json['event_type'] ?? json['eventType'];
    final title = json['title'];
    final payload = json['payload'];
    if (id is! String || id.isEmpty || eventType is! String) {
      throw const FormatException('Notification response is invalid.');
    }
    return AppNotification(
      id: id,
      eventType: eventType,
      title: title is String && title.isNotEmpty ? title : _label(eventType),
      payload: payload is Map ? Map<String, Object?>.from(payload) : const {},
      createdAt: _date(json['created_at'] ?? json['createdAt']),
      readAt: _date(json['read_at'] ?? json['readAt']),
    );
  }
}

DateTime? _date(Object? value) {
  if (value == null) return null;
  if (value is! String) {
    throw const FormatException('Notification timestamp is invalid.');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw const FormatException('Notification timestamp is invalid.');
  }
  return parsed;
}

String _label(String value) => value
    .split(RegExp(r'[._\s]+'))
    .where((part) => part.isNotEmpty)
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join(' ');
