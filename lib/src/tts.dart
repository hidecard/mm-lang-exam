/// On-device text-to-speech (flutter_tts) behind a testable abstraction.
///
/// Honesty rules:
/// - Speech comes only from the device TTS engine; there is no bundled or
///   fake audio and no network call (the app holds no INTERNET permission).
/// - A missing voice is reported as [TtsError.voiceMissing], never as a
///   silent no-op or a pretend success.
/// - Voice data for ko/ja/zh usually needs a one-time download in the
///   system TTS settings; after that it works fully offline. The Settings
///   voice diagnostics section checks and explains this.
library;

import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import "package:flutter_tts/flutter_tts.dart";

import "design.dart";
import "strings.dart";

/// BCP-47 language code spoken for a track. English accent is a user
/// setting ("en-US" default, "en-GB" option).
String ttsLanguageCode(String track, {String englishAccent = "en-US"}) =>
    switch (track) {
      "japan" => "ja-JP",
      "english" => englishAccent == "en-GB" ? "en-GB" : "en-US",
      "china" => "zh-CN",
      _ => "ko-KR",
    };

/// Short sample phrase per track for the Settings voice test.
String ttsSamplePhrase(String track) => switch (track) {
  "japan" => "こんにちは。聞き取りの練習を始めます。",
  "english" => "Hello. Let's start listening practice.",
  "china" => "你好，我们开始听力练习。",
  _ => "안녕하세요. 듣기 연습을 시작합니다.",
};

/// Whether a usable voice exists on this device for a language.
enum VoiceStatus {
  /// Voice installed on-device: speaks fully offline.
  offline,

  /// Language recognised but voice data not downloaded for offline use
  /// (may need network or fail). User should install voice data.
  needsDownload,

  /// No voice for this language on the device.
  missing,

  /// Could not be determined (engine error / unsupported platform query).
  unknown,
}

enum TtsError { none, emptyText, voiceMissing, engineError, stopped }

class TtsResult {
  final bool ok;
  final TtsError error;
  final String? detail;
  const TtsResult.ok() : ok = true, error = TtsError.none, detail = null;
  const TtsResult.fail(this.error, [this.detail]) : ok = false;
}

/// Testable TTS service. [speak] completes when the utterance finishes,
/// is stopped, or fails — callers show a Stop control while waiting and
/// surface [TtsResult] errors instead of failing silently.
abstract class TtsService {
  /// True while any utterance is playing.
  ValueListenable<bool> get speaking;

  /// Speak [text] in [languageCode] at [rate] (1.0 = normal, 0.75 = slow
  /// practice speed). With [dialogue], speaker labels ("민준: …") are
  /// stripped and alternate speakers get a slightly different pitch.
  Future<TtsResult> speak({
    required String text,
    required String languageCode,
    double rate = 1.0,
    bool dialogue = false,
  });

  Future<void> stop();

  /// Voice availability for [languageCode]; [refresh] bypasses the cache
  /// (e.g. after the user installs voice data in system settings).
  Future<VoiceStatus> voiceStatus(String languageCode, {bool refresh = false});
}

class ScriptLine {
  final String speaker;
  final String text;
  const ScriptLine(this.speaker, this.text);
}

final _labelRe = RegExp(r"^([^:：]{1,24})[:：]\s*(.+)$");

/// Split a listening script into spoken lines, dropping speaker labels.
/// Lines without a label continue the previous speaker. A label must
/// contain a letter and no sentence punctuation, so times ("8:00") and
/// plain sentences are not mistaken for speakers.
List<ScriptLine> parseDialogueScript(String script) {
  final lines = <ScriptLine>[];
  for (final raw in script.split("\n")) {
    final line = raw.trim();
    if (line.isEmpty) continue;
    final m = _labelRe.firstMatch(line);
    final label = m?.group(1)?.trim() ?? "";
    final isLabel =
        m != null &&
        label.contains(RegExp(r"[^\d\s]")) &&
        !label.contains(RegExp(r"[.!?。！？,，;；]")) &&
        label.split(RegExp(r"\s+")).length <= 3;
    if (isLabel) {
      lines.add(ScriptLine(label, m.group(2)!.trim()));
    } else if (lines.isNotEmpty) {
      final last = lines.removeLast();
      lines.add(ScriptLine(last.speaker, "${last.text} $line"));
    } else {
      lines.add(ScriptLine("", line));
    }
  }
  return lines.where((l) => l.text.isNotEmpty).toList();
}

/// Real engine: flutter_tts over the platform TTS (Android Google TTS /
/// Xiaomi engine, AVSpeechSynthesizer on macOS, SAPI/UWP on Windows).
class FlutterTtsService implements TtsService {
  final FlutterTts _tts = FlutterTts();
  final ValueNotifier<bool> _speaking = ValueNotifier(false);
  final Map<String, VoiceStatus> _statusCache = {};
  bool _initialised = false;
  int _generation = 0; // bumped by stop()/new speak to cancel line loops

  @override
  ValueListenable<bool> get speaking => _speaking;

  Future<void> _ensureInit() async {
    if (_initialised) return;
    _initialised = true;
    // speak() future resolves when the utterance actually finishes, so
    // dialogue lines play in order and the UI Stop state is truthful.
    await _tts.awaitSpeakCompletion(true);
  }

  @override
  Future<TtsResult> speak({
    required String text,
    required String languageCode,
    double rate = 1.0,
    bool dialogue = false,
  }) async {
    final chunks = dialogue
        ? parseDialogueScript(text)
        : [ScriptLine("", text.trim())];
    if (chunks.isEmpty || chunks.every((c) => c.text.isEmpty)) {
      return const TtsResult.fail(TtsError.emptyText);
    }
    final gen = ++_generation;
    try {
      await _ensureInit();
      await _tts.stop();
      final langResult = await _tts.setLanguage(languageCode);
      if (langResult != 1) {
        _statusCache[languageCode] = VoiceStatus.missing;
        return const TtsResult.fail(TtsError.voiceMissing);
      }
      // flutter_tts rate 0.5 = normal speed on Android (plugin doubles
      // it), Windows and macOS; scale the UI rate (0.75x / 1x) onto that.
      await _tts.setSpeechRate(0.5 * rate.clamp(0.25, 2.0));
      _speaking.value = true;
      final speakers = <String>[];
      for (final chunk in chunks) {
        if (gen != _generation) {
          return const TtsResult.fail(TtsError.stopped);
        }
        if (chunk.speaker.isNotEmpty && !speakers.contains(chunk.speaker)) {
          speakers.add(chunk.speaker);
        }
        final speakerIndex = speakers.indexOf(chunk.speaker);
        // Alternate pitch per speaker so dialogues are followable even
        // with a single installed voice.
        await _tts.setPitch(speakerIndex.isOdd ? 1.12 : 0.94);
        final result = await _tts.speak(chunk.text);
        if (gen != _generation) {
          return const TtsResult.fail(TtsError.stopped);
        }
        if (result != 1) {
          return TtsResult.fail(TtsError.engineError, "speak returned $result");
        }
      }
      return const TtsResult.ok();
    } catch (e) {
      return TtsResult.fail(TtsError.engineError, e.toString());
    } finally {
      if (gen == _generation) _speaking.value = false;
    }
  }

  @override
  Future<void> stop() async {
    _generation++;
    _speaking.value = false;
    try {
      await _tts.stop();
    } catch (_) {
      // Stopping must never crash the study flow.
    }
  }

  @override
  Future<VoiceStatus> voiceStatus(
    String languageCode, {
    bool refresh = false,
  }) async {
    if (!refresh && _statusCache.containsKey(languageCode)) {
      return _statusCache[languageCode]!;
    }
    var status = VoiceStatus.unknown;
    try {
      await _ensureInit();
      // Android: true only when an offline (non-network) voice is
      // installed — the check that matters for this offline app.
      try {
        final installed = await _tts.areLanguagesInstalled([languageCode]);
        if (installed is Map && installed[languageCode] == true) {
          status = VoiceStatus.offline;
        }
      } catch (_) {
        // Non-Android platforms may not implement this query.
      }
      if (status == VoiceStatus.unknown) {
        final available = await _tts.isLanguageAvailable(languageCode);
        status = available == true
            ? (defaultTargetPlatform == TargetPlatform.android
                  ? VoiceStatus.needsDownload
                  : VoiceStatus.offline)
            : VoiceStatus.missing;
      }
    } catch (_) {
      status = VoiceStatus.unknown;
    }
    _statusCache[languageCode] = status;
    return status;
  }
}

/// Shared default used when a widget is built without an injected service
/// (tests inject a fake through AppState instead).
final TtsService defaultTtsService = FlutterTtsService();

/// Small speaker button: tap to hear [text], tap again to stop. Errors
/// (missing voice / engine failure) are shown, never swallowed.
class SpeakButton extends StatefulWidget {
  final String text;
  final String languageCode;
  final TtsService tts;
  final S s;
  final double rate;
  final bool dialogue;
  const SpeakButton({
    super.key,
    required this.text,
    required this.languageCode,
    required this.tts,
    required this.s,
    this.rate = 1.0,
    this.dialogue = false,
  });

  @override
  State<SpeakButton> createState() => _SpeakButtonState();
}

class _SpeakButtonState extends State<SpeakButton> {
  bool _mine = false;

  @override
  void dispose() {
    if (_mine) widget.tts.stop();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_mine) {
      await widget.tts.stop();
      return;
    }
    setState(() => _mine = true);
    final result = await widget.tts.speak(
      text: widget.text,
      languageCode: widget.languageCode,
      rate: widget.rate,
      dialogue: widget.dialogue,
    );
    if (!mounted) return;
    setState(() => _mine = false);
    if (!result.ok && result.error != TtsError.stopped) {
      final s = widget.s;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.error == TtsError.voiceMissing
                ? s.t(
                    "ဒီဘာသာအတွက် အသံ (voice) မရှိသေးပါ — Settings > အသံ စစ်ဆေးရန် တွင် ကြည့်ပါ",
                    "No voice installed for this language yet — see Settings > Voice check",
                  )
                : s.t(
                    "အသံ ဖွင့်မရပါ — ထပ်ကြိုးစားပါ",
                    "Could not play audio — please try again",
                  ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.trackPalette;
    return IconButton(
      visualDensity: VisualDensity.compact,
      tooltip: _mine
          ? widget.s.t("ရပ်ရန်", "Stop")
          : widget.s.t("အသံ နားထောင်ရန်", "Listen"),
      icon: Icon(
        _mine ? Icons.stop_circle_outlined : Icons.volume_up_outlined,
        color: palette.identity,
      ),
      onPressed: widget.text.trim().isEmpty ? null : _toggle,
    );
  }
}
