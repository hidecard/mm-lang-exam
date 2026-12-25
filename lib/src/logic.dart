/// Pure logic: tracks/formats, mock scoring, SRS, weak topics, gating,
/// Ed25519 licence (licence.dart), study plan. No Flutter imports — unit-testable.
library;

import "licence.dart";
import "models.dart";

export "licence.dart";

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
    "EPS Basic + TOPIK 1-6 style",
    "EPS Basic + TOPIK 1-6 ပုံစံ",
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
    "JLPT N5-N1 + JFT-Basic style",
    "JLPT N5-N1 + JFT-Basic ပုံစံ",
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
    "A1-C2 + IELTS / TOEIC / DET style",
    "A1-C2 + IELTS / TOEIC / DET ပုံစံ",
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
    "HSK 3.0 levels 1-6, 7-9 style",
    "HSK 3.0 အဆင့် 1-6, 7-9 ပုံစံ",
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

// --- Canonical level ladders (Basic -> Advanced) ---------------------------
// Lesson `unit` (and usually `level`) carries exactly these labels.
// `module` is invisible metadata and is never a UI grouping.

const Map<String, List<String>> kTrackLevels = {
  "korea": [
    "EPS Basic",
    "TOPIK 1",
    "TOPIK 2",
    "TOPIK 3",
    "TOPIK 4",
    "TOPIK 5",
    "TOPIK 6",
  ],
  "japan": ["N5", "N4", "N3", "N2", "N1"],
  "english": ["A1", "A2", "B1", "B2", "C1", "C2", "IELTS/TOEIC"],
  "china": ["HSK 1", "HSK 2", "HSK 3", "HSK 4", "HSK 5", "HSK 6", "HSK 7-9"],
};

List<String> levelsForTrack(String track) => kTrackLevels[track] ?? const [];

/// First (basic) level label for a track, or "" for an unknown track.
String basicLevelForTrack(String track) {
  final levels = levelsForTrack(track);
  return levels.isEmpty ? "" : levels.first;
}

/// Position in the canonical ladder; unknown labels sort after known ones.
int levelRank(String track, String level) {
  final i = levelsForTrack(track).indexOf(level.trim());
  return i >= 0 ? i : 1000;
}

// --- Four skills -----------------------------------------------------------

/// The four language skills shown in the per-track skill hub.
enum Skill { listening, speaking, reading, writing }

String skillKey(Skill skill) => switch (skill) {
  Skill.listening => "Listening",
  Skill.speaking => "Speaking",
  Skill.reading => "Reading",
  Skill.writing => "Writing",
};

Skill? skillFromName(String name) => switch (name.trim().toLowerCase()) {
  "listening" => Skill.listening,
  "speaking" => Skill.speaking,
  "reading" => Skill.reading,
  "writing" => Skill.writing,
  _ => null,
};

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
// v0.4.0 free core, per track:
//  * main lessons: first 30 of the basic level
//    (EPS Basic 1-30, N5 1-30, A1 1-30, HSK 1 all 30);
//  * skill lessons: first 20 per skill (skillOrder <= 20), 80 per track;
//  * 1 free mock (the track's first mock);
//  * practice questions: first 10 per skill-section per level;
//  * vocab: first 30 (unchanged).
// Licence unlock (track / bundle) is unchanged.

const int kFreeMainLessonsPerTrack = 30;
const int kFreeSkillLessonsPerSkill = 20;
const int kFreePracticePerSkillLevel = 10;
const int kFreeVocabPerTrack = 30;

/// Legacy name kept for callers/tests; the practice rule is now
/// [kFreePracticePerSkillLevel] per skill-section per level.
const int kFreePracticePerTrack = kFreePracticePerSkillLevel;

/// Free = first mock of the track; Pro unlocks the rest.
bool mockIsFree(int indexInTrack) => indexInTrack == 0;
bool canOpenMock(int indexInTrack, LicenceScope s, String track) =>
    mockIsFree(indexInTrack) || scopeUnlocks(s, track);
bool canUseVocabItem(int indexInTrack, LicenceScope s, String track) =>
    indexInTrack < kFreeVocabPerTrack || scopeUnlocks(s, track);

/// Legacy index-based practice check (kept for compatibility). Prefer
/// [freePracticeQuestions], which implements the per-skill-per-level rule.
bool canUsePracticeItem(int indexInTrack, LicenceScope s, String track) =>
    indexInTrack < kFreePracticePerSkillLevel || scopeUnlocks(s, track);

/// Questions usable in practice: everything when unlocked, otherwise the
/// first [kFreePracticePerSkillLevel] questions of each (skill, level)
/// group, preserving content order. Applies to MCQ practice and to
/// writing/speaking self-check prompts alike.
List<Question> freePracticeQuestions(
  List<Question> questions,
  LicenceScope s,
  String track,
) {
  if (scopeUnlocks(s, track)) return List.of(questions);
  final counts = <String, int>{};
  final out = <Question>[];
  for (final q in questions) {
    final key = "${skillOf(q).name}|${q.level.trim()}";
    final n = counts[key] ?? 0;
    if (n < kFreePracticePerSkillLevel) {
      out.add(q);
      counts[key] = n + 1;
    }
  }
  return out;
}

/// Whether [q] is inside the free practice sample of [trackQuestions].
bool questionIsFreeSample(Question q, List<Question> trackQuestions) =>
    freePracticeQuestions(
      trackQuestions,
      LicenceScope.none,
      q.track,
    ).any((e) => e.id == q.id);

// --- Lessons ---------------------------------------------------------------
// Main lessons: unit = canonical level label, numbered sequence by order.
// Skill lessons: skill + skillOrder (1..150 per skill), grouped by level
// (unit) inside the skill. Module is never shown.

bool _lessonBefore(Lesson a, Lesson b) =>
    a.order != b.order ? a.order < b.order : a.id.compareTo(b.id) < 0;

int _compareMainLessons(Lesson a, Lesson b) {
  final r = levelRank(a.track, a.unit).compareTo(levelRank(b.track, b.unit));
  if (r != 0) return r;
  // Unknown units keep a stable name order before falling back to order.
  if (levelRank(a.track, a.unit) >= 1000) {
    final u = a.unit.compareTo(b.unit);
    if (u != 0) return u;
  }
  final c = a.order.compareTo(b.order);
  return c != 0 ? c : a.id.compareTo(b.id);
}

int _compareSkillLessons(Lesson a, Lesson b) {
  final sa = skillFromName(a.skill)?.index ?? 99;
  final sb = skillFromName(b.skill)?.index ?? 99;
  if (sa != sb) return sa.compareTo(sb);
  final ao = a.skillOrder > 0 ? a.skillOrder : a.order;
  final bo = b.skillOrder > 0 ? b.skillOrder : b.order;
  final c = ao.compareTo(bo);
  return c != 0 ? c : a.id.compareTo(b.id);
}

/// Main (non-skill) lessons in level-ladder order.
List<Lesson> sortedMainLessons(Iterable<Lesson> lessons) =>
    lessons.where((l) => !l.isSkillLesson).toList()..sort(_compareMainLessons);

/// Skill lessons, optionally for one [skill], in skillOrder sequence.
List<Lesson> sortedSkillLessons(Iterable<Lesson> lessons, [Skill? skill]) =>
    lessons
        .where(
          (l) =>
              l.isSkillLesson &&
              (skill == null || skillFromName(l.skill) == skill),
        )
        .toList()
      ..sort(_compareSkillLessons);

/// All lessons for display: main ladder first, then the four skills.
List<Lesson> sortedLessons(Iterable<Lesson> lessons) => [
  ...sortedMainLessons(lessons),
  ...sortedSkillLessons(lessons),
];

/// The numbered sequence [lesson] belongs to (its level ladder for main
/// lessons, its own skill for skill lessons) — reader "next" follows this.
List<Lesson> lessonSequence(Lesson lesson, Iterable<Lesson> trackLessons) {
  if (lesson.isSkillLesson) {
    return sortedSkillLessons(trackLessons, skillFromName(lesson.skill));
  }
  return sortedMainLessons(trackLessons);
}

class LessonUnitGroup {
  final String unit;
  final List<Lesson> lessons;
  const LessonUnitGroup(this.unit, this.lessons);
}

/// Group lessons by level (unit) in canonical ladder order. Lessons inside
/// a level are a plain numbered sequence — no module headers, ever.
List<LessonUnitGroup> groupLessonsByUnit(Iterable<Lesson> lessons) {
  final byUnit = <String, List<Lesson>>{};
  for (final lesson in lessons) {
    byUnit.putIfAbsent(lesson.unit, () => []).add(lesson);
  }
  final units = byUnit.keys.toList()
    ..sort((a, b) {
      final track = byUnit[a]!.first.track;
      final r = levelRank(track, a).compareTo(levelRank(track, b));
      if (r != 0) return r;
      // Unknown labels: earliest lesson order first, then name.
      final ao = byUnit[a]!.map((l) => l.order).reduce((x, y) => x < y ? x : y);
      final bo = byUnit[b]!.map((l) => l.order).reduce((x, y) => x < y ? x : y);
      final c = ao.compareTo(bo);
      return c != 0 ? c : a.compareTo(b);
    });
  return [
    for (final u in units)
      LessonUnitGroup(
        u,
        byUnit[u]!..sort(
          (a, b) => a.isSkillLesson && b.isSkillLesson
              ? _compareSkillLessons(a, b)
              : _compareMainLessons(a, b),
        ),
      ),
  ];
}

/// Alias with level wording (unit == level label in v0.4.0 content).
List<LessonUnitGroup> groupLessonsByLevel(Iterable<Lesson> lessons) =>
    groupLessonsByUnit(lessons);

/// Basic level actually present in [trackLessons]: the canonical first
/// level when present, else the earliest main unit (old/demo data).
String? firstLessonUnit(Iterable<Lesson> trackLessons) {
  final main = sortedMainLessons(trackLessons);
  if (main.isEmpty) return null;
  final basic = basicLevelForTrack(main.first.track);
  if (basic.isNotEmpty && main.any((l) => l.unit == basic)) return basic;
  return main.first.unit;
}

/// v0.4.0 free rule (see gating constants above).
bool lessonIsFree(Lesson lesson, Iterable<Lesson> trackLessons) {
  if (lesson.isSkillLesson) {
    if (lesson.skillOrder > 0) {
      return lesson.skillOrder <= kFreeSkillLessonsPerSkill;
    }
    // No skillOrder: fall back to the pack free flag, then to rank.
    if (lesson.free != null) return lesson.free!;
    final peers = sortedSkillLessons(trackLessons, skillFromName(lesson.skill));
    final i = peers.indexWhere((l) => l.id == lesson.id);
    return i >= 0 && i < kFreeSkillLessonsPerSkill;
  }
  final basic = firstLessonUnit(trackLessons);
  if (basic == null || lesson.unit != basic) return false;
  // Rank within the basic level's numbered sequence (first 30 free).
  var rank = 0;
  for (final l in trackLessons) {
    if (l.isSkillLesson || l.unit != basic || l.id == lesson.id) continue;
    if (_lessonBefore(l, lesson)) rank++;
  }
  return rank < kFreeMainLessonsPerTrack;
}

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

/// First not-yet-completed MAIN lesson in ladder order, or null when done.
/// (Skill lessons have their own per-skill progress in the skill hub.)
Lesson? nextLesson(Iterable<Lesson> trackLessons, Set<String> completedIds) {
  for (final lesson in sortedMainLessons(trackLessons)) {
    if (!completedIds.contains(lesson.id)) return lesson;
  }
  return null;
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
