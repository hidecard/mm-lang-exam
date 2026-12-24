/// Settings voice diagnostics: per-language on-device TTS voice status
/// (offline / needs download / missing), a test-play button per language,
/// the English accent choice, and honest install guidance.
///
/// The app itself needs no INTERNET permission for this: voice data is
/// downloaded once by the system TTS engine in Android Settings, then
/// listening works fully offline.
library;

import "package:flutter/material.dart";

import "design.dart";
import "logic.dart";
import "store.dart";
import "tts.dart";

class VoiceDiagnosticsSection extends StatefulWidget {
  final AppState state;
  const VoiceDiagnosticsSection({super.key, required this.state});

  @override
  State<VoiceDiagnosticsSection> createState() =>
      _VoiceDiagnosticsSectionState();
}

class _VoiceDiagnosticsSectionState extends State<VoiceDiagnosticsSection> {
  Map<String, VoiceStatus> _status = {};
  bool _checking = true;
  String? _playingTrack;

  AppState get state => widget.state;

  @override
  void initState() {
    super.initState();
    _check(refresh: false);
  }

  Future<void> _check({required bool refresh}) async {
    setState(() => _checking = true);
    final result = <String, VoiceStatus>{};
    for (final t in kTracks) {
      result[t.id] = await state.tts.voiceStatus(
        state.ttsLanguageFor(t.id),
        refresh: refresh,
      );
    }
    if (!mounted) return;
    setState(() {
      _status = result;
      _checking = false;
    });
  }

  Future<void> _testPlay(String track) async {
    final s = state.s;
    if (_playingTrack == track) {
      await state.tts.stop();
      return;
    }
    setState(() => _playingTrack = track);
    final result = await state.tts.speak(
      text: ttsSamplePhrase(track),
      languageCode: state.ttsLanguageFor(track),
    );
    if (!mounted) return;
    setState(() => _playingTrack = null);
    if (!result.ok && result.error != TtsError.stopped) {
      if (result.error == TtsError.voiceMissing) {
        setState(() => _status = {..._status, track: VoiceStatus.missing});
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.error == TtsError.voiceMissing
                ? s.t(
                    "အသံ (voice) မရှိသေးပါ — အောက်က ညွှန်ကြားချက်အတိုင်း download လုပ်ပါ",
                    "Voice not installed yet — follow the steps below to download it",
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

  (IconData, Color, String) _statusUi(
    BuildContext context,
    VoiceStatus status,
  ) {
    final s = state.s;
    final sem = context.semantic;
    return switch (status) {
      VoiceStatus.offline => (
        Icons.check_circle,
        sem.correct,
        s.t("အသံရှိသည် (offline ရသည်)", "Voice ready (works offline)"),
      ),
      VoiceStatus.needsDownload => (
        Icons.download_outlined,
        sem.warning,
        s.t("Voice download လုပ်ရန် လိုသည်", "Voice data download needed"),
      ),
      VoiceStatus.missing => (
        Icons.volume_off_outlined,
        sem.wrong,
        s.t("အသံ မရှိသေးပါ", "Voice missing"),
      ),
      VoiceStatus.unknown => (
        Icons.help_outline,
        Theme.of(context).colorScheme.onSurfaceVariant,
        s.t("စစ်၍ မရပါ — Test နှိပ်၍ စမ်းပါ", "Unknown — tap Test to try"),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final anyMissing = _status.values.any(
      (v) => v == VoiceStatus.missing || v == VoiceStatus.needsDownload,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: s.t("အသံ စစ်ဆေးရန် (Voice check)", "Voice check"),
          icon: Icons.record_voice_over_outlined,
          trailing: IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: s.t("ပြန်စစ်ရန်", "Re-check"),
            icon: const Icon(Icons.refresh),
            onPressed: _checking ? null : () => _check(refresh: true),
          ),
        ),
        Text(
          s.t(
            "Listening အသံသည် ဖုန်းထဲက TTS အသံကို သုံးသည်။ Voice ရှိလျှင် internet မလိုဘဲ offline ရသည်။",
            "Listening uses your phone's built-in TTS voice. With the voice installed it works fully offline.",
          ),
          style: const TextStyle(height: 1.6),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              for (var i = 0; i < kTracks.length; i++) ...[
                if (i > 0) const Divider(indent: 16, endIndent: 16),
                Builder(
                  builder: (context) {
                    final t = kTracks[i];
                    final palette = context.paletteFor(t.id);
                    final status = _status[t.id] ?? VoiceStatus.unknown;
                    final ui = _statusUi(context, status);
                    return ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: palette.container,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(ui.$1, color: ui.$2, size: 22),
                      ),
                      title: Text(
                        s.mm ? "${t.nameMm} · ${t.nameEn}" : t.nameEn,
                      ),
                      subtitle: Text(
                        _checking
                            ? s.t("စစ်နေပါသည်…", "Checking…")
                            : "${state.ttsLanguageFor(t.id)} · ${ui.$3}",
                      ),
                      trailing: OutlinedButton.icon(
                        onPressed: () => _testPlay(t.id),
                        icon: Icon(
                          _playingTrack == t.id ? Icons.stop : Icons.play_arrow,
                          size: 18,
                        ),
                        label: Text(s.t("စမ်းရန်", "Test")),
                      ),
                    );
                  },
                ),
              ],
              const Divider(indent: 16, endIndent: 16),
              ListTile(
                leading: const Icon(Icons.language_outlined),
                title: Text(s.t("English အသံ", "English accent")),
                subtitle: Text(
                  s.t(
                    "Listening / vocab အသံအတွက်",
                    "For English listening and vocabulary audio",
                  ),
                ),
                trailing: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: "en-US", label: Text("US")),
                    ButtonSegment(value: "en-GB", label: Text("UK")),
                  ],
                  selected: {state.englishAccent},
                  showSelectedIcon: false,
                  style: SegmentedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onSelectionChanged: (sel) {
                    state.setEnglishAccent(sel.first);
                    _check(refresh: true);
                  },
                ),
              ),
            ],
          ),
        ),
        if (anyMissing && !_checking) ...[
          const SizedBox(height: 12),
          MessageBanner(
            icon: Icons.info_outline,
            text: s.t(
              "Voice download လုပ်ရန် (internet တစ်ကြိမ်သာ လိုသည်): Android Settings > Accessibility > Text-to-speech output > engine ဘေးက gear > Install voice data တွင် Korean / Japanese / Chinese / English ကို download လုပ်ပါ။ Xiaomi ဖုန်းတွင် Settings ရှာဖွေမှုတွင် \"Text-to-speech\" ဟု ရိုက်ရှာပါ။ ပြီးလျှင် ဒီစာမျက်နှာတွင် ပြန်စစ်ရန် နှိပ်ပါ။",
              "To install a voice (internet needed once): Android Settings > Accessibility > Text-to-speech output > gear next to the engine > Install voice data, then download Korean / Japanese / Chinese / English. On Xiaomi phones, search Settings for \"Text-to-speech\". Afterwards tap Re-check here.",
            ),
          ),
        ],
      ],
    );
  }
}
