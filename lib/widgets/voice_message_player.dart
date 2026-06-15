import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

/// Audio player widget embedded inside a message bubble.
/// Uses [UrlSource] (HTTPS Firebase Storage URL) — works on Android, iOS, Web.
class VoiceMessagePlayer extends StatefulWidget {
  const VoiceMessagePlayer({
    super.key,
    required this.audioUrl,
    required this.durationSeconds,
    required this.isMe,
  });

  final String audioUrl;
  final int durationSeconds;
  final bool isMe;

  @override
  State<VoiceMessagePlayer> createState() => _VoiceMessagePlayerState();
}

class _VoiceMessagePlayerState extends State<VoiceMessagePlayer> {
  final _player = AudioPlayer();

  PlayerState _state    = PlayerState.stopped;
  Duration    _position = Duration.zero;
  late Duration _total;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _total = Duration(seconds: widget.durationSeconds);

    _player.onPlayerStateChanged.listen((s) {
      if (mounted) setState(() => _state = s);
    });
    _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _total = d);
    });
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _position = Duration.zero);
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      if (_state == PlayerState.playing) {
        await _player.pause();
      } else {
        if (_state == PlayerState.completed ||
            _position >= _total) {
          await _player.seek(Duration.zero);
        }
        await _player.play(UrlSource(widget.audioUrl));
      }
    } catch (_) {
      if (mounted) setState(() => _hasError = true);
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isPlaying = _state == PlayerState.playing;
    final fg      = widget.isMe ? Colors.black87 : Colors.white;
    final fgLight = widget.isMe ? Colors.black45 : Colors.white70;
    final progress = _total.inMilliseconds > 0
        ? (_position.inMilliseconds / _total.inMilliseconds)
            .clamp(0.0, 1.0)
        : 0.0;

    return SizedBox(
      width: 220,
      child: Row(
        children: [
          // Play / pause button
          GestureDetector(
            onTap: _hasError ? null : _toggle,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fg.withAlpha(28),
              ),
              child: Icon(
                _hasError
                    ? Icons.error_outline
                    : isPlaying
                        ? Icons.pause_rounded
                        : Icons.play_arrow_rounded,
                color: fg,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 4),

          // Slider + timestamps
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SliderTheme(
                  data: SliderThemeData(
                    trackHeight: 2.5,
                    thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 5),
                    overlayShape: const RoundSliderOverlayShape(
                        overlayRadius: 10),
                    activeTrackColor:   fg,
                    inactiveTrackColor: fgLight,
                    thumbColor:         fg,
                    overlayColor:       fg.withAlpha(28),
                  ),
                  child: Slider(
                    value: progress.toDouble(),
                    onChanged: _hasError
                        ? null
                        : (v) async {
                            final pos = Duration(
                              milliseconds:
                                  (v * _total.inMilliseconds).round(),
                            );
                            await _player.seek(pos);
                          },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_fmt(_position),
                          style: TextStyle(
                              fontSize: 10, color: fgLight)),
                      Text(_fmt(_total),
                          style: TextStyle(
                              fontSize: 10, color: fgLight)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
