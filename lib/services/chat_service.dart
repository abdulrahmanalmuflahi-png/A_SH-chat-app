import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

import '../models/message_model.dart';

/// Singleton service for all chat Firestore / Storage operations.
/// Uses XFile + Uint8List + putData — works on Android, iOS, and Web.
class ChatService {
  ChatService._();
  static final ChatService instance = ChatService._();

  final _db      = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;
  final _auth    = FirebaseAuth.instance;

  // ─── Stream ────────────────────────────────────────────────────────────────

  Stream<List<ChatMessage>> get messagesStream => _db
      .collection('chat')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map(ChatMessage.fromFirestore).toList());

  // ─── Private helpers ───────────────────────────────────────────────────────

  Future<Map<String, dynamic>> _userData() async {
    final doc = await _db.collection('users').doc(_uid).get();
    return doc.data()!;
  }

  String get _uid => _auth.currentUser!.uid;
  String get _ts  => DateTime.now().millisecondsSinceEpoch.toString();

  Map<String, dynamic> _base(Map<String, dynamic> user) => {
        'createdAt'          : FieldValue.serverTimestamp(),
        'userId'             : _uid,
        'username'           : user['username'],
        'userImage'          : user['image_url'],
        'deletedFor'         : <String>[],
        'deletedForEveryone' : false,
      };

  // ─── Send text ─────────────────────────────────────────────────────────────

  Future<void> sendTextMessage(String text, {ReplyData? replyTo}) async {
    final user = await _userData();
    await _db.collection('chat').add({
      ..._base(user),
      'text' : text,
      'type' : MessageType.text.name,
      if (replyTo != null) 'replyTo': replyTo.toMap(),
    });
  }

  // ─── Send image ────────────────────────────────────────────────────────────
  // XFile.readAsBytes() works on Android, iOS, and Web (blob URLs included).
  // putData(Uint8List) works everywhere; putFile(File) crashes on Web.

  Future<void> sendImageMessage(XFile xfile, {ReplyData? replyTo}) async {
    final user  = await _userData();
    final bytes = await xfile.readAsBytes();

    final ref = _storage.ref().child('chat_images/${_uid}_$_ts.jpg');
    await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
    final url = await ref.getDownloadURL();

    await _db.collection('chat').add({
      ..._base(user),
      'text'     : '',
      'type'     : MessageType.image.name,
      'mediaUrl' : url,
      if (replyTo != null) 'replyTo': replyTo.toMap(),
    });
  }

  // ─── Send voice ────────────────────────────────────────────────────────────
  // Caller reads file bytes on mobile (dart:io File.readAsBytes).
  // Voice is disabled on Web so this is never called there.

  Future<void> sendVoiceMessage(
    Uint8List bytes,
    int durationSeconds, {
    ReplyData? replyTo,
  }) async {
    final user = await _userData();

    final ref = _storage.ref().child('voice_messages/${_uid}_$_ts.aac');
    await ref.putData(bytes, SettableMetadata(contentType: 'audio/aac'));
    final url = await ref.getDownloadURL();

    await _db.collection('chat').add({
      ..._base(user),
      'text'          : '',
      'type'          : MessageType.voice.name,
      'mediaUrl'      : url,
      'audioDuration' : durationSeconds,
      if (replyTo != null) 'replyTo': replyTo.toMap(),
    });
  }

  // ─── Delete ────────────────────────────────────────────────────────────────

  Future<void> deleteForMe(String messageId) async {
    await _db.collection('chat').doc(messageId).update({
      'deletedFor': FieldValue.arrayUnion([_uid]),
    });
  }

  Future<void> deleteForEveryone(String messageId) async {
    await _db.collection('chat').doc(messageId).update({
      'deletedForEveryone' : true,
      'text'               : '',
      'mediaUrl'           : FieldValue.delete(),
    });
  }
}
