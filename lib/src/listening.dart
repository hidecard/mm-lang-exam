/// Listening player UI + TTS/audio hooks.
///
/// Honesty rule: without a real audio file (or a verified on-device TTS
/// engine) we never present a question as real listening. The UI says
/// "audio coming / read the script" instead.
///
/// TODO(owner): verify an on-device TTS engine (ko/ja/zh/en) on a real
/// phone, or bundle pre-generated audio files, then implement [TtsHook]
/// / [AudioHook] with a real plugin. Until then both hooks report
/// unavailable and the UI falls back to the script.
library;

import "package:flutter/material.dart";

import "models.dart";
import "strings.dart";

/// Text-to-speech hook. Implementations must work fully offline.
abstract class TtsHook {
  /// Returns true only if speech actually started.
  Future<bool> speak(String text, String track);
  Future<void> stop();
}

/// Bundled-audio hook (assets/audio/...).
abstract class AudioHook {
  Future<bool> play(String assetPath);
  Future<void> stop();
}

class UnavailableTts implements TtsHook {
  const UnavailableTts();
  @override
  Future<bool> speak(String text, String track) async => false;
  @override
  Future<void> stop() async {}
}

class UnavailableAudio implements AudioHook {
  const UnavailableAudio();
  @override
  Future<bool> play(String assetPath) async => false;
  @override
  Future<void> stop() async {}
}

/// Default hooks for V1 engine: honestly unavailable until verified.
const TtsHook kTts = UnavailableTts();
const AudioHook kAudio = UnavailableAudio();

class ListeningPlayer extends StatefulWidget {
  final Question question;
  final S s;
  const ListeningPlayer({super.key, required this.question, required this.s});

  @override
  State<ListeningPlayer> createState() => _ListeningPlayerState();
}

class _ListeningPlayerState extends State<ListeningPlayer> {
  bool _showScript = false;
  String? _message;

  Future<void> _play() async {
    final q = widget.question;
    var started = false;
    if (q.audioFile != null && q.audioFile!.isNotEmpty) {
      started = await kAudio.play(q.audioFile!);
    } else if (q.audioScript != null && q.audioScript!.isNotEmpty) {
      started = await kTts.speak(q.audioScript!, q.track);
    }
    if (!mounted) return;
    setState(() {
      _message = started
          ? null
          : widget.s.t(
              "အသံဖွင့်စနစ် မပါသေးပါ — script ဖတ်၍ လေ့ကျင့်ပါ",
              "Audio engine not bundled yet — practise by reading the script");
      if (!started) _showScript = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    final s = widget.s;
    final hasAudio = q.audioFile != null && q.audioFile!.isNotEmpty;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(hasAudio ? Icons.headphones : Icons.headphones_outlined),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasAudio
                      ? s.t("Listening အသံဖိုင်", "Listening audio")
                      : s.audioComing,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              FilledButton.icon(
                onPressed: _play,
                icon: const Icon(Icons.play_arrow),
                label: Text(s.t("ဖွင့်ရန်", "Play")),
              ),
            ]),
            if (_message != null) ...[
              const SizedBox(height: 8),
              Text(_message!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            if (q.audioScript != null && q.audioScript!.isNotEmpty) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _showScript = !_showScript),
                  icon: Icon(_showScript ? Icons.visibility_off : Icons.visibility),
                  label: Text(_showScript ? s.hideScript : s.showScript),
                ),
              ),
              if (_showScript) SelectableText(q.audioScript!),
            ],
          ],
        ),
      ),
    );
  }
}
