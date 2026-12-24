/// Listening player: real on-device TTS playback of the question script.
///
/// Modes:
/// - practice: play/replay freely, speed toggle, script show/hide anytime.
/// - mock: play per question, replays unlimited but counted (the exam
///   timer is the pressure; a hard replay cap would only break flow),
///   script locked until review.
/// - review: script available (shown by default), replay freely.
///
/// Honesty: if the device has no voice for the language, the player says
/// so plainly and points to Settings voice diagnostics; in a mock the
/// script then unlocks as an explicitly-labelled reading fallback rather
/// than leaving the question unanswerable or faking listening.
library;

import "package:flutter/material.dart";

import "design.dart";
import "models.dart";
import "strings.dart";
import "tts.dart";

enum ListeningMode { practice, mock, review }

class ListeningPlayer extends StatefulWidget {
  final Question question;
  final S s;
  final TtsService tts;

  /// BCP-47 code to speak in (from AppState.ttsLanguageFor).
  final String languageCode;
  final ListeningMode mode;

  /// External replay count (mock keeps it per question across navigation).
  final int? playCount;
  final VoidCallback? onPlay;

  ListeningPlayer({
    super.key,
    required this.question,
    required this.s,
    TtsService? tts,
    String? languageCode,
    this.mode = ListeningMode.practice,
    this.playCount,
    this.onPlay,
  }) : tts = tts ?? defaultTtsService,
       languageCode = languageCode ?? ttsLanguageCode(question.track);

  @override
  State<ListeningPlayer> createState() => _ListeningPlayerState();
}

class _ListeningPlayerState extends State<ListeningPlayer> {
  late bool _showScript = widget.mode == ListeningMode.review;
  int _plays = 0;
  double _rate = 1.0;
  bool _speakingMine = false;
  bool _playFailed = false;
  String? _error;
  VoiceStatus _voice = VoiceStatus.unknown;

  int get _playCount => widget.playCount ?? _plays;
  bool get _scriptLocked =>
      widget.mode == ListeningMode.mock &&
      !_playFailed &&
      _voice != VoiceStatus.missing &&
      _voice != VoiceStatus.needsDownload;

  @override
  void initState() {
    super.initState();
    widget.tts.voiceStatus(widget.languageCode).then((status) {
      if (mounted) setState(() => _voice = status);
    });
  }

  @override
  void dispose() {
    if (_speakingMine) widget.tts.stop();
    super.dispose();
  }

  Future<void> _togglePlay() async {
    final s = widget.s;
    if (_speakingMine) {
      await widget.tts.stop();
      return;
    }
    final script = widget.question.audioScript ?? "";
    setState(() {
      _speakingMine = true;
      _error = null;
      _plays++;
    });
    widget.onPlay?.call();
    final result = await widget.tts.speak(
      text: script,
      languageCode: widget.languageCode,
      rate: _rate,
      dialogue: true,
    );
    if (!mounted) return;
    setState(() {
      _speakingMine = false;
      if (!result.ok && result.error != TtsError.stopped) {
        _playFailed = true;
        if (result.error == TtsError.voiceMissing) {
          _voice = VoiceStatus.missing;
          _error = s.t(
            "ဒီဘာသာအတွက် အသံ (voice) မရှိသေးပါ — Settings > အသံ စစ်ဆေးရန် တွင် voice download လုပ်နည်း ကြည့်ပါ",
            "No voice installed for this language yet — see Settings > Voice check for how to install one",
          );
        } else {
          _error = s.t(
            "အသံ ဖွင့်မရပါ — ထပ်ကြိုးစားပါ",
            "Could not play audio — please try again",
          );
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    final s = widget.s;
    final scheme = Theme.of(context).colorScheme;
    final hasScript = q.audioScript != null && q.audioScript!.isNotEmpty;
    final voiceMissing =
        _voice == VoiceStatus.missing || _voice == VoiceStatus.needsDownload;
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
              Icon(Icons.headphones, color: context.trackPalette.identity),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  s.t(
                    "Listening အသံ (ဖုန်း TTS)",
                    "Listening audio (device TTS)",
                  ),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    height: 1.6,
                  ),
                ),
              ),
              if (_playCount > 0)
                MetaTag(
                  icon: Icons.replay,
                  label: s.t(
                    "ဖွင့်ပြီး $_playCount ကြိမ်",
                    "Played $_playCount×",
                  ),
                ),
            ],
          ),
          if (voiceMissing && _error == null) ...[
            const SizedBox(height: 10),
            MessageBanner(
              icon: Icons.volume_off_outlined,
              isError: true,
              text: s.t(
                "ဒီဘာသာအတွက် offline အသံ (voice) မရှိသေးပါ — Settings > အသံ စစ်ဆေးရန် တွင် စစ်ပြီး voice download လုပ်ပါ",
                "No offline voice for this language yet — check Settings > Voice check and install the voice",
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 10),
            MessageBanner(
              icon: Icons.volume_off_outlined,
              text: _error!,
              isError: true,
            ),
          ],
          if (widget.mode == ListeningMode.mock && _scriptLocked) ...[
            const SizedBox(height: 8),
            Text(
              s.t(
                "Mock: script ကို အဖြေစစ်ချိန်မှ ကြည့်နိုင်မည် · ပြန်ဖွင့်နိုင်သည် (အကြိမ်ရေ မှတ်ထားမည်)",
                "Mock: script unlocks in review · replay allowed (plays are counted)",
              ),
              style: TextStyle(
                fontSize: 13,
                height: 1.55,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (widget.mode == ListeningMode.mock && !_scriptLocked) ...[
            const SizedBox(height: 8),
            Text(
              s.t(
                "အသံမရသောကြောင့် script ဖတ်၍ ဖြေနိုင်သည် (listening အစစ် မဟုတ်ပါ)",
                "Audio unavailable, so you may read the script (this is not real listening)",
              ),
              style: TextStyle(
                fontSize: 13,
                height: 1.55,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: hasScript ? _togglePlay : null,
                icon: Icon(_speakingMine ? Icons.stop : Icons.play_arrow),
                label: Text(
                  _speakingMine
                      ? s.t("ရပ်ရန်", "Stop")
                      : _playCount > 0
                      ? s.t("ပြန်ဖွင့်ရန်", "Replay")
                      : s.t("ဖွင့်ရန်", "Play"),
                ),
              ),
              SegmentedButton<double>(
                segments: const [
                  ButtonSegment(value: 0.75, label: Text("0.75×")),
                  ButtonSegment(value: 1.0, label: Text("1×")),
                ],
                selected: {_rate},
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
                onSelectionChanged: (sel) => setState(() => _rate = sel.first),
              ),
              if (hasScript && !_scriptLocked)
                OutlinedButton.icon(
                  onPressed: () => setState(() => _showScript = !_showScript),
                  icon: Icon(
                    _showScript ? Icons.visibility_off : Icons.visibility,
                  ),
                  label: Text(_showScript ? s.hideScript : s.showScript),
                ),
            ],
          ),
          if (hasScript && _showScript && !_scriptLocked) ...[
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
