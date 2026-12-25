import "package:flutter/foundation.dart";
import "dart:io";

import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mm_lang_exam/src/design.dart";
import "package:mm_lang_exam/src/listening.dart";
import "package:mm_lang_exam/src/logic.dart";
import "package:mm_lang_exam/src/models.dart";
import "package:mm_lang_exam/src/recorder.dart";
import "package:mm_lang_exam/src/skill_hub.dart";
import "package:mm_lang_exam/src/store.dart";
import "package:mm_lang_exam/src/strings.dart";
import "package:mm_lang_exam/src/study_screens.dart";
import "package:mm_lang_exam/src/tts.dart";
import "package:mm_lang_exam/src/voice_settings.dart";

class FakeTts implements TtsService {
  final List<({String text, String languageCode, double rate, bool dialogue})>
  calls = [];
  final ValueNotifier<bool> _speaking = ValueNotifier(false);
  Map<String, VoiceStatus> statuses = {};
  TtsResult nextResult = const TtsResult.ok();
  int stopCalls = 0;

  @override
  ValueListenable<bool> get speaking => _speaking;

  @override
  Future<TtsResult> speak({
    required String text,
    required String languageCode,
    double rate = 1.0,
    bool dialogue = false,
  }) async {
    calls.add((
      text: text,
      languageCode: languageCode,
      rate: rate,
      dialogue: dialogue,
    ));
    return nextResult;
  }

  @override
  Future<void> stop() async => stopCalls++;

  @override
  Future<VoiceStatus> voiceStatus(
    String languageCode, {
    bool refresh = false,
  }) async => statuses[languageCode] ?? VoiceStatus.offline;
}

class FakeRecorder implements VoiceRecorder {
  bool permission = true;
  bool recording = false;
  String? startedPath;
  @override
  bool get isRecording => recording;
  @override
  Future<bool> hasPermission({bool request = true}) async => permission;
  @override
  Future<void> start(String path) async {
    recording = true;
    startedPath = path;
  }

  @override
  Future<String?> stop() async {
    recording = false;
    return startedPath;
  }

  @override
  Future<void> cancel() async => recording = false;
}

class FakePlayer implements AudioFilePlayer {
  final ValueNotifier<bool> _playing = ValueNotifier(false);
  String? playedPath;
  @override
  ValueListenable<bool> get playing => _playing;
  @override
  Future<bool> play(String path) async {
    playedPath = path;
    _playing.value = true;
    return true;
  }

  @override
  Future<void> stop() async => _playing.value = false;
}

Question listeningQ() => const Question(
  id: "lq1",
  track: "korea",
  section: "Listening",
  prompt: "What time?",
  audioScript: "민준: 몇 시에 시작합니까?\n도윤: 아홉 시에 시작합니다.",
  options: ["8", "9", "10", "11"],
  answerIndex: 1,
  explanationMm: "ရှင်းချက်",
);

void setView(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() => tester.view.reset());
}

Widget wrap(Widget child) => MaterialApp(
  theme: appTheme(Brightness.light),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  group("skill classification and counts", () {
    test("sections map to the four skills", () {
      Question q(String section, {String? script, bool mcq = true}) => Question(
        id: section,
        track: "english",
        section: section,
        prompt: "p",
        audioScript: script,
        options: mcq ? const ["a", "b"] : const [],
        answerIndex: mcq ? 0 : -1,
      );
      expect(skillOf(q("Listening")), Skill.listening);
      expect(skillOf(q("Reading", script: "A: hi")), Skill.listening);
      expect(skillOf(q("speaking", mcq: false)), Skill.speaking);
      expect(skillOf(q("writing", mcq: false)), Skill.writing);
      expect(skillOf(q("Writing")), Skill.writing); // HSK MCQ writing
      expect(skillOf(q("Reading")), Skill.reading);
      expect(skillOf(q("Grammar")), Skill.reading);
      expect(skillOf(q("Vocabulary/Kanji")), Skill.reading);
    });

    test("skillStats counts totals, seen, mcq vs prompts", () {
      final qs = [
        listeningQ(),
        const Question(
          id: "s1",
          track: "english",
          section: "speaking",
          prompt: "Talk",
        ),
        const Question(
          id: "r1",
          track: "korea",
          section: "Reading",
          prompt: "Read",
          options: ["a"],
          answerIndex: 0,
        ),
      ];
      final stats = skillStats(qs, {"lq1"});
      expect(stats.map((e) => e.skill), Skill.values);
      expect(stats[0].total, 1);
      expect(stats[0].seen, 1);
      expect(stats[1].prompts, 1);
      expect(stats[2].mcq, 1);
      expect(stats[3].total, 0);
    });

    test("tts language per track and english accent", () {
      expect(ttsLanguageCode("korea"), "ko-KR");
      expect(ttsLanguageCode("japan"), "ja-JP");
      expect(ttsLanguageCode("china"), "zh-CN");
      expect(ttsLanguageCode("english"), "en-US");
      expect(ttsLanguageCode("english", englishAccent: "en-GB"), "en-GB");
    });

    test("dialogue script parsing strips speaker labels", () {
      final lines = parseDialogueScript(
        "민준: 몇 시입니까?\n도윤: 아홉 시입니다.\n계속 말합니다.\nAnnouncer: It starts at 8:00 am.",
      );
      expect(lines.length, 3);
      expect(lines[0].speaker, "민준");
      expect(lines[0].text, "몇 시입니까?");
      expect(lines[1].text, "아홉 시입니다. 계속 말합니다.");
      expect(lines[2].speaker, "Announcer");
      expect(lines[2].text, "It starts at 8:00 am.");
    });
  });

  group("listening player with fake TTS", () {
    testWidgets("practice: play speaks script, rate toggle, script toggle", (
      tester,
    ) async {
      final fake = FakeTts();
      await tester.pumpWidget(
        wrap(
          ListeningPlayer(
            question: listeningQ(),
            s: const S(false),
            tts: fake,
            languageCode: "ko-KR",
          ),
        ),
      );
      await tester.pump();
      // Script hidden by default in practice, toggle available anytime.
      expect(find.textContaining("몇 시에"), findsNothing);
      await tester.tap(find.text("Play"));
      await tester.pump();
      expect(fake.calls.length, 1);
      expect(fake.calls.single.languageCode, "ko-KR");
      expect(fake.calls.single.rate, 1.0);
      expect(fake.calls.single.dialogue, isTrue);
      expect(find.text("Replay"), findsOneWidget);
      expect(find.textContaining("Played 1"), findsOneWidget);
      // Slow speed then replay.
      await tester.tap(find.text("0.75×"));
      await tester.pump();
      await tester.tap(find.text("Replay"));
      await tester.pump();
      expect(fake.calls.length, 2);
      expect(fake.calls.last.rate, 0.75);
      await tester.tap(find.text("Show script"));
      await tester.pump();
      expect(find.textContaining("몇 시에"), findsOneWidget);
    });

    testWidgets("mock: script locked, replays counted via callback", (
      tester,
    ) async {
      final fake = FakeTts();
      var plays = 0;
      await tester.pumpWidget(
        wrap(
          ListeningPlayer(
            question: listeningQ(),
            s: const S(false),
            tts: fake,
            languageCode: "ko-KR",
            mode: ListeningMode.mock,
            playCount: plays,
            onPlay: () => plays++,
          ),
        ),
      );
      await tester.pump();
      expect(find.text("Show script"), findsNothing);
      expect(find.textContaining("script unlocks in review"), findsOneWidget);
      await tester.tap(find.text("Play"));
      await tester.pump();
      // External count is owned by the exam screen, which rebuilds with
      // the new count; here the label stays Play until rebuilt.
      await tester.tap(find.text("Play"));
      await tester.pump();
      expect(plays, 2);
      expect(fake.calls.length, 2);
    });

    testWidgets("missing voice: honest banner, mock script fallback", (
      tester,
    ) async {
      final fake = FakeTts()
        ..statuses = {"ko-KR": VoiceStatus.missing}
        ..nextResult = const TtsResult.fail(TtsError.voiceMissing);
      await tester.pumpWidget(
        wrap(
          ListeningPlayer(
            question: listeningQ(),
            s: const S(false),
            tts: fake,
            languageCode: "ko-KR",
            mode: ListeningMode.mock,
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining("No offline voice"), findsOneWidget);
      // Fallback: script can be revealed, labelled not real listening.
      expect(find.textContaining("not real listening"), findsOneWidget);
      await tester.tap(find.text("Show script"));
      await tester.pump();
      expect(find.textContaining("몇 시에"), findsOneWidget);
    });

    testWidgets("review: script shown by default", (tester) async {
      await tester.pumpWidget(
        wrap(
          ListeningPlayer(
            question: listeningQ(),
            s: const S(false),
            tts: FakeTts(),
            languageCode: "ko-KR",
            mode: ListeningMode.review,
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining("몇 시에"), findsOneWidget);
    });
  });

  group("voice diagnostics", () {
    testWidgets("missing voice state + guidance + test play", (tester) async {
      final fake = FakeTts()
        ..statuses = {
          "ko-KR": VoiceStatus.missing,
          "ja-JP": VoiceStatus.offline,
          "en-US": VoiceStatus.offline,
          "zh-CN": VoiceStatus.needsDownload,
        };
      final state = AppState.test(tts: fake)..langMm = false;
      setView(tester, const Size(400, 900));
      await tester.pumpWidget(wrap(VoiceDiagnosticsSection(state: state)));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining("Voice missing"), findsOneWidget);
      expect(find.textContaining("Voice ready"), findsNWidgets(2));
      expect(find.textContaining("Voice data download needed"), findsOneWidget);
      expect(find.textContaining("Install voice data"), findsOneWidget);
      // Test-play Japan speaks the Japanese sample in ja-JP.
      await tester.tap(find.text("Test").at(1));
      await tester.pump();
      expect(fake.calls.single.languageCode, "ja-JP");
      // English accent toggle switches the checked language.
      await tester.tap(find.text("UK"));
      await tester.pump();
      await tester.pump();
      expect(state.englishAccent, "en-GB");
      expect(find.textContaining("en-GB"), findsOneWidget);
    });
  });

  group("skill hub", () {
    AppState hubState(FakeTts fake) {
      final state = AppState.test(
        tts: fake,
        testPacks: [
          ContentPack(
            packId: "demo",
            track: "english",
            questions: [
              listeningQ(),
              const Question(
                id: "sp1",
                track: "english",
                section: "speaking",
                prompt: "Talk about your town",
                explanationMm: "လမ်းညွှန်",
              ),
              const Question(
                id: "rd1",
                track: "english",
                section: "Reading",
                prompt: "Read this",
                options: ["a", "b"],
                answerIndex: 0,
              ),
              const Question(
                id: "wr1",
                track: "english",
                section: "writing",
                prompt: "Write an essay",
                explanationMm:
                    "Model answer:\nThis is a long enough model answer text for speaking aloud in the test.",
              ),
            ],
          ),
        ],
      )..langMm = false;
      state.selectedTrack = "english";
      state.seenQuestions = {"rd1"};
      return state;
    }

    testWidgets("counts render on phone 320dp and desktop", (tester) async {
      final state = hubState(FakeTts());
      setView(tester, const Size(320, 800));
      await tester.pumpWidget(
        wrap(SkillHubSection(state: state, track: "english")),
      );
      await tester.pump();
      for (final name in ["Listening", "Speaking", "Reading", "Writing"]) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.textContaining("1 questions · seen 1"), findsOneWidget);
      expect(tester.takeException(), isNull);

      setView(tester, const Size(1280, 800));
      await tester.pumpWidget(
        wrap(SkillHubSection(state: state, track: "english")),
      );
      await tester.pump();
      expect(find.text("Listening"), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets("tapping Listening opens lessons, then practice", (
      tester,
    ) async {
      final fake = FakeTts();
      final state = hubState(fake);
      setView(tester, const Size(400, 900));
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(Brightness.light),
          home: Scaffold(
            body: SingleChildScrollView(
              child: SkillHubSection(state: state, track: "english"),
            ),
          ),
        ),
      );
      await tester.tap(find.text("Listening"));
      await tester.pumpAndSettle();
      // Skill lesson list first (demo has none), practice action pinned.
      await tester.tap(find.text("Practice questions"));
      await tester.pumpAndSettle();
      // Practice shows the listening question with a Play button.
      expect(find.text("What time?"), findsOneWidget);
      await tester.tap(find.text("Play"));
      await tester.pump();
      expect(fake.calls.single.languageCode, "en-US");
    });

    testWidgets("tapping Speaking opens lessons, then recorder self-check", (
      tester,
    ) async {
      final fake = FakeTts();
      final recorder = FakeRecorder();
      final player = FakePlayer();
      final state = AppState.test(
        tts: fake,
        recorder: recorder,
        audioPlayer: player,
        testPacks: [
          const ContentPack(
            packId: "demo",
            track: "english",
            questions: [
              Question(
                id: "sp1",
                track: "english",
                section: "speaking",
                prompt: "Talk about your town",
                explanationMm: "လမ်းညွှန်",
              ),
            ],
          ),
        ],
      )..langMm = false;
      setView(tester, const Size(400, 1000));
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(Brightness.light),
          home: WritingSpeakingScreen(
            state: state,
            track: "english",
            speaking: true,
          ),
        ),
      );
      await tester.pump();
      expect(find.text("Record"), findsOneWidget);
      expect(find.textContaining("not AI scoring"), findsOneWidget);
      // Prompt listen button speaks the prompt.
      await tester.tap(find.byIcon(Icons.volume_up_outlined).first);
      await tester.pump();
      expect(fake.calls.single.text, "Talk about your town");
      // Record -> stop -> play back own voice (path_provider mocked;
      // recorder/player are fakes). Real file IO in _toggleRecording
      // needs runAsync inside the fake-async test zone.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel("plugins.flutter.io/path_provider"),
            (call) async => Directory.systemTemp.path,
          );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel("plugins.flutter.io/path_provider"),
              null,
            ),
      );
      await tester.runAsync(() async {
        await tester.tap(find.text("Record"));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      expect(recorder.recording, isTrue);
      expect(find.textContaining("Recording 00:"), findsOneWidget);
      await tester.tap(find.text("Stop"));
      await tester.pump();
      expect(find.text("Play back"), findsOneWidget);
      await tester.tap(find.text("Play back"));
      await tester.pump();
      expect(player.playedPath, contains("speaking-english-0-"));
    });
  });
}
