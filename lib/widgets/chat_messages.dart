import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../l10n/translations.dart';
import '../models/message_model.dart';
import '../services/chat_service.dart';
import 'message_bubble.dart';

class ChatMessages extends StatefulWidget {
  const ChatMessages({super.key, required this.onReply});

  final void Function(ChatMessage message) onReply;

  @override
  State<ChatMessages> createState() => _ChatMessagesState();
}

class _ChatMessagesState extends State<ChatMessages> {
  /// uid → isOnline, kept live by a Firestore snapshot stream.
  final Map<String, bool> _online = {};
  StreamSubscription<QuerySnapshot>? _usersSub;

  @override
  void initState() {
    super.initState();
    _usersSub = FirebaseFirestore.instance
        .collection('users')
        .snapshots()
        .listen((snap) {
      if (!mounted) return;
      setState(() {
        for (final doc in snap.docs) {
          _online[doc.id] =
              (doc.data() as Map<String, dynamic>)['isOnline'] as bool? ??
                  false;
        }
      });
    });
  }

  @override
  void dispose() {
    _usersSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = FirebaseAuth.instance.currentUser!;

    return StreamBuilder<List<ChatMessage>>(
      stream: ChatService.instance.messagesStream,
      builder: (_, snap) {
        // ── Loading ──
        if (snap.connectionState == ConnectionState.waiting &&
            !snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        // ── Error ──
        if (snap.hasError) {
          return Center(child: Text(AppLanguage.t('something_wrong')));
        }

        // ── Filter: hide messages deleted for this user ──
        final all = snap.data ?? [];
        final messages = all
            .where((m) => !m.deletedFor.contains(me.uid))
            .toList();

        // ── Empty state ──
        if (messages.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.chat_bubble_outline_rounded,
                  size: 64,
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withAlpha(70),
                ),
                const SizedBox(height: 12),
                Text(
                  AppLanguage.t('no_messages'),
                  style: const TextStyle(
                      color: Colors.grey, fontSize: 15),
                ),
              ],
            ),
          );
        }

        // ── Message list (reversed: newest at bottom) ──
        return ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          reverse: true,
          itemCount: messages.length,
          itemBuilder: (_, i) {
            final msg  = messages[i];
            final next = i + 1 < messages.length ? messages[i + 1] : null;

            // "first in sequence" = the previous (visually higher/older) message
            //  is from a different user, so we show the avatar + name.
            final isFirstInSequence =
                next == null || next.userId != msg.userId;
            final isMe = me.uid == msg.userId;

            return MessageBubble(
              key: ValueKey(msg.id),
              message: msg,
              isMe: isMe,
              isFirstInSequence: isFirstInSequence,
              isOnline: _online[msg.userId] ?? false,
              onReply: () => widget.onReply(msg),
            );
          },
        );
      },
    );
  }
}
