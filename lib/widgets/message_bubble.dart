import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../l10n/translations.dart';
import '../models/message_model.dart';
import '../services/chat_service.dart';
import 'voice_message_player.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.isMe,
    required this.isFirstInSequence,
    required this.isOnline,
    required this.onReply,
  });

  final ChatMessage message;
  final bool isMe;
  final bool isFirstInSequence;
  final bool isOnline;
  final VoidCallback onReply;

  // ─── Long-press options sheet ──────────────────────────────────────────────

  void _showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) {
        final scheme = Theme.of(context).colorScheme;
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              if (!message.deletedForEveryone) ...[
                // Reply
                _Option(
                  icon: Icons.reply_rounded,
                  label: AppLanguage.t('reply'),
                  color: scheme.primary,
                  onTap: () {
                    Navigator.pop(context);
                    onReply();
                  },
                ),

                // Copy (text only)
                if (message.type == MessageType.text &&
                    message.text.isNotEmpty)
                  _Option(
                    icon: Icons.copy_rounded,
                    label: AppLanguage.t('copy_text'),
                    color: scheme.primary,
                    onTap: () {
                      Navigator.pop(context);
                      Clipboard.setData(
                          ClipboardData(text: message.text));
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                        content: Text(AppLanguage.t('copied')),
                        duration: const Duration(seconds: 1),
                        behavior: SnackBarBehavior.floating,
                      ));
                    },
                  ),
              ],

              // Delete for me (always available)
              _Option(
                icon: Icons.delete_outline_rounded,
                label: AppLanguage.t('delete_for_me'),
                color: Colors.orange,
                onTap: () {
                  Navigator.pop(context);
                  ChatService.instance.deleteForMe(message.id);
                },
              ),

              // Delete for everyone (own messages, not yet deleted)
              if (isMe && !message.deletedForEveryone)
                _Option(
                  icon: Icons.delete_forever_rounded,
                  label: AppLanguage.t('delete_for_everyone'),
                  color: Colors.red,
                  onTap: () {
                    Navigator.pop(context);
                    ChatService.instance
                        .deleteForEveryone(message.id);
                  },
                ),

              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  // ─── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final scheme     = Theme.of(context).colorScheme;
    final bubbleColor = isMe ? const Color(0xFFE8E8E8) : scheme.primary;
    final textColor  = isMe ? Colors.black87 : Colors.white;

    return GestureDetector(
      onLongPress: () => _showOptions(context),
      child: Padding(
        padding: EdgeInsets.only(
          top: isFirstInSequence ? 12 : 2,
          left: 8,
          right: 8,
          bottom: 2,
        ),
        child: Row(
          mainAxisAlignment:
              isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // Avatar — other user, first in sequence
            if (!isMe && isFirstInSequence)
              _Avatar(imageUrl: message.userImage, isOnline: isOnline)
            else if (!isMe)
              const SizedBox(width: 44),

            const SizedBox(width: 6),

            // Bubble column
            Flexible(
              child: Column(
                crossAxisAlignment: isMe
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  // Username + online badge
                  if (!isMe && isFirstInSequence)
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 3),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            message.username,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: scheme.primary,
                            ),
                          ),
                          if (isOnline) ...[
                            const SizedBox(width: 5),
                            Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: Colors.green,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              AppLanguage.t('online'),
                              style: const TextStyle(
                                  fontSize: 10, color: Colors.green),
                            ),
                          ],
                        ],
                      ),
                    ),

                  // The bubble itself
                  Container(
                    constraints: const BoxConstraints(maxWidth: 280),
                    decoration: BoxDecoration(
                      color: message.deletedForEveryone
                          ? Colors.grey[100]
                          : bubbleColor,
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(18),
                        topRight: const Radius.circular(18),
                        bottomLeft: isMe
                            ? const Radius.circular(18)
                            : Radius.zero,
                        bottomRight: isMe
                            ? Radius.zero
                            : const Radius.circular(18),
                      ),
                      border: message.deletedForEveryone
                          ? Border.all(color: Colors.grey[300]!)
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.only(
                        topLeft: const Radius.circular(18),
                        topRight: const Radius.circular(18),
                        bottomLeft: isMe
                            ? const Radius.circular(18)
                            : Radius.zero,
                        bottomRight: isMe
                            ? Radius.zero
                            : const Radius.circular(18),
                      ),
                      child: _BubbleBody(
                        message:     message,
                        isMe:        isMe,
                        bubbleColor: bubbleColor,
                        textColor:   textColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Avatar — own messages, first in sequence
            if (isMe && isFirstInSequence) ...[
              const SizedBox(width: 6),
              _Avatar(imageUrl: message.userImage, isOnline: isOnline),
            ] else if (isMe)
              const SizedBox(width: 50),
          ],
        ),
      ),
    );
  }
}

// ─── Avatar with optional green-dot ────────────────────────────────────────────

class _Avatar extends StatelessWidget {
  const _Avatar({required this.imageUrl, required this.isOnline});

  final String imageUrl;
  final bool   isOnline;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: 18,
          backgroundImage:
              imageUrl.isNotEmpty ? NetworkImage(imageUrl) : null,
          child: imageUrl.isEmpty
              ? const Icon(Icons.person, size: 18)
              : null,
        ),
        if (isOnline)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: Colors.green,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

// ─── Bubble body (reply strip + content) ───────────────────────────────────────

class _BubbleBody extends StatelessWidget {
  const _BubbleBody({
    required this.message,
    required this.isMe,
    required this.bubbleColor,
    required this.textColor,
  });

  final ChatMessage message;
  final bool        isMe;
  final Color       bubbleColor;
  final Color       textColor;

  @override
  Widget build(BuildContext context) {
    // ── Deleted placeholder ──
    if (message.deletedForEveryone) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.block_rounded, size: 15, color: Colors.grey),
            const SizedBox(width: 6),
            Text(
              AppLanguage.t('deleted_message'),
              style: const TextStyle(
                color: Colors.grey,
                fontStyle: FontStyle.italic,
                fontSize: 13,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Reply preview strip
        if (message.replyTo != null)
          _ReplyStrip(reply: message.replyTo!, isMe: isMe),

        // Main content
        _content(context),
      ],
    );
  }

  Widget _content(BuildContext context) {
    switch (message.type) {
      case MessageType.image:
        return _ImageBubble(
          url: message.mediaUrl ?? '',
          textColor: textColor,
        );

      case MessageType.voice:
        return Padding(
          padding: const EdgeInsets.all(10),
          child: VoiceMessagePlayer(
            audioUrl: message.mediaUrl ?? '',
            durationSeconds: message.audioDuration ?? 0,
            isMe: isMe,
          ),
        );

      case MessageType.text:
      default:
        return Padding(
          padding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Text(
            message.text,
            style: TextStyle(color: textColor, fontSize: 15, height: 1.35),
          ),
        );
    }
  }
}

// ─── Reply preview strip ────────────────────────────────────────────────────────

class _ReplyStrip extends StatelessWidget {
  const _ReplyStrip({required this.reply, required this.isMe});

  final ReplyData reply;
  final bool      isMe;

  @override
  Widget build(BuildContext context) {
    final barColor = isMe
        ? Theme.of(context).colorScheme.primary
        : Colors.white;
    final bg = isMe
        ? Colors.black.withAlpha(15)
        : Colors.white.withAlpha(35);
    final fg = isMe ? Colors.black87 : Colors.white;

    return Container(
      margin:  const EdgeInsets.only(top: 8, left: 8, right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: barColor, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            reply.username,
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 11,
                color: barColor),
          ),
          const SizedBox(height: 2),
          Text(
            reply.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: fg.withAlpha(170)),
          ),
        ],
      ),
    );
  }
}

// ─── Image bubble with fullscreen tap ──────────────────────────────────────────

class _ImageBubble extends StatelessWidget {
  const _ImageBubble({required this.url, required this.textColor});

  final String url;
  final Color  textColor;

  void _openFullscreen(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: Center(
          child: InteractiveViewer(
            child: Image.network(url, fit: BoxFit.contain),
          ),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => _openFullscreen(context),
      child: Image.network(
        url,
        width: 230,
        height: 230,
        fit: BoxFit.cover,
        loadingBuilder: (_, child, progress) {
          if (progress == null) return child;
          return Container(
            width: 230,
            height: 230,
            color: Colors.black12,
            child: const Center(child: CircularProgressIndicator()),
          );
        },
        errorBuilder: (_, __, ___) => Container(
          width: 160,
          height: 80,
          color: Colors.black12,
          child: Icon(Icons.broken_image_outlined,
              color: textColor.withAlpha(100)),
        ),
      ),
    );
  }
}

// ─── Bottom-sheet option tile ───────────────────────────────────────────────────

class _Option extends StatelessWidget {
  const _Option({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String   label;
  final Color    color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: color),
      title: Text(label,
          style: TextStyle(
              color: color, fontWeight: FontWeight.w500)),
      onTap: onTap,
    );
  }
}
