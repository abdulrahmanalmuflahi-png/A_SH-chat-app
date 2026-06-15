import 'dart:async';
import 'dart:io' show File;
import 'dart:typed_data';

import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:record/record.dart';

import '../l10n/translations.dart';
import '../models/message_model.dart';
import '../services/chat_service.dart';

// path_provider + permission_handler: imported but only CALLED on !kIsWeb
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

class NewMessage extends StatefulWidget {
  const NewMessage({
    super.key,
    required this.replyingTo,
    required this.onClearReply,
  });

  final ChatMessage? replyingTo;
  final VoidCallback onClearReply;

  @override
  NewMessageState createState() => NewMessageState();
}

/// Public so [ChatScreen] can call [focusField] via GlobalKey.
class NewMessageState extends State<NewMessage> {
  final _controller = TextEditingController();
  final _focusNode  = FocusNode();
  final _recorder   = AudioRecorder();

  bool    _showEmoji   = false;
  bool    _isRecording = false;
  bool    _isSending   = false;
  bool    _hasText     = false;
  int     _recordSecs  = 0;
  String? _recordPath; // file path on mobile | dummy string on Web
  Timer?  _recordTimer;

  // ─── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      final has = _controller.text.trim().isNotEmpty;
      if (has != _hasText) setState(() => _hasText = has);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    _recordTimer?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  // ─── Public API ────────────────────────────────────────────────────────────

  void focusField() {
    setState(() => _showEmoji = false);
    _focusNode.requestFocus();
  }

  // ─── Emoji ─────────────────────────────────────────────────────────────────

  void _toggleEmoji() {
    final next = !_showEmoji;
    setState(() => _showEmoji = next);
    if (next) {
      _focusNode.unfocus();
    } else {
      _focusNode.requestFocus();
    }
  }

  // ─── Send text ─────────────────────────────────────────────────────────────

  Future<void> _sendText() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    _controller.clear();
    final reply = _buildReply();
    widget.onClearReply();
    await ChatService.instance.sendTextMessage(text, replyTo: reply);
  }

  // ─── Image ─────────────────────────────────────────────────────────────────

  void _showImageSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Wrap(children: [
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: Text(AppLanguage.t('camera')),
            onTap: () { Navigator.pop(context); _pickImage(ImageSource.camera); },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(AppLanguage.t('gallery')),
            onTap: () { Navigator.pop(context); _pickImage(ImageSource.gallery); },
          ),
        ]),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    final xfile = await ImagePicker().pickImage(
        source: source, imageQuality: 75, maxWidth: 1200);
    if (xfile == null || !mounted) return;
    setState(() => _isSending = true);
    try {
      await ChatService.instance
          .sendImageMessage(xfile, replyTo: _buildReply());
      widget.onClearReply();
    } catch (e) {
      _snack('Failed to send image: $e');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  // ─── Voice recording — works on Android, iOS, AND Web ─────────────────────
  //
  // How it works on each platform:
  //   Mobile : path_provider gives a real temp path → record writes AAC file
  //            → stop() returns same path → File.readAsBytes() → upload
  //   Web    : path is a dummy string (ignored by record package)
  //            → stop() returns a blob: URL → XFile(blobUrl).readAsBytes()
  //            fetches the blob bytes → upload
  //
  // Result: Uint8List in both cases → putData() → Firebase Storage ✅

  Future<void> _startRecording() async {
    // ── Permission ──────────────────────────────────────────────────────────
    // On Web the browser shows its own mic dialog when start() is called.
    // permission_handler is only needed on mobile.
    if (!kIsWeb) {
      final status = await Permission.microphone.request();
      if (!status.isGranted) {
        _snack(AppLanguage.t('mic_permission'));
        return;
      }
    }

    // ── Recording path ──────────────────────────────────────────────────────
    // On Web the path is ignored by the record package, but the parameter
    // is still required, so we pass a placeholder string.
    if (kIsWeb) {
      _recordPath = 'recording_${DateTime.now().millisecondsSinceEpoch}.aac';
    } else {
      final dir = await getTemporaryDirectory();
      _recordPath =
          '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.aac';
    }

    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000),
      path: _recordPath!,
    );

    setState(() { _isRecording = true; _recordSecs = 0; });

    _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _recordSecs++);
    });
  }

  Future<void> _stopRecording() async {
    if (!_isRecording) return; // guard: ignore tap vs hold mistakes

    _recordTimer?.cancel();
    final duration = _recordSecs; // save before reset

    // stop() returns:
    //   Mobile → the file path (same as _recordPath)
    //   Web    → a blob: URL  (e.g. "blob:http://localhost:PORT/uuid")
    final returnedPath = await _recorder.stop();

    setState(() { _isRecording = false; _recordSecs = 0; });

    if (returnedPath == null || duration < 1) return;

    // ── Read bytes (cross-platform) ─────────────────────────────────────────
    Uint8List bytes;
    try {
      if (kIsWeb) {
        // XFile can handle blob: URLs on Web — readAsBytes() does a fetch() call
        bytes = await XFile(returnedPath).readAsBytes();
      } else {
        // On mobile, returnedPath is a regular file path
        bytes = await File(returnedPath).readAsBytes();
      }
    } catch (e) {
      _snack('Could not read recording: $e');
      return;
    }

    setState(() => _isSending = true);
    try {
      await ChatService.instance.sendVoiceMessage(
        bytes, duration, replyTo: _buildReply());
      widget.onClearReply();
    } catch (e) {
      _snack('Failed to send voice: $e');
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  // ─── Helpers ───────────────────────────────────────────────────────────────

  ReplyData? _buildReply() {
    final r = widget.replyingTo;
    if (r == null) return null;
    return ReplyData(
        messageId: r.id, text: r.previewText,
        username: r.username, type: r.type);
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3)));
  }

  String _fmtSecs(int s) =>
      '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Reply strip
        if (widget.replyingTo != null)
          _ReplyStrip(message: widget.replyingTo!, onCancel: widget.onClearReply),

        const Divider(height: 1),

        // Input area
        Container(
          color: scheme.surface,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: _isRecording
              ? _RecordingBar(duration: _fmtSecs(_recordSecs), onStop: _stopRecording)
              : _isSending
                  ? Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(children: [
                        const SizedBox(width: 18, height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                        const SizedBox(width: 12),
                        Text(AppLanguage.t('sending'),
                            style: const TextStyle(color: Colors.grey)),
                      ]),
                    )
                  : _InputRow(
                      controller:    _controller,
                      focusNode:     _focusNode,
                      showEmoji:     _showEmoji,
                      hasText:       _hasText,
                      onEmojiToggle: _toggleEmoji,
                      onCamera:      _showImageSheet,
                      onSend:        _sendText,
                      onRecordStart: _startRecording,
                      onRecordStop:  _stopRecording,
                      onTapField: () {
                        if (_showEmoji) setState(() => _showEmoji = false);
                      },
                    ),
        ),

        // Emoji picker
        if (_showEmoji)
          SizedBox(
            height: 280,
            child: EmojiPicker(
              textEditingController: _controller,
              config: Config(
                height: 280,
                checkPlatformCompatibility: true,
                emojiViewConfig: EmojiViewConfig(
                  emojiSizeMax: 28 *
                      (defaultTargetPlatform == TargetPlatform.iOS
                          ? 1.20 : 1.0),
                  backgroundColor: scheme.surface,
                ),
                categoryViewConfig: CategoryViewConfig(
                  indicatorColor:    scheme.primary,
                  iconColorSelected: scheme.primary,
                ),
                bottomActionBarConfig:
                    BottomActionBarConfig(backgroundColor: scheme.surface),
              ),
            ),
          ),
      ],
    );
  }
}

// ─── Input row ────────────────────────────────────────────────────────────────

class _InputRow extends StatelessWidget {
  const _InputRow({
    required this.controller,
    required this.focusNode,
    required this.showEmoji,
    required this.hasText,
    required this.onEmojiToggle,
    required this.onCamera,
    required this.onSend,
    required this.onRecordStart,
    required this.onRecordStop,
    required this.onTapField,
  });

  final TextEditingController controller;
  final FocusNode  focusNode;
  final bool       showEmoji;
  final bool       hasText;
  final VoidCallback onEmojiToggle;
  final VoidCallback onCamera;
  final VoidCallback onSend;
  final VoidCallback onRecordStart;
  final VoidCallback onRecordStop;
  final VoidCallback onTapField;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        // Emoji
        _Btn(icon: showEmoji ? Icons.keyboard_alt_outlined
                             : Icons.emoji_emotions_outlined,
             color: scheme.primary, onTap: onEmojiToggle,
             tooltip: AppLanguage.t('emoji')),

        // Text field
        Expanded(
          child: TextField(
            controller: controller,
            focusNode:  focusNode,
            textCapitalization: TextCapitalization.sentences,
            autocorrect: true,
            maxLines: 5, minLines: 1,
            onTap: onTapField,
            decoration: InputDecoration(
              hintText:  AppLanguage.t('send_message'),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none),
              filled: true,
              fillColor: scheme.surfaceContainerHighest.withAlpha(110),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
          ),
        ),

        // Camera
        _Btn(icon: Icons.camera_alt_outlined, color: scheme.primary,
             onTap: onCamera, tooltip: AppLanguage.t('camera')),

        // Send OR mic
        if (hasText)
          _Btn(icon: Icons.send_rounded, color: Colors.white,
               bgColor: scheme.primary, onTap: onSend, tooltip: 'Send')
        else
          // Mic works on Android, iOS, AND Web now
          Tooltip(
            message: AppLanguage.t('hold_to_record'),
            child: GestureDetector(
              onLongPressStart: (_) => onRecordStart(),
              onLongPressEnd:   (_) => onRecordStop(),
              child: Container(
                width: 42, height: 42,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                    shape: BoxShape.circle, color: scheme.primary),
                child: const Icon(Icons.mic_rounded,
                    color: Colors.white, size: 22),
              ),
            ),
          ),
      ],
    );
  }
}

// ─── Recording bar ────────────────────────────────────────────────────────────

class _RecordingBar extends StatelessWidget {
  const _RecordingBar({required this.duration, required this.onStop});
  final String duration;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      const SizedBox(width: 12),
      const Icon(Icons.circle, color: Colors.red, size: 13),
      const SizedBox(width: 8),
      Text(AppLanguage.t('recording'),
          style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600)),
      const SizedBox(width: 8),
      Text(duration,
          style: const TextStyle(fontFamily: 'monospace',
              fontWeight: FontWeight.bold)),
      const Spacer(),
      IconButton(
        icon: const Icon(Icons.stop_circle_rounded,
            color: Colors.red, size: 30),
        tooltip: 'Stop & send',
        onPressed: onStop,
      ),
      const SizedBox(width: 4),
    ]);
  }
}

// ─── Reply strip ──────────────────────────────────────────────────────────────

class _ReplyStrip extends StatelessWidget {
  const _ReplyStrip({required this.message, required this.onCancel});
  final ChatMessage  message;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      color: scheme.surfaceContainerHighest.withAlpha(130),
      padding: const EdgeInsets.only(left: 12, right: 4, top: 8, bottom: 8),
      child: Row(children: [
        Container(
          width: 3, height: 36,
          decoration: BoxDecoration(
              color: scheme.primary, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${AppLanguage.t('replying_to')} ${message.username}',
                style: TextStyle(fontWeight: FontWeight.bold,
                    fontSize: 12, color: scheme.primary),
              ),
              const SizedBox(height: 2),
              Text(message.previewText,
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        ),
        IconButton(
            icon: const Icon(Icons.close, size: 18),
            color: Colors.grey, onPressed: onCancel),
      ]),
    );
  }
}

// ─── Reusable circular button ─────────────────────────────────────────────────

class _Btn extends StatelessWidget {
  const _Btn({
    required this.icon,
    required this.color,
    this.bgColor,
    required this.onTap,
    required this.tooltip,
  });

  final IconData icon;
  final Color    color;
  final Color?   bgColor;
  final VoidCallback onTap;
  final String   tooltip;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42, height: 42,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(shape: BoxShape.circle, color: bgColor),
          child: Icon(icon, color: color, size: 22),
        ),
      ),
    );
  }
}
