/// App state + local JSON persistence + content-pack loading.
///
/// Startup rule: runApp immediately, then load asynchronously behind a
/// loading UI. Never await storage before the first frame.
/// Progress is stored locally only; backup/restore is a JSON file/text.
library;

import "dart:convert";
import "dart:io" show File;

import "package:flutter/foundation.dart";
import "package:flutter/services.dart" show rootBundle;
import "package:path_provider/path_provider.dart";

import "logic.dart";
import "models.dart";
import "recorder.dart";
import "strings.dart";
import "tts.dart";

class Attempt {
  final String track, mockId, title;
  final double fraction;
  final DateTime at;
  const Attempt(this.track, this.mockId, this.title, this.fraction, this.at);
  Map<String, dynamic> toJson({bool forBackup = false}) => {
    "track": track,
    "mockId": mockId,
    "title": title,
    "fraction": fraction,
    "at": at.toIso8601String(),
  };
  factory Attempt.fromJson(Map<String, dynamic> j) => Attempt(
    (j["track"] ?? "").toString(),
    (j["mockId"] ?? "").toString(),
    (j["title"] ?? "").toString(),
    (j["fraction"] as num?)?.toDouble() ?? 0,
    DateTime.tryParse((j["at"] ?? "").toString()) ?? DateTime.now(),
  );
}

class WrongEntry {
  final String questionId, track;
  SrsState srs;
  int wrongCount;
  WrongEntry(this.questionId, this.track, this.srs, this.wrongCount);
  Map<String, dynamic> toJson({bool forBackup = false}) => {
    "questionId": questionId,
    "track": track,
    "srs": srs.toJson(),
    "wrongCount": wrongCount,
  };
  factory WrongEntry.fromJson(Map<String, dynamic> j) => WrongEntry(
    j["questionId"].toString(),
    (j["track"] ?? "").toString(),
    SrsState.fromJson(
      Map<String, dynamic>.from((j["srs"] as Map?) ?? const {}),
    ),
    (j["wrongCount"] as num?)?.toInt() ?? 1,
  );
}

class AppState extends ChangeNotifier {
  bool loaded = false;
  String? loadError;
  List<ContentPack> packs = [];
  List<LessonPack> lessonPacks = [];

  bool langMm = true;

  /// English TTS accent: "en-US" (default) or "en-GB" (persisted).
  String englishAccent = "en-US";

  /// Audio services (injectable fakes in tests). On-device TTS for
  /// listening/vocab/lesson speech; recorder + player for speaking
  /// self-check. All offline; no INTERNET permission anywhere.
  final TtsService tts;
  final VoiceRecorder recorder;
  final AudioFilePlayer audioPlayer;

  /// Currently selected track for the shell/dashboard (persisted).
  String selectedTrack = "korea";

  /// Daily goal in questions/cards (persisted, adjustable).
  int dailyGoal = 20;

  /// Activity count per day key, for the daily-goal ring (persisted).
  Map<String, int> activityCountByDay = {};
  LicenceScope licence = LicenceScope.none;
  String? licenceKey;

  /// 1-device-1-key binding: persisted random device code. Reinstall
  /// generates a new code, so the seller must re-issue the key.
  String deviceCode = generateDeviceCode();
  Map<String, DateTime> examDates = {}; // track -> date

  List<Attempt> attempts = [];
  Map<String, WrongEntry> wrongBook = {}; // questionId -> entry
  Map<String, SrsState> vocabSrs = {}; // vocabId -> state
  Set<String> seenQuestions = {};
  Set<String> completedLessons = {}; // lessonId
  Map<String, double> checkpointBest = {}; // lessonId -> best fraction
  Set<String> activityDays = {};
  // Answer log for weak-topic analysis: [track, topic, correct]
  List<List<dynamic>> answerLog = [];

  final bool _testMode;
  // Service construction is guarded: a plugin whose constructor touches a
  // platform channel (flutter_tts does) must never take startup down with
  // it — worst case that one feature reports errors when used. Callers
  // must still ensure the binding exists first (see main.dart/startup.dart:
  // constructing AppState before runApp/ensureInitialized was the v0.3.0
  // black-screen root cause).
  AppState({
    TtsService? tts,
    VoiceRecorder? recorder,
    AudioFilePlayer? audioPlayer,
  }) : _testMode = false,
       tts = tts ?? _safeTts(),
       recorder = recorder ?? _safeRecorder(),
       audioPlayer = audioPlayer ?? _safePlayer();
  AppState.test({
    List<ContentPack> testPacks = const [],
    List<LessonPack> testLessonPacks = const [],
    TtsService? tts,
    VoiceRecorder? recorder,
    AudioFilePlayer? audioPlayer,
  }) : _testMode = true,
       tts = tts ?? _safeTts(),
       recorder = recorder ?? _safeRecorder(),
       audioPlayer = audioPlayer ?? _safePlayer() {
    packs = testPacks;
    lessonPacks = testLessonPacks;
    loaded = true;
  }

  S get s => S(langMm);

  /// BCP-47 TTS language for a track (English follows the accent setting).
  String ttsLanguageFor(String track) =>
      ttsLanguageCode(track, englishAccent: englishAccent);

  void setEnglishAccent(String accent) {
    englishAccent = accent == "en-GB" ? "en-GB" : "en-US";
    save();
    notifyListeners();
  }

  bool unlocked(String track) => scopeUnlocks(licence, track);

  // --- content accessors ---------------------------------------------------
  // Pack-derived lists cached by pack identity (reload invalidates):
  // these were rebuilt (spread of thousands) on every widget build.
  List<ContentPack>? _packCacheSource;
  final Map<String, List<Question>> _questionCache = {};
  final Map<String, List<Vocab>> _vocabCache = {};
  final Map<String, List<MockExam>> _mockCache = {};
  void _checkPackCache() {
    if (!identical(_packCacheSource, packs)) {
      _packCacheSource = packs;
      _questionCache.clear();
      _vocabCache.clear();
      _mockCache.clear();
    }
  }

  List<Question> questionsFor(String track) {
    _checkPackCache();
    return _questionCache.putIfAbsent(
      track,
      () => [
        for (final p in packs.where((p) => p.track == track)) ...p.questions,
      ],
    );
  }

  List<Vocab> vocabFor(String track) {
    _checkPackCache();
    return _vocabCache.putIfAbsent(
      track,
      () => [for (final p in packs.where((p) => p.track == track)) ...p.vocab],
    );
  }

  List<MockExam> mocksFor(String track) {
    _checkPackCache();
    return _mockCache.putIfAbsent(
      track,
      () => [for (final p in packs.where((p) => p.track == track)) ...p.mocks],
    );
  }

  // Sorted-lesson cache (1000+ lessons/track): keyed by pack identity so
  // a reload (new list instance) naturally invalidates it.
  List<LessonPack>? _lessonCacheSource;
  final Map<String, List<Lesson>> _lessonCache = {};
  final Map<String, List<Lesson>> _mainLessonCache = {};
  final Map<String, List<Lesson>> _skillLessonCache = {};
  final Map<String, Set<String>> _freeLessonCache = {};

  /// All lessons for a track across lesson packs, in display order
  /// (main level ladder first, then the four skills).
  /// Empty when no lesson packs are listed/loaded (graceful empty state).
  List<Lesson> lessonsFor(String track) {
    if (!identical(_lessonCacheSource, lessonPacks)) {
      _lessonCacheSource = lessonPacks;
      _lessonCache.clear();
      _mainLessonCache.clear();
      _skillLessonCache.clear();
      _freeLessonCache.clear();
    }
    return _lessonCache.putIfAbsent(
      track,
      () => sortedLessons([
        for (final p in lessonPacks)
          for (final l in p.lessons)
            if (l.track == track) l,
      ]),
    );
  }

  /// Main level-ladder lessons only (no skill lessons). Cached: this
  /// re-filtered + re-sorted ~450 lessons on every call (per row build).
  List<Lesson> mainLessonsFor(String track) => _mainLessonCache.putIfAbsent(
    track,
    () => sortedMainLessons(lessonsFor(track)),
  );

  /// Skill lessons only, optionally for one skill (150 per skill/track).
  List<Lesson> skillLessonsFor(String track, [Skill? skill]) =>
      _skillLessonCache.putIfAbsent(
        "$track-${skill?.name ?? "all"}",
        () => sortedSkillLessons(lessonsFor(track), skill),
      );

  /// Free lesson ids for a track, computed once. lessonIsFree() scans +
  /// sorts the whole track, and LessonRow called it for every row built
  /// while scrolling — the main scroll-jank cause at 1000+ lessons/track.
  Set<String> freeLessonIds(String track) => _freeLessonCache.putIfAbsent(
    track,
    () => {
      for (final l in lessonsFor(track))
        if (lessonIsFree(l, lessonsFor(track))) l.id,
    },
  );

  bool isFreeLesson(Lesson lesson) =>
      freeLessonIds(lesson.track).contains(lesson.id);

  bool canOpen(Lesson lesson) =>
      isFreeLesson(lesson) || scopeUnlocks(licence, lesson.track);

  bool isLessonComplete(String lessonId) => completedLessons.contains(lessonId);

  /// Main-ladder progress (drives continue-learning / next lesson).
  LessonProgress lessonProgressFor(String track) =>
      lessonProgress(mainLessonsFor(track), completedLessons);

  /// Progress across main + skill lessons.
  LessonProgress allLessonProgressFor(String track) =>
      lessonProgress(lessonsFor(track), completedLessons);

  LessonProgress skillLessonProgressFor(String track, Skill skill) =>
      lessonProgress(skillLessonsFor(track, skill), completedLessons);

  Lesson? nextLessonFor(String track) =>
      nextLesson(lessonsFor(track), completedLessons);

  bool canOpenLessonInTrack(Lesson lesson) => canOpen(lesson);

  Question? questionById(String id) {
    for (final p in packs) {
      for (final q in p.questions) {
        if (q.id == id) return q;
      }
    }
    return null;
  }

  List<Question> mockQuestions(MockExam mock) => [
    for (final id in mock.questionIds)
      if (questionById(id) != null) questionById(id)!,
  ];

  double? bestFraction(String mockId) {
    double? best;
    for (final a in attempts.where((a) => a.mockId == mockId)) {
      if (best == null || a.fraction > best) best = a.fraction;
    }
    return best;
  }

  List<WrongEntry> wrongFor(String track) =>
      wrongBook.values.where((e) => e.track == track).toList()
        ..sort((a, b) => a.srs.due.compareTo(b.srs.due));

  int dueVocabCount(String track) {
    final now = DateTime.now();
    return vocabFor(track).where((v) {
      final st = vocabSrs[v.id];
      return st == null || st.dueOn(now);
    }).length;
  }

  int get streak => currentStreak(activityDays, DateTime.now());

  void _bumpActivity() {
    final key = dayKey(DateTime.now());
    activityDays.add(key);
    activityCountByDay[key] = (activityCountByDay[key] ?? 0) + 1;
  }

  /// Questions/cards done today, for the daily-goal ring.
  int get todayActivity => activityCountByDay[dayKey(DateTime.now())] ?? 0;

  /// Last 7 days (oldest first) as studied-or-not, today last.
  List<bool> get weekActivity {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return [
      for (var i = 6; i >= 0; i--)
        activityDays.contains(dayKey(today.subtract(Duration(days: i)))),
    ];
  }

  int attemptsFor(String mockId) =>
      attempts.where((a) => a.mockId == mockId).length;

  DateTime? lastAttemptFor(String mockId) {
    DateTime? last;
    for (final a in attempts.where((a) => a.mockId == mockId)) {
      if (last == null || a.at.isAfter(last)) last = a.at;
    }
    return last;
  }

  void setSelectedTrack(String track) {
    if (selectedTrack == track) return;
    selectedTrack = track;
    save();
    notifyListeners();
  }

  void setDailyGoal(int goal) {
    dailyGoal = goal.clamp(1, 500);
    save();
    notifyListeners();
  }

  // --- recording -----------------------------------------------------------
  void recordAnswer(Question q, bool correct) {
    seenQuestions.add(q.id);
    answerLog.add([q.track, q.topic.isEmpty ? q.section : q.topic, correct]);
    if (answerLog.length > 5000) {
      answerLog = answerLog.sublist(answerLog.length - 5000);
    }
    _bumpActivity();
    if (!correct) {
      final e = wrongBook[q.id];
      if (e == null) {
        wrongBook[q.id] = WrongEntry(
          q.id,
          q.track,
          srsReview(SrsState(), Grade.again),
          1,
        );
      } else {
        e.wrongCount++;
        e.srs = srsReview(e.srs, Grade.again);
      }
    }
    save();
    notifyListeners();
  }

  void reviewWrong(Question q, bool correct) {
    final e = wrongBook[q.id];
    if (e != null) {
      e.srs = srsReview(e.srs, correct ? Grade.good : Grade.again);
      if (correct && e.srs.intervalDays >= 21) wrongBook.remove(q.id);
    }
    recordAnswer(q, correct);
  }

  void gradeVocab(Vocab v, Grade g) {
    vocabSrs[v.id] = srsReview(vocabSrs[v.id] ?? SrsState(), g);
    _bumpActivity();
    save();
    notifyListeners();
  }

  void recordAttempt(MockExam mock, MockResult r) {
    attempts.add(
      Attempt(mock.track, mock.id, mock.title, r.fraction, DateTime.now()),
    );
    _bumpActivity();
    save();
    notifyListeners();
  }

  void markLessonComplete(Lesson lesson) {
    if (completedLessons.add(lesson.id)) {
      _bumpActivity();
    }
    save();
    notifyListeners();
  }

  /// Explicit complete button; tapping again undoes completion.
  void toggleLessonComplete(Lesson lesson) {
    if (completedLessons.contains(lesson.id)) {
      completedLessons.remove(lesson.id);
    } else {
      completedLessons.add(lesson.id);
      _bumpActivity();
    }
    save();
    notifyListeners();
  }

  /// Record a checkpoint attempt; a pass marks the lesson complete.
  /// Returns true when the checkpoint was passed.
  bool recordCheckpoint(Lesson lesson, CheckpointResult result) {
    final best = checkpointBest[lesson.id] ?? 0;
    if (result.fraction > best) checkpointBest[lesson.id] = result.fraction;
    _bumpActivity();
    if (result.passed) completedLessons.add(lesson.id);
    save();
    notifyListeners();
    return result.passed;
  }

  void setLangMm(bool v) {
    langMm = v;
    save();
    notifyListeners();
  }

  void setExamDate(String track, DateTime? d) {
    if (d == null) {
      examDates.remove(track);
    } else {
      examDates[track] = d;
    }
    save();
    notifyListeners();
  }

  /// Verify + apply an Ed25519 licence key bound to this device.
  LicenceCheck applyLicenceKey(String key) {
    final check = checkLicenceKey(key, deviceCode: deviceCode);
    if (!check.ok) return check;
    licence = check.scope;
    licenceKey = key.trim().toUpperCase();
    save();
    notifyListeners();
    return check;
  }

  // --- loading / persistence ----------------------------------------------
  /// Load content packs + saved progress. [onStage] reports progress for
  /// the startup splash/diagnostics. JSON decode + model parsing of the
  /// ~57MB bundled content runs in a background isolate (compute) so the
  /// splash spinner never freezes on the UI thread; falls back to inline
  /// parsing if the isolate path fails.
  Future<void> load({void Function(String stage)? onStage}) async {
    try {
      onStage?.call("manifest ဖတ်နေပါသည်…");
      final manifestRaw = await rootBundle.loadString(
        "assets/content/manifest.json",
      );
      final decoded = jsonDecode(manifestRaw);
      final files = <String>[];
      final lessonFiles = <String>[];
      if (decoded is Map) {
        if (decoded["packs"] is List) {
          files.addAll((decoded["packs"] as List).map((e) => e.toString()));
        }
        // Missing "lessonPacks" key = no lessons yet (not an error).
        if (decoded["lessonPacks"] is List) {
          lessonFiles.addAll(
            (decoded["lessonPacks"] as List).map((e) => e.toString()),
          );
        }
      } else if (decoded is List) {
        files.addAll(decoded.map((e) => e.toString()));
      }
      // Per-file tolerance: one missing/broken pack must not block the rest.
      final errors = <String>[];
      final loadedPacks = <ContentPack>[];
      for (final f in files) {
        try {
          onStage?.call("$f ဖတ်နေပါသည်…");
          final raw = await rootBundle.loadString("assets/content/$f");
          loadedPacks.add(await _parsePack(raw));
        } catch (e) {
          errors.add("$f: $e");
        }
      }
      packs = loadedPacks;
      final loadedLessonPacks = <LessonPack>[];
      for (final f in lessonFiles) {
        try {
          onStage?.call("$f ဖတ်နေပါသည်…");
          final raw = await rootBundle.loadString("assets/content/$f");
          loadedLessonPacks.add(await _parseLessonPack(raw));
        } catch (e) {
          // Missing lesson file: skip it, lessons show an empty state.
          errors.add("$f: $e");
        }
      }
      lessonPacks = loadedLessonPacks;
      if (errors.isNotEmpty) loadError = errors.join("\n");
    } catch (e) {
      loadError = e.toString();
    }
    if (!_testMode) {
      onStage?.call("တိုးတက်မှု ဖတ်နေပါသည်… (progress)");
      try {
        final file = await _stateFile();
        if (await file.exists()) {
          _applyJson(
            Map<String, dynamic>.from(
              jsonDecode(await file.readAsString()) as Map,
            ),
          );
        }
      } catch (_) {
        // Corrupt state must never block startup; start fresh.
      }
    }
    loaded = true;
    save(); // persist device code on first run
    notifyListeners();
  }

  Future<File> _stateFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File("${dir.path}/mm_lang_exam_state.json");
  }

  Future<File> backupFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File("${dir.path}/mm_lang_exam_backup.json");
  }

  Map<String, dynamic> toJson({bool forBackup = false}) => {
    "app": "mm-lang-exam",
    "version": 1,
    "langMm": langMm,
    "englishAccent": englishAccent,
    "selectedTrack": selectedTrack,
    "dailyGoal": dailyGoal,
    "activityCountByDay": activityCountByDay,
    "licence": licence.name,
    // Device binding never travels in a backup: restoring on another
    // device keeps that device's code and the key stops verifying.
    if (!forBackup) "deviceCode": deviceCode,
    if (!forBackup) "licenceKey": licenceKey,
    "examDates": {
      for (final e in examDates.entries) e.key: e.value.toIso8601String(),
    },
    "attempts": attempts.map((a) => a.toJson()).toList(),
    "wrongBook": wrongBook.values.map((e) => e.toJson()).toList(),
    "vocabSrs": {for (final e in vocabSrs.entries) e.key: e.value.toJson()},
    "seenQuestions": seenQuestions.toList(),
    "completedLessons": completedLessons.toList(),
    "checkpointBest": checkpointBest,
    "activityDays": activityDays.toList(),
    "answerLog": answerLog,
  };

  void _applyJson(Map<String, dynamic> j, {bool fromBackup = false}) {
    langMm = j["langMm"] != false;
    // Additive key: older backups import with the en-US default.
    englishAccent = j["englishAccent"] == "en-GB" ? "en-GB" : "en-US";
    // Additive keys: older backups import with defaults.
    final sel = (j["selectedTrack"] ?? "korea").toString();
    selectedTrack = kTracks.any((t) => t.id == sel) ? sel : "korea";
    dailyGoal = ((j["dailyGoal"] as num?)?.toInt() ?? 20).clamp(1, 500);
    activityCountByDay = {
      for (final e in ((j["activityCountByDay"] as Map?) ?? const {}).entries)
        e.key.toString(): (e.value as num?)?.toInt() ?? 0,
    };
    if (!fromBackup) {
      final savedCode = (j["deviceCode"] ?? "").toString();
      if (isValidDeviceCode(savedCode)) deviceCode = savedCode;
    }
    // Re-verify the stored key against this device on every load:
    // old placeholder keys and other-device keys unlock nothing.
    licenceKey = j["licenceKey"] as String?;
    licence = licenceKey == null
        ? LicenceScope.none
        : verifyLicenceKey(licenceKey!, deviceCode: deviceCode);
    examDates = {
      for (final e in ((j["examDates"] as Map?) ?? const {}).entries)
        e.key.toString():
            DateTime.tryParse(e.value.toString()) ?? DateTime.now(),
    };
    attempts = ((j["attempts"] as List?) ?? const [])
        .map((e) => Attempt.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    wrongBook = {
      for (final e in ((j["wrongBook"] as List?) ?? const []))
        (e as Map)["questionId"].toString(): WrongEntry.fromJson(
          Map<String, dynamic>.from(e),
        ),
    };
    vocabSrs = {
      for (final e in ((j["vocabSrs"] as Map?) ?? const {}).entries)
        e.key.toString(): SrsState.fromJson(
          Map<String, dynamic>.from(e.value as Map),
        ),
    };
    seenQuestions = ((j["seenQuestions"] as List?) ?? const [])
        .map((e) => e.toString())
        .toSet();
    // Additive keys: older backups without them import as no lessons done.
    completedLessons = ((j["completedLessons"] as List?) ?? const [])
        .map((e) => e.toString())
        .toSet();
    checkpointBest = {
      for (final e in ((j["checkpointBest"] as Map?) ?? const {}).entries)
        e.key.toString(): (e.value as num?)?.toDouble() ?? 0,
    };
    activityDays = ((j["activityDays"] as List?) ?? const [])
        .map((e) => e.toString())
        .toSet();
    answerLog = ((j["answerLog"] as List?) ?? const [])
        .map((e) => List<dynamic>.from(e as List))
        .toList();
  }

  Future<void> save() async {
    if (_testMode) return;
    try {
      final file = await _stateFile();
      await file.writeAsString(jsonEncode(toJson()));
    } catch (_) {
      // Persistence failure must not crash study flow.
    }
  }

  /// Export backup JSON text and also write the backup file. Returns path.
  Future<String> exportBackup() async {
    final text = const JsonEncoder.withIndent(
      "  ",
    ).convert(toJson(forBackup: true));
    if (_testMode) return text;
    final file = await backupFile();
    await file.writeAsString(text);
    return file.path;
  }

  String exportBackupText() =>
      const JsonEncoder.withIndent("  ").convert(toJson(forBackup: true));

  bool importBackupText(String text) {
    try {
      final j = Map<String, dynamic>.from(jsonDecode(text) as Map);
      if (j["app"] != "mm-lang-exam") return false;
      _applyJson(j, fromBackup: true);
      save();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }
}

// --- startup guards --------------------------------------------------------
// Plugin service construction must never crash startup (see AppState).

TtsService _safeTts() {
  try {
    return FlutterTtsService();
  } catch (_) {
    return _UnavailableTts();
  }
}

VoiceRecorder _safeRecorder() {
  try {
    return RecordVoiceRecorder();
  } catch (_) {
    return _UnavailableRecorder();
  }
}

AudioFilePlayer _safePlayer() {
  try {
    return AudioplayersFilePlayer();
  } catch (_) {
    return _UnavailablePlayer();
  }
}

/// Honest fallback: speech reports an engine error instead of pretending.
class _UnavailableTts implements TtsService {
  @override
  ValueListenable<bool> get speaking => const _FalseListenable();
  @override
  Future<TtsResult> speak({
    required String text,
    required String languageCode,
    double rate = 1.0,
    bool dialogue = false,
  }) async => const TtsResult.fail(TtsError.engineError, "tts unavailable");
  @override
  Future<void> stop() async {}
  @override
  Future<VoiceStatus> voiceStatus(
    String languageCode, {
    bool refresh = false,
  }) async => VoiceStatus.unknown;
}

class _UnavailableRecorder implements VoiceRecorder {
  @override
  Future<bool> hasPermission({bool request = true}) async => false;
  @override
  Future<void> start(String path) async =>
      throw StateError("recorder unavailable");
  @override
  Future<String?> stop() async => null;
  @override
  Future<void> cancel() async {}
  @override
  bool get isRecording => false;
}

class _UnavailablePlayer implements AudioFilePlayer {
  @override
  ValueListenable<bool> get playing => const _FalseListenable();
  @override
  Future<bool> play(String path) async => false;
  @override
  Future<void> stop() async {}
}

class _FalseListenable implements ValueListenable<bool> {
  const _FalseListenable();
  @override
  bool get value => false;
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
}

// --- content parsing (background isolate) ----------------------------------

ContentPack _decodePack(String raw) =>
    ContentPack.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));

LessonPack _decodeLessonPack(String raw) =>
    LessonPack.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));

Future<ContentPack> _parsePack(String raw) async {
  try {
    return await compute(_decodePack, raw);
  } catch (_) {
    return _decodePack(raw); // isolate unavailable: parse inline
  }
}

Future<LessonPack> _parseLessonPack(String raw) async {
  try {
    return await compute(_decodeLessonPack, raw);
  } catch (_) {
    return _decodeLessonPack(raw);
  }
}
