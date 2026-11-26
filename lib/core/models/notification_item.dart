import 'dart:convert';

import 'package:hive/hive.dart';

import '../utils/map_utils.dart';

class NotificationItem {
  final String id;
  final String title;
  final String body;
  final String category; // 'transaksi', 'tawaran_chat', 'promo_drop'
  final DateTime timestamp;
  bool isRead;
  final Map<String, dynamic>? metadata;

  NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.timestamp,
    this.isRead = false,
    this.metadata,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'body': body,
      'category': category,
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead,
      'metadata': metadata,
    };
  }

  factory NotificationItem.fromMap(Map<String, dynamic> map) {
    return NotificationItem(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      body: map['body']?.toString() ?? '',
      category: map['category']?.toString() ?? 'transaksi',
      timestamp: map['timestamp'] != null || map['createdAt'] != null
          ? DateTime.tryParse(
                  (map['timestamp'] ?? map['createdAt']).toString(),
                ) ??
                DateTime.now()
          : DateTime.now(),
      isRead: map['isRead'] == true,
      metadata: map['metadata'] != null
          ? asStringMapOrNull(map['metadata'])
          : null,
    );
  }
}

/// Manual zero-codegen [TypeAdapter] for persisting [NotificationItem] in Hive.
class NotificationItemAdapter extends TypeAdapter<NotificationItem> {
  static const int typeIdValue = 1;

  @override
  final int typeId = typeIdValue;

  @override
  NotificationItem read(BinaryReader reader) {
    final id = reader.readString();
    final title = reader.readString();
    final body = reader.readString();
    final category = reader.readString();
    final timestampMs = reader.readInt();
    final isRead = reader.readBool();
    final hasMetadata = reader.readBool();
    Map<String, dynamic>? metadata;
    if (hasMetadata) {
      final rawJson = reader.readString();
      metadata = asStringMapOrNull(jsonDecode(rawJson));
    }
    return NotificationItem(
      id: id,
      title: title,
      body: body,
      category: category,
      timestamp: DateTime.fromMillisecondsSinceEpoch(timestampMs),
      isRead: isRead,
      metadata: metadata,
    );
  }

  @override
  void write(BinaryWriter writer, NotificationItem obj) {
    writer
      ..writeString(obj.id)
      ..writeString(obj.title)
      ..writeString(obj.body)
      ..writeString(obj.category)
      ..writeInt(obj.timestamp.millisecondsSinceEpoch)
      ..writeBool(obj.isRead)
      ..writeBool(obj.metadata != null);
    if (obj.metadata != null) {
      writer.writeString(jsonEncode(obj.metadata));
    }
  }
}
