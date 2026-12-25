/// Content-pack models.
///
/// Schema (fixed — content streams produce exactly this):
/// Question: {id, track ("korea"|"japan"|"english"|"china"), section, topic,
///   chapter, level, prompt, passage?, audioScript?, audioFile?,
///   options[], answerIndex, explanationMm, lessonUrl}
/// Vocab: {id, track, word, reading, meaningMm, example, exampleMm, level, chapter}
/// Mock: {id, track, title, format, level, durationMin,
///   sections:[{name, questionIds[]}]}  (level = canonical level label)
/// Pack: {packId, track, title, questions:[], vocab:[], mocks:[]}
/// Manifest (assets/content/manifest.json): {packs: ["file.json", ...]}
///   (a bare JSON list of filenames is also accepted).
///
/// English writing/speaking prompts are Questions with section
/// "writing"/"speaking", options=[], answerIndex=-1 and explanationMm
/// holding the model answer + rubric (self-check only, never auto-marked).
///
/// Lesson packs (assets/content/lessons/*.json, listed in the manifest
/// under "lessonPacks"): {packId, track, title, lessons:[]}
/// Lesson: {id, track ("korea"|"japan"|"english"|"china"), unit, order,
///   title, titleMm, level, module?, skill?, skillOrder?, free?, material?,
///   objectivesMm:[],   (unit = level label; module is invisible metadata;
///   skill lessons carry skill + skillOrder 1..150)
///   sections:[{headingMm, bodyMm, examples:[{target, reading, meaningMm}]}],
///   vocab:[{word, reading, meaningMm}],
///   dialogue:[{speaker, target, reading, meaningMm}] (optional),
///   checkpoint:[{prompt, options:[4], answerIndex, explanationMm}],
///   lessonUrl, relatedTopics:[]}
/// Manifest: {packs: [...], lessonPacks: ["lessons/korea-lessons.json", ...]}
/// A missing "lessonPacks" key means no lessons (empty state, no crash).
library;

class Question {
  final String id, track, section, topic, chapter, level, prompt;
  final String? passage, audioScript, audioFile, lessonUrl;
  final List<String> options;
  final int answerIndex;
  final String explanationMm;

  const Question({
    required this.id,
    required this.track,
    this.section = "",
    this.topic = "",
    this.chapter = "",
    this.level = "",
    required this.prompt,
    this.passage,
    this.audioScript,
    this.audioFile,
    this.options = const [],
    this.answerIndex = -1,
    this.explanationMm = "",
    this.lessonUrl,
  });

  bool get isListening =>
      section.toLowerCase().contains("listen") ||
      audioScript != null ||
      audioFile != null;
  bool get isWriting => section.toLowerCase() == "writing";
  bool get isSpeaking => section.toLowerCase() == "speaking";
  bool get isMcq => options.isNotEmpty && answerIndex >= 0;

  factory Question.fromJson(Map<String, dynamic> j) => Question(
    id: j["id"].toString(),
    track: (j["track"] ?? "").toString(),
    section: (j["section"] ?? "").toString(),
    topic: (j["topic"] ?? "").toString(),
    chapter: (j["chapter"] ?? "").toString(),
    level: (j["level"] ?? "").toString(),
    prompt: (j["prompt"] ?? "").toString(),
    passage: j["passage"] as String?,
    audioScript: j["audioScript"] as String?,
    audioFile: j["audioFile"] as String?,
    options: ((j["options"] as List?) ?? const [])
        .map((e) => e.toString())
        .toList(),
    answerIndex: (j["answerIndex"] as num?)?.toInt() ?? -1,
    explanationMm: (j["explanationMm"] ?? "").toString(),
    lessonUrl: j["lessonUrl"] as String?,
  );

  Map<String, dynamic> toJson() => {
    "id": id,
    "track": track,
    "section": section,
    "topic": topic,
    "chapter": chapter,
    "level": level,
    "prompt": prompt,
    if (passage != null) "passage": passage,
    if (audioScript != null) "audioScript": audioScript,
    if (audioFile != null) "audioFile": audioFile,
    "options": options,
    "answerIndex": answerIndex,
    "explanationMm": explanationMm,
    if (lessonUrl != null) "lessonUrl": lessonUrl,
  };
}

class Vocab {
  final String id, track, word, reading, meaningMm, example, exampleMm;
  final String level, chapter;
  const Vocab({
    required this.id,
    required this.track,
    required this.word,
    this.reading = "",
    this.meaningMm = "",
    this.example = "",
    this.exampleMm = "",
    this.level = "",
    this.chapter = "",
  });

  factory Vocab.fromJson(Map<String, dynamic> j) => Vocab(
    id: j["id"].toString(),
    track: (j["track"] ?? "").toString(),
    word: (j["word"] ?? "").toString(),
    reading: (j["reading"] ?? "").toString(),
    meaningMm: (j["meaningMm"] ?? "").toString(),
    example: (j["example"] ?? "").toString(),
    exampleMm: (j["exampleMm"] ?? "").toString(),
    level: (j["level"] ?? "").toString(),
    chapter: (j["chapter"] ?? "").toString(),
  );
}

class MockSection {
  final String name;
  final List<String> questionIds;
  const MockSection(this.name, this.questionIds);
  factory MockSection.fromJson(Map<String, dynamic> j) => MockSection(
    (j["name"] ?? "").toString(),
    ((j["questionIds"] as List?) ?? const []).map((e) => e.toString()).toList(),
  );
}

class MockExam {
  final String id, track, title, format, level;
  final int durationMin;
  final List<MockSection> sections;
  const MockExam({
    required this.id,
    required this.track,
    required this.title,
    this.format = "",
    this.level = "",
    this.durationMin = 50,
    this.sections = const [],
  });

  List<String> get questionIds => [for (final s in sections) ...s.questionIds];
  int get questionCount => questionIds.length;

  factory MockExam.fromJson(Map<String, dynamic> j) => MockExam(
    id: j["id"].toString(),
    track: (j["track"] ?? "").toString(),
    title: (j["title"] ?? j["id"]).toString(),
    format: (j["format"] ?? "").toString(),
    level: (j["level"] ?? "").toString(),
    durationMin: (j["durationMin"] as num?)?.toInt() ?? 50,
    sections: ((j["sections"] as List?) ?? const [])
        .map((e) => MockSection.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
  );
}

class ContentPack {
  final String packId, track, title;
  final List<Question> questions;
  final List<Vocab> vocab;
  final List<MockExam> mocks;
  const ContentPack({
    required this.packId,
    required this.track,
    this.title = "",
    this.questions = const [],
    this.vocab = const [],
    this.mocks = const [],
  });

  factory ContentPack.fromJson(Map<String, dynamic> j) => ContentPack(
    packId: j["packId"].toString(),
    track: (j["track"] ?? "").toString(),
    title: (j["title"] ?? "").toString(),
    questions: ((j["questions"] as List?) ?? const [])
        .map((e) => Question.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    vocab: ((j["vocab"] as List?) ?? const [])
        .map((e) => Vocab.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    mocks: ((j["mocks"] as List?) ?? const [])
        .map((e) => MockExam.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
  );
}

// --- Lessons ---------------------------------------------------------------
// Parsing is tolerant: missing optional fields default to empty, a numeric
// "unit" is accepted, and a lesson with no track inherits its pack's track.

String _str(dynamic v) => v == null ? "" : v.toString();

List<String> _strList(dynamic v) =>
    v is List ? v.map((e) => e.toString()).toList() : <String>[];

List<Map<String, dynamic>> _mapList(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : <Map<String, dynamic>>[];

class LessonExample {
  final String target, reading, meaningMm;
  const LessonExample({
    this.target = "",
    this.reading = "",
    this.meaningMm = "",
  });
  factory LessonExample.fromJson(Map<String, dynamic> j) => LessonExample(
    target: _str(j["target"]),
    reading: _str(j["reading"]),
    meaningMm: _str(j["meaningMm"]),
  );
  Map<String, dynamic> toJson() => {
    "target": target,
    "reading": reading,
    "meaningMm": meaningMm,
  };
}

class LessonSection {
  final String headingMm, bodyMm;
  final List<LessonExample> examples;
  const LessonSection({
    this.headingMm = "",
    this.bodyMm = "",
    this.examples = const [],
  });
  factory LessonSection.fromJson(Map<String, dynamic> j) => LessonSection(
    headingMm: _str(j["headingMm"]),
    bodyMm: _str(j["bodyMm"]),
    examples: _mapList(j["examples"]).map(LessonExample.fromJson).toList(),
  );
  Map<String, dynamic> toJson() => {
    "headingMm": headingMm,
    "bodyMm": bodyMm,
    "examples": examples.map((e) => e.toJson()).toList(),
  };
}

class LessonVocab {
  final String word, reading, meaningMm;
  const LessonVocab({this.word = "", this.reading = "", this.meaningMm = ""});
  factory LessonVocab.fromJson(Map<String, dynamic> j) => LessonVocab(
    word: _str(j["word"]),
    reading: _str(j["reading"]),
    meaningMm: _str(j["meaningMm"]),
  );
  Map<String, dynamic> toJson() => {
    "word": word,
    "reading": reading,
    "meaningMm": meaningMm,
  };
}

class DialogueLine {
  final String speaker, target, reading, meaningMm;
  const DialogueLine({
    this.speaker = "",
    this.target = "",
    this.reading = "",
    this.meaningMm = "",
  });
  factory DialogueLine.fromJson(Map<String, dynamic> j) => DialogueLine(
    speaker: _str(j["speaker"]),
    target: _str(j["target"]),
    reading: _str(j["reading"]),
    meaningMm: _str(j["meaningMm"]),
  );
  Map<String, dynamic> toJson() => {
    "speaker": speaker,
    "target": target,
    "reading": reading,
    "meaningMm": meaningMm,
  };
}

class CheckpointQuestion {
  final String prompt;
  final List<String> options;
  final int answerIndex;
  final String explanationMm;
  const CheckpointQuestion({
    this.prompt = "",
    this.options = const [],
    this.answerIndex = -1,
    this.explanationMm = "",
  });
  bool get isValid =>
      options.isNotEmpty && answerIndex >= 0 && answerIndex < options.length;
  factory CheckpointQuestion.fromJson(Map<String, dynamic> j) =>
      CheckpointQuestion(
        prompt: _str(j["prompt"]),
        options: _strList(j["options"]),
        answerIndex: (j["answerIndex"] as num?)?.toInt() ?? -1,
        explanationMm: _str(j["explanationMm"]),
      );
  Map<String, dynamic> toJson() => {
    "prompt": prompt,
    "options": options,
    "answerIndex": answerIndex,
    "explanationMm": explanationMm,
  };
}

class Lesson {
  final String id, track, unit, title, titleMm, level, lessonUrl;

  /// Invisible grouping metadata from content packs. Never shown in UI.
  final String module;

  /// Skill-lesson fields: skill is "Listening"|"Speaking"|"Reading"|"Writing"
  /// (empty for main level lessons), skillOrder is 1..150 within the skill.
  final String skill;
  final int skillOrder;

  /// Explicit free flag when the pack carries one (china/english skills);
  /// null when absent. The gating rule in logic.dart is authoritative and
  /// agrees with this flag on shipped content.
  final bool? free;

  /// Optional source-material label (english skills pack); invisible.
  final String material;
  final int order;
  final List<String> objectivesMm;
  final List<LessonSection> sections;
  final List<LessonVocab> vocab;
  final List<DialogueLine> dialogue;
  final List<CheckpointQuestion> checkpoint;
  final List<String> relatedTopics;
  const Lesson({
    required this.id,
    this.track = "",
    this.unit = "",
    this.order = 0,
    this.title = "",
    this.titleMm = "",
    this.level = "",
    this.module = "",
    this.skill = "",
    this.skillOrder = 0,
    this.free,
    this.material = "",
    this.objectivesMm = const [],
    this.sections = const [],
    this.vocab = const [],
    this.dialogue = const [],
    this.checkpoint = const [],
    this.lessonUrl = "",
    this.relatedTopics = const [],
  });

  bool get isSkillLesson => skill.trim().isNotEmpty;

  /// Display title: Burmese first in Myanmar UI, with fallback either way.
  String displayTitle(bool mm) {
    if (mm) return titleMm.isNotEmpty ? titleMm : title;
    return title.isNotEmpty ? title : titleMm;
  }

  factory Lesson.fromJson(Map<String, dynamic> j, {String packTrack = ""}) {
    final track = _str(j["track"]);
    return Lesson(
      id: _str(j["id"]),
      track: track.isNotEmpty ? track : packTrack,
      unit: _str(j["unit"]),
      order: (j["order"] as num?)?.toInt() ?? 0,
      title: _str(j["title"]),
      titleMm: _str(j["titleMm"]),
      level: _str(j["level"]),
      module: _str(j["module"]),
      skill: _str(j["skill"]),
      skillOrder: (j["skillOrder"] as num?)?.toInt() ?? 0,
      free: j["free"] is bool ? j["free"] as bool : null,
      material: _str(j["material"]),
      objectivesMm: _strList(j["objectivesMm"]),
      sections: _mapList(j["sections"]).map(LessonSection.fromJson).toList(),
      vocab: _mapList(j["vocab"]).map(LessonVocab.fromJson).toList(),
      dialogue: _mapList(j["dialogue"]).map(DialogueLine.fromJson).toList(),
      checkpoint: _mapList(
        j["checkpoint"],
      ).map(CheckpointQuestion.fromJson).toList(),
      lessonUrl: _str(j["lessonUrl"]),
      relatedTopics: _strList(j["relatedTopics"]),
    );
  }

  Map<String, dynamic> toJson() => {
    "id": id,
    "track": track,
    "unit": unit,
    "order": order,
    "title": title,
    "titleMm": titleMm,
    "level": level,
    if (module.isNotEmpty) "module": module,
    if (skill.isNotEmpty) "skill": skill,
    if (skillOrder != 0) "skillOrder": skillOrder,
    if (free != null) "free": free,
    if (material.isNotEmpty) "material": material,
    "objectivesMm": objectivesMm,
    "sections": sections.map((e) => e.toJson()).toList(),
    "vocab": vocab.map((e) => e.toJson()).toList(),
    "dialogue": dialogue.map((e) => e.toJson()).toList(),
    "checkpoint": checkpoint.map((e) => e.toJson()).toList(),
    "lessonUrl": lessonUrl,
    "relatedTopics": relatedTopics,
  };
}

class LessonPack {
  final String packId, track, title;
  final List<Lesson> lessons;
  const LessonPack({
    required this.packId,
    this.track = "",
    this.title = "",
    this.lessons = const [],
  });

  factory LessonPack.fromJson(Map<String, dynamic> j) {
    final track = _str(j["track"]);
    return LessonPack(
      packId: _str(j["packId"]),
      track: track,
      title: _str(j["title"]),
      lessons: _mapList(
        j["lessons"],
      ).map((e) => Lesson.fromJson(e, packTrack: track)).toList(),
    );
  }
}
