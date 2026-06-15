import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import '../l10n/translations.dart';
import '../models/message_model.dart';
import '../screens/settings_screen.dart';
import '../services/presence_service.dart';
import '../widgets/chat_messages.dart';
import '../widgets/new_message.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  /// Lifted reply state — shared between [ChatMessages] ↔ [NewMessage].
  ChatMessage? _replyingTo;

  /// Lets ChatScreen call [NewMessageState.focusField] after setting a reply.
  final _newMsgKey = GlobalKey<NewMessageState>();

  @override
  void initState() {
    super.initState();
    PresenceService.instance.initialize();
    _setupFcm();
  }

  @override
  void dispose() {
    PresenceService.instance.deactivate();
    super.dispose();
  }

  // ─── FCM setup ─────────────────────────────────────────────────────────────

  Future<void> _setupFcm() async {
    final fcm = FirebaseMessaging.instance;
    await fcm.requestPermission(alert: true, badge: true, sound: true);
    await fcm.subscribeToTopic('chat');

    // Save / refresh token in Firestore so the Cloud Function can target it
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final token = await fcm.getToken();
      if (token != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .update({'fcmToken': token});
      }
      fcm.onTokenRefresh.listen((t) {
        FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .update({'fcmToken': t});
      });
    }

    // Show foreground messages as a SnackBar (system handles background/killed)
    FirebaseMessaging.onMessage.listen((msg) {
      if (!mounted) return;
      final n = msg.notification;
      if (n == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${n.title}: ${n.body}'),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
    });
  }

  // ─── Reply helpers ─────────────────────────────────────────────────────────

  void _setReply(ChatMessage msg) {
    setState(() => _replyingTo = msg);
    // Open keyboard and dismiss emoji picker
    _newMsgKey.currentState?.focusField();
  }

  void _clearReply() => setState(() => _replyingTo = null);

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: scheme.primary,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLanguage.t('app_title'),
              style: const TextStyle(
                  fontWeight: FontWeight.bold, color: Colors.white),
            ),
            // Live count of users currently online
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .where('isOnline', isEqualTo: true)
                  .snapshots(),
              builder: (_, snap) {
                final count =
                    snap.hasData ? snap.data!.docs.length : 0;
                if (count == 0) return const SizedBox.shrink();
                return Text(
                  '$count ${AppLanguage.t('online')}',
                  style: const TextStyle(
                      fontSize: 12, color: Colors.white70),
                );
              },
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: AppLanguage.t('settings'),
            icon: const Icon(Icons.settings_outlined, color: Colors.white),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                  builder: (_) => const SettingsScreen()),
            ),
          ),
          IconButton(
            tooltip: AppLanguage.t('logout'),
            icon: const Icon(Icons.exit_to_app, color: Colors.white),
            onPressed: () async {
              await PresenceService.instance.setOnline(false);
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(child: ChatMessages(onReply: _setReply)),
          NewMessage(
            key: _newMsgKey,
            replyingTo: _replyingTo,
            onClearReply: _clearReply,
          ),
        ],
      ),
    );
  }
}
