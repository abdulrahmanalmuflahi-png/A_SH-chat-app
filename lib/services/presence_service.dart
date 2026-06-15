import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

/// Tracks user online/offline status using [WidgetsBindingObserver].
/// Works on Android, iOS, and Web — no platform-specific code.
///
/// Usage:
///   initState  → PresenceService.instance.initialize()
///   dispose    → PresenceService.instance.deactivate()
class PresenceService with WidgetsBindingObserver {
  PresenceService._();
  static final PresenceService instance = PresenceService._();

  bool _active = false;

  void initialize() {
    if (_active) return;
    _active = true;
    WidgetsBinding.instance.addObserver(this);
    setOnline(true);
  }

  void deactivate() {
    if (!_active) return;
    _active = false;
    setOnline(false);
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        setOnline(true);
        break;
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
        setOnline(false);
        break;
      default:
        break;
    }
  }

  Future<void> setOnline(bool value) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({
        'isOnline': value,
        'lastSeen': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Silently ignore — doc may not exist yet on first signup
    }
  }
}
