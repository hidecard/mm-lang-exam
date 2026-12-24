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
  Map<String, dynamic> toJson() => {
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
  Map<String, dynamic> toJson() => {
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
  AppState({
    TtsService? tts,
    VoiceRecorder? recorder,
    AudioFilePlayer? audioPlayer,
  }) : _testMode = false,
       tts = tts ?? FlutterTtsService(),
       recorder = recorder ?? RecordVoiceRecorder(),
       audioPlayer = audioPlayer ?? AudioplayersFilePlayer();
  AppState.test({
    List<ContentPack> testPacks = const [],
    List<LessonPack> testLessonPacks = const [],
    TtsService? tts,
    VoiceRecorder? recorder,
    AudioFilePlayer? audioPlayer,
  }) : _testMode = true,
       tts = tts ?? FlutterTtsService(),
       recorder = recorder ?? RecordVoiceRecorder(),
       audioPlayer = audioPlayer ?? AudioplayersFilePlayer() {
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
  List<Question> questionsFor(String track) => [
    for (final p in packs.where((p) => p.track == track)) ...p.questions,
  ];
  List<Vocab> vocabFor(String track) => [
    for (final p in packs.where((p) => p.track == track)) ...p.vocab,
  ];
  List<MockExam> mocksFor(String track) => [
    for (final p in packs.where((p) => p.track == track)) ...p.mocks,
  ];

  /// All lessons for a track across lesson packs, in display order.
  /// Empty when no lesson packs are listed/loaded (graceful empty state).
  List<Lesson> lessonsFor(String track) => sortedLessons([
    for (final p in lessonPacks)
      for (final l in p.lessons)
        if (l.track == track) l,
  ]);

  bool isLessonComplete(String lessonId) => completedLessons.contains(lessonId);

  LessonProgress lessonProgressFor(String track) =>
      lessonProgress(lessonsFor(track), completedLessons);

  Lesson? nextLessonFor(String track) =>
      nextLesson(lessonsFor(track), completedLessons);

  bool canOpenLessonInTrack(Lesson lesson) =>
      canOpenLesson(lesson, lessonsFor(lesson.track), licence);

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

  bool applyLicenceKey(String key) {
    final scope = verifyLicenceKey(key);
    if (scope == null) return false;
    licence = scope;
    licenceKey = key.trim().toUpperCase();
    save();
    notifyListeners();
    return true;
  }

  // --- loading / persistence ----------------------------------------------
  Future<void> load() async {
    try {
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
          final raw = await rootBundle.loadString("assets/content/$f");
          loadedPacks.add(
            ContentPack.fromJson(
              Map<String, dynamic>.from(jsonDecode(raw) as Map),
            ),
          );
        } catch (e) {
          errors.add("$f: $e");
        }
      }
      packs = loadedPacks;
      final loadedLessonPacks = <LessonPack>[];
      for (final f in lessonFiles) {
        try {
          final raw = await rootBundle.loadString("assets/content/$f");
          loadedLessonPacks.add(
            LessonPack.fromJson(
              Map<String, dynamic>.from(jsonDecode(raw) as Map),
            ),
          );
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

  Map<String, dynamic> toJson() => {
    "app": "mm-lang-exam",
    "version": 1,
    "langMm": langMm,
    "englishAccent": englishAccent,
    "selectedTrack": selectedTrack,
    "dailyGoal": dailyGoal,
    "activityCountByDay": activityCountByDay,
    "licence": licence.name,
    "licenceKey": licenceKey,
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

  void _applyJson(Map<String, dynamic> j) {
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
    licence = LicenceScope.values.firstWhere(
      (s) => s.name == j["licence"],
      orElse: () => LicenceScope.none,
    );
    licenceKey = j["licenceKey"] as String?;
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
    final text = const JsonEncoder.withIndent("  ").convert(toJson());
    if (_testMode) return text;
    final file = await backupFile();
    await file.writeAsString(text);
    return file.path;
  }

  String exportBackupText() =>
      const JsonEncoder.withIndent("  ").convert(toJson());

  bool importBackupText(String text) {
    try {
      final j = Map<String, dynamic>.from(jsonDecode(text) as Map);
      if (j["app"] != "mm-lang-exam") return false;
      _applyJson(j);
      save();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }
}
