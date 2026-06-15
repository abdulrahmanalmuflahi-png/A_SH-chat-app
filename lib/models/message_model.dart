import 'package:cloud_firestore/cloud_firestore.dart';

enum MessageType { text, image, voice }

// ─── Reply data embedded inside a message ────────────────────────────────────

class ReplyData {
  final String messageId;
  final String text;
  final String username;
  final MessageType type;

  const ReplyData({
    required this.messageId,
    required this.text,
    required this.username,
    required this.type,
  });

  Map<String, dynamic> toMap() => {
        'messageId': messageId,
        'text': text,
        'username': username,
        'type': type.name,
      };

  factory ReplyData.fromMap(Map<String, dynamic> map) => ReplyData(
        messageId: map['messageId'] as String? ?? '',
        text: map['text'] as String? ?? '',
        username: map['username'] as String? ?? '',
        type: MessageType.values.firstWhere(
          (e) => e.name == (map['type'] as String?),
          orElse: () => MessageType.text,
        ),
      );
}

// ─── Main chat message ────────────────────────────────────────────────────────

class ChatMessage {
  final String id;
  final String text;
  final MessageType type;
  final String? mediaUrl;
  final int? audioDuration; // seconds
  final DateTime createdAt;
  final String userId;
  final String username;
  final String userImage;
  final List<String> deletedFor; // UIDs who deleted it for themselves
  final bool deletedForEveryone;
  final ReplyData? replyTo;

  const ChatMessage({
    required this.id,
    required this.text,
    required this.type,
    this.mediaUrl,
    this.audioDuration,
    required this.createdAt,
    required this.userId,
    required this.username,
    required this.userImage,
    required this.deletedFor,
    required this.deletedForEveryone,
    this.replyTo,
  });

  factory ChatMessage.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return ChatMessage(
      id: doc.id,
      text: data['text'] as String? ?? '',
      type: MessageType.values.firstWhere(
        (e) => e.name == (data['type'] as String? ?? 'text'),
        orElse: () => MessageType.text,
      ),
      mediaUrl: data['mediaUrl'] as String?,
      audioDuration: data['audioDuration'] as int?,
      createdAt:
          (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      userId: data['userId'] as String? ?? '',
      username: data['username'] as String? ?? '',
      userImage: data['userImage'] as String? ?? '',
      deletedFor:
          List<String>.from(data['deletedFor'] as List? ?? []),
      deletedForEveryone:
          data['deletedForEveryone'] as bool? ?? false,
      replyTo: data['replyTo'] != null
          ? ReplyData.fromMap(
              data['replyTo'] as Map<String, dynamic>)
          : null,
    );
  }

  /// Short one-line preview used in reply strips and notifications.
  String get previewText {
    if (deletedForEveryone) return '🚫 Deleted message';
    switch (type) {
      case MessageType.image:
        return '📷 Photo';
      case MessageType.voice:
        return '🎵 Voice Message';
      case MessageType.text:
        final t = text;
        return t.length > 60 ? '${t.substring(0, 57)}...' : t;
    }
  }
}
