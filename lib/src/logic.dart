/// Pure logic: tracks/formats, mock scoring, SRS, weak topics, gating,
/// licence placeholder, study plan. No Flutter imports — unit-testable.
library;

import "models.dart";

class ExamFormat {
  final String name;
  final int questions, minutes;
  final String noteMm, noteEn;
  const ExamFormat(
    this.name,
    this.questions,
    this.minutes,
    this.noteMm,
    this.noteEn,
  );
}

class TrackInfo {
  final String id, nameEn, nameMm, examEn, examMm, lessonUrl;
  final List<ExamFormat> formats;
  const TrackInfo(
    this.id,
    this.nameEn,
    this.nameMm,
    this.examEn,
    this.examMm,
    this.lessonUrl,
    this.formats,
  );
}

/// Real formats (checked 2026-12-23, see plan). Mock packs should mirror
/// these counts/durations; demo packs are shorter and say so in their title.
const List<TrackInfo> kTracks = [
  TrackInfo(
    "korea",
    "Korea",
    "ကိုရီးယား",
    "EPS-TOPIK style",
    "EPS-TOPIK ပုံစံ",
    "https://www.atuthin.com/",
    [
      ExamFormat(
        "EPS-TOPIK",
        40,
        50,
        "Reading 20 + Listening 20",
        "Reading 20 + Listening 20",
      ),
    ],
  ),
  TrackInfo(
    "japan",
    "Japan",
    "ဂျပန်",
    "JLPT N5/N4 + JFT-Basic style",
    "JLPT N5/N4 + JFT-Basic ပုံစံ",
    "https://www.atuthin.com/",
    [
      ExamFormat("JLPT N5", 62, 90, "ခန့်မှန်း 62 မေး", "about 62 questions"),
      ExamFormat("JLPT N4", 80, 115, "ခန့်မှန်း 80 မေး", "about 80 questions"),
      ExamFormat("JFT-Basic", 50, 60, "ခန့်မှန်း 50 မေး", "about 50 questions"),
    ],
  ),
  TrackInfo(
    "english",
    "English",
    "အင်္ဂလိပ်",
    "IELTS / TOEIC / DET style",
    "IELTS / TOEIC / DET ပုံစံ",
    "https://www.atuthin.com/",
    [
      ExamFormat(
        "IELTS style",
        40,
        60,
        "Listening/Reading auto-mark, Writing/Speaking self-check",
        "Listening/Reading auto-marked; Writing/Speaking self-check",
      ),
      ExamFormat(
        "TOEIC style",
        100,
        75,
        "Listening + Reading",
        "Listening + Reading",
      ),
      ExamFormat("DET style", 40, 60, "ခန့်မှန်း 1 နာရီ", "about 1 hour"),
    ],
  ),
  TrackInfo(
    "china",
    "China",
    "တရုတ်",
    "HSK 3.0 levels 1-3 style",
    "HSK 3.0 အဆင့် 1-3 ပုံစံ",
    "https://www.atuthin.com/",
    [
      ExamFormat(
        "HSK 1",
        40,
        40,
        "Listening 20 + Reading 20",
        "Listening 20 + Reading 20",
      ),
      ExamFormat(
        "HSK 2",
        60,
        60,
        "Listening 25 + Reading 25 + Writing 10",
        "Listening 25 + Reading 25 + Writing 10",
      ),
      ExamFormat(
        "HSK 3",
        70,
        83,
        "Listening 30 + Reading 30 + Writing 10",
        "Listening 30 + Reading 30 + Writing 10",
      ),
    ],
  ),
];

TrackInfo trackInfo(String id) =>
    kTracks.firstWhere((t) => t.id == id, orElse: () => kTracks.first);

// --- Four skills -----------------------------------------------------------

/// The four language skills shown in the per-track skill hub.
enum Skill { listening, speaking, reading, writing }

/// Classify a question into a skill from its section (content streams use
/// "Listening"/"Reading"/"Writing"/"speaking"/"writing", plus JLPT-style
/// language-knowledge sections). Grammar/vocabulary/kanji sections count
/// as Reading, matching how EPS-TOPIK/JLPT fold language knowledge into
/// the reading paper. A question with an audio script is Listening even
/// if its section label differs.
Skill skillOf(Question q) {
  final section = q.section.toLowerCase();
  if (section.contains("listen") ||
      (q.audioScript != null && q.audioScript!.isNotEmpty) ||
      (q.audioFile != null && q.audioFile!.isNotEmpty)) {
    return Skill.listening;
  }
  if (section.contains("speak")) return Skill.speaking;
  if (section.contains("writ")) return Skill.writing;
  return Skill.reading;
}

class SkillStat {
  final Skill skill;
  final int total;

  /// Questions the learner has already answered/seen (progress).
  final int seen;

  /// Auto-marked MCQ items vs self-check prompts (writing/speaking).
  final int mcq;
  final int prompts;
  const SkillStat(this.skill, this.total, this.seen, this.mcq, this.prompts);
  double get fraction => total == 0 ? 0 : seen / total;
  int get percent => (fraction * 100).round();
}

/// Per-skill counts + seen progress for one track's questions, always in
/// Listening / Speaking / Reading / Writing order (zero counts included so
/// the hub can show an honest empty state per skill).
List<SkillStat> skillStats(List<Question> questions, Set<String> seenIds) {
  return [
    for (final skill in Skill.values)
      () {
        final items = questions.where((q) => skillOf(q) == skill).toList();
        return SkillStat(
          skill,
          items.length,
          items.where((q) => seenIds.contains(q.id)).length,
          items.where((q) => q.isMcq).length,
          items.where((q) => !q.isMcq).length,
        );
      }(),
  ];
}

// --- Mock scoring ----------------------------------------------------------

class MockResult {
  final int correct, total, answered;
  final Map<String, List<int>> bySection; // name -> [correct, total]
  final Map<String, List<int>> byTopic;
  const MockResult(
    this.correct,
    this.total,
    this.answered,
    this.bySection,
    this.byTopic,
  );
  double get fraction => total == 0 ? 0 : correct / total;
  int get percent => (fraction * 100).round();
}

/// answers: questionId -> chosen option index (missing = unanswered).
MockResult scoreMock(List<Question> questions, Map<String, int> answers) {
  var correct = 0, answered = 0;
  final bySection = <String, List<int>>{};
  final byTopic = <String, List<int>>{};
  for (final q in questions) {
    final a = answers[q.id];
    if (a != null) answered++;
    final ok = q.isMcq && a == q.answerIndex;
    if (ok) correct++;
    for (final map in [bySection, byTopic]) {
      final key = identical(map, bySection)
          ? (q.section.isEmpty ? "-" : q.section)
          : (q.topic.isEmpty ? "-" : q.topic);
      final e = map.putIfAbsent(key, () => [0, 0]);
      e[1]++;
      if (ok) e[0]++;
    }
  }
  return MockResult(correct, questions.length, answered, bySection, byTopic);
}

/// Honest estimate label helper. Never a real band/pass claim.
String estimateLabel(double fraction, bool mm) {
  final pct = (fraction * 100).round();
  return mm
      ? "ခန့်မှန်းရလဒ် $pct% (အမှန်စာမေးပွဲ အမှတ်မဟုတ်ပါ၊ အောင်ရန် အာမခံချက်မရှိပါ)"
      : "Estimated result $pct% (not an official score; no pass guarantee)";
}

// --- SRS (SM-2 lite) -------------------------------------------------------

enum Grade { again, good, easy }

class SrsState {
  int intervalDays;
  double ease;
  int reps;
  DateTime due;
  SrsState({
    this.intervalDays = 0,
    this.ease = 2.5,
    this.reps = 0,
    DateTime? due,
  }) : due = due ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    "intervalDays": intervalDays,
    "ease": ease,
    "reps": reps,
    "due": due.toIso8601String(),
  };
  factory SrsState.fromJson(Map<String, dynamic> j) => SrsState(
    intervalDays: (j["intervalDays"] as num?)?.toInt() ?? 0,
    ease: (j["ease"] as num?)?.toDouble() ?? 2.5,
    reps: (j["reps"] as num?)?.toInt() ?? 0,
    due: DateTime.tryParse((j["due"] ?? "").toString()) ?? DateTime.now(),
  );
  bool dueOn(DateTime day) => !DateTime(
    due.year,
    due.month,
    due.day,
  ).isAfter(DateTime(day.year, day.month, day.day));
}

/// Returns a new state; [now] injectable for tests.
SrsState srsReview(SrsState s, Grade g, {DateTime? now}) {
  final t = now ?? DateTime.now();
  final today = DateTime(t.year, t.month, t.day);
  var ease = s.ease;
  int interval;
  var reps = s.reps;
  switch (g) {
    case Grade.again:
      ease = (ease - 0.2).clamp(1.3, 2.8).toDouble();
      interval = 1;
      reps = 0;
      break;
    case Grade.good:
      reps += 1;
      interval = reps == 1
          ? 1
          : reps == 2
          ? 3
          : (s.intervalDays * ease).round();
      if (interval < 1) interval = 1;
      break;
    case Grade.easy:
      ease = (ease + 0.15).clamp(1.3, 2.8).toDouble();
      reps += 1;
      interval = reps == 1 ? 3 : (s.intervalDays * ease * 1.3).round();
      if (interval < 3) interval = 3;
      break;
  }
  return SrsState(
    intervalDays: interval,
    ease: ease,
    reps: reps,
    due: today.add(Duration(days: interval)),
  );
}

// --- Weak topics -----------------------------------------------------------

class TopicStat {
  final String topic;
  int correct = 0, total = 0;
  TopicStat(this.topic);
  double get accuracy => total == 0 ? 0 : correct / total;
}

/// Weakest first; topics with <2 attempts sink to the end (not enough data).
List<TopicStat> weakTopics(Iterable<List<dynamic>> log) {
  // log entries: [topic, wasCorrect(bool)]
  final map = <String, TopicStat>{};
  for (final e in log) {
    final t = (e[0] ?? "-").toString();
    final s = map.putIfAbsent(t, () => TopicStat(t));
    s.total++;
    if (e[1] == true) s.correct++;
  }
  final list = map.values.toList();
  list.sort((a, b) {
    final aEnough = a.total >= 2, bEnough = b.total >= 2;
    if (aEnough != bEnough) return aEnough ? -1 : 1;
    final c = a.accuracy.compareTo(b.accuracy);
    return c != 0 ? c : b.total.compareTo(a.total);
  });
  return list;
}

// --- Free / Pro gating -----------------------------------------------------

const int kFreePracticePerTrack = 20;
const int kFreeVocabPerTrack = 30;
const int kPricePerTrackMmk = 19000;
const int kPriceBundleMmk = 49000;

enum LicenceScope { none, korea, japan, english, china, bundle }

bool scopeUnlocks(LicenceScope s, String track) =>
    s == LicenceScope.bundle || s.name == track;

/// Free = first mock of the track; Pro unlocks the rest.
bool mockIsFree(int indexInTrack) => indexInTrack == 0;
bool canOpenMock(int indexInTrack, LicenceScope s, String track) =>
    mockIsFree(indexInTrack) || scopeUnlocks(s, track);
bool canUsePracticeItem(int indexInTrack, LicenceScope s, String track) =>
    indexInTrack < kFreePracticePerTrack || scopeUnlocks(s, track);
bool canUseVocabItem(int indexInTrack, LicenceScope s, String track) =>
    indexInTrack < kFreeVocabPerTrack || scopeUnlocks(s, track);

// --- Lessons ---------------------------------------------------------------

/// Lessons sorted for display: by [Lesson.order], then id (stable).
List<Lesson> sortedLessons(Iterable<Lesson> lessons) {
  final list = lessons.toList();
  list.sort((a, b) {
    final c = a.order.compareTo(b.order);
    return c != 0 ? c : a.id.compareTo(b.id);
  });
  return list;
}

class LessonUnitGroup {
  final String unit;
  final List<Lesson> lessons;
  const LessonUnitGroup(this.unit, this.lessons);
}

/// Group sorted lessons by unit, keeping first-seen unit order.
List<LessonUnitGroup> groupLessonsByUnit(Iterable<Lesson> lessons) {
  final order = <String>[];
  final byUnit = <String, List<Lesson>>{};
  for (final lesson in sortedLessons(lessons)) {
    final bucket = byUnit.putIfAbsent(lesson.unit, () {
      order.add(lesson.unit);
      return <Lesson>[];
    });
    bucket.add(lesson);
  }
  return [for (final u in order) LessonUnitGroup(u, byUnit[u]!)];
}

/// Free = lessons in the track's first unit; Pro unlocks the rest.
String? firstLessonUnit(Iterable<Lesson> trackLessons) {
  final sorted = sortedLessons(trackLessons);
  return sorted.isEmpty ? null : sorted.first.unit;
}

bool lessonIsFree(Lesson lesson, Iterable<Lesson> trackLessons) =>
    lesson.unit == firstLessonUnit(trackLessons);

bool canOpenLesson(
  Lesson lesson,
  Iterable<Lesson> trackLessons,
  LicenceScope s,
) => lessonIsFree(lesson, trackLessons) || scopeUnlocks(s, lesson.track);

/// Checkpoint pass mark: at least 70% correct, every question answered.
const double kCheckpointPassFraction = 0.7;

class CheckpointResult {
  final int correct, total, answered;
  const CheckpointResult(this.correct, this.total, this.answered);
  double get fraction => total == 0 ? 0 : correct / total;
  bool get allAnswered => total > 0 && answered >= total;
  bool get passed => allAnswered && fraction >= kCheckpointPassFraction;
}

/// answers: checkpoint question index -> chosen option index.
CheckpointResult scoreCheckpoint(
  List<CheckpointQuestion> checkpoint,
  Map<int, int> answers,
) {
  var correct = 0, answered = 0;
  for (var i = 0; i < checkpoint.length; i++) {
    final a = answers[i];
    if (a == null) continue;
    answered++;
    if (checkpoint[i].isValid && a == checkpoint[i].answerIndex) correct++;
  }
  return CheckpointResult(correct, checkpoint.length, answered);
}

class LessonProgress {
  final int done, total;
  const LessonProgress(this.done, this.total);
  int get remaining => total - done;
  double get fraction => total == 0 ? 0 : done / total;
  int get percent => (fraction * 100).round();
}

LessonProgress lessonProgress(
  Iterable<Lesson> trackLessons,
  Set<String> completedIds,
) {
  final list = trackLessons.toList();
  final done = list.where((l) => completedIds.contains(l.id)).length;
  return LessonProgress(done, list.length);
}

/// First not-yet-completed lesson in display order, or null when all done.
Lesson? nextLesson(Iterable<Lesson> trackLessons, Set<String> completedIds) {
  for (final lesson in sortedLessons(trackLessons)) {
    if (!completedIds.contains(lesson.id)) return lesson;
  }
  return null;
}

// --- Licence key (PLACEHOLDER) ---------------------------------------------
// TODO(owner): replace with real offline Ed25519 verification (public key
// embedded, keys signed by seller tooling) before selling Pro. The checksum
// below only checks key *format* — it is NOT secure and must not be relied
// on to protect paid content. Format: MLE1-<SCOPE>-XXXX-XXXX where SCOPE is
// KOREA|JAPAN|ENGLISH|CHINA|BUNDLE and the last group is a checksum.

int _checksum(String body) {
  var h = 0;
  for (final c in body.codeUnits) {
    h = (h * 31 + c) & 0xFFFF;
  }
  return h;
}

String _hex4(int v) => v.toRadixString(16).toUpperCase().padLeft(4, "0");

/// Builds a placeholder key (for seller/testing until Ed25519 lands).
String makePlaceholderKey(LicenceScope scope) {
  final name = scope.name.toUpperCase();
  final body = "MLE1-$name-TEST";
  return "$body-${_hex4(_checksum(body))}";
}

LicenceScope? verifyLicenceKey(String raw) {
  final key = raw.trim().toUpperCase();
  final parts = key.split("-");
  if (parts.length != 4 || parts[0] != "MLE1") return null;
  final scope = LicenceScope.values.where(
    (s) => s.name.toUpperCase() == parts[1],
  );
  if (scope.isEmpty || scope.first == LicenceScope.none) return null;
  final body = parts.sublist(0, 3).join("-");
  if (parts[3] != _hex4(_checksum(body))) return null;
  return scope.first;
}

// --- Study plan ------------------------------------------------------------

int daysUntil(DateTime exam, DateTime now) {
  final a = DateTime(now.year, now.month, now.day);
  final b = DateTime(exam.year, exam.month, exam.day);
  return b.difference(a).inDays;
}

/// Suggested questions per day to cover [remaining] before the exam.
int dailyTarget(int remaining, int days) {
  if (remaining <= 0) return 0;
  if (days <= 0) return remaining;
  return (remaining / days).ceil();
}

String dayKey(DateTime d) =>
    "${d.year}-${d.month.toString().padLeft(2, "0")}-${d.day.toString().padLeft(2, "0")}";

int currentStreak(Set<String> activityDays, DateTime now) {
  var streak = 0;
  var day = DateTime(now.year, now.month, now.day);
  if (!activityDays.contains(dayKey(day))) {
    day = day.subtract(const Duration(days: 1));
    if (!activityDays.contains(dayKey(day))) return 0;
  }
  while (activityDays.contains(dayKey(day))) {
    streak++;
    day = day.subtract(const Duration(days: 1));
  }
  return streak;
}

String fmtClock(int seconds) {
  if (seconds < 0) seconds = 0;
  final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60, s = seconds % 60;
  final mm = m.toString().padLeft(2, "0"), ss = s.toString().padLeft(2, "0");
  return h > 0 ? "$h:$mm:$ss" : "$mm:$ss";
}
