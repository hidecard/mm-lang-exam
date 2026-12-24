/// Listening player UI + TTS/audio hooks.
///
/// Honesty rule: without a real audio file (or a verified on-device TTS
/// engine) we never present a question as real listening. The UI says
/// "audio not included / read the script" instead, and shows no Play
/// button that is guaranteed to fail.
///
/// TODO(owner): verify an on-device TTS engine (ko/ja/zh/en) on a real
/// phone, or bundle pre-generated audio files, then implement [TtsHook]
/// / [AudioHook] with a real plugin. Until then both hooks report
/// unavailable and the UI falls back to the script.
library;

import "package:flutter/material.dart";

import "design.dart";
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

/// True while no real audio/TTS engine is bundled.
bool get audioEngineAvailable =>
    kTts is! UnavailableTts || kAudio is! UnavailableAudio;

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
              "Audio engine not bundled yet — practise by reading the script",
            );
      if (!started) _showScript = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    final s = widget.s;
    final scheme = Theme.of(context).colorScheme;
    final hasScript = q.audioScript != null && q.audioScript!.isNotEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                audioEngineAvailable
                    ? Icons.headphones
                    : Icons.headphones_outlined,
                color: context.trackPalette.identity,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  audioEngineAvailable
                      ? s.t("Listening အသံဖိုင်", "Listening audio")
                      : s.audioUnavailable,
                  style: const TextStyle(fontSize: 14.5, height: 1.6),
                ),
              ),
            ],
          ),
          if (_message != null) ...[
            const SizedBox(height: 10),
            MessageBanner(
              icon: Icons.info_outline,
              text: _message!,
              isError: true,
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              // No guaranteed-failure Play button: it only appears when a
              // real audio/TTS engine is bundled.
              if (audioEngineAvailable)
                FilledButton.icon(
                  onPressed: _play,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(s.t("ဖွင့်ရန်", "Play")),
                ),
              if (hasScript)
                OutlinedButton.icon(
                  onPressed: () => setState(() => _showScript = !_showScript),
                  icon: Icon(
                    _showScript ? Icons.visibility_off : Icons.visibility,
                  ),
                  label: Text(_showScript ? s.hideScript : s.showScript),
                ),
            ],
          ),
          if (hasScript && _showScript) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: SelectableText(
                q.audioScript!,
                style: const TextStyle(fontSize: 15.5, height: 1.65),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
