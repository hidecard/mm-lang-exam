import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mm_lang_exam/src/lesson_screens.dart";
import "package:mm_lang_exam/src/logic.dart";
import "package:mm_lang_exam/src/models.dart";
import "package:mm_lang_exam/src/store.dart";

Map<String, dynamic> lessonJson(String id, String unit, int order) => {
  "id": id,
  "track": "korea",
  "unit": unit,
  "order": order,
  "title": "Lesson $id",
  "titleMm": "သင်ခန်းစာ $id",
  "level": "EPS",
  "objectivesMm": ["objective"],
  "sections": [
    {
      "headingMm": "အဆင့် ၁",
      "bodyMm": "body",
      "examples": [
        {
          "target": "안녕하세요",
          "reading": "annyeonghaseyo",
          "meaningMm": "မင်္ဂလာပါ",
        },
      ],
    },
  ],
  "vocab": [
    {"word": "공장", "reading": "gongjang", "meaningMm": "စက်ရုံ"},
  ],
  "dialogue": [
    {
      "speaker": "A",
      "target": "안녕하세요.",
      "reading": "annyeonghaseyo",
      "meaningMm": "မင်္ဂလာပါ။",
    },
  ],
  "checkpoint": [
    {
      "prompt": "p1",
      "options": ["a", "b", "c", "d"],
      "answerIndex": 1,
      "explanationMm": "e1",
    },
    {
      "prompt": "p2",
      "options": ["a", "b", "c", "d"],
      "answerIndex": 0,
      "explanationMm": "e2",
    },
    {
      "prompt": "p3",
      "options": ["a", "b", "c", "d"],
      "answerIndex": 2,
      "explanationMm": "e3",
    },
    {
      "prompt": "p4",
      "options": ["a", "b", "c", "d"],
      "answerIndex": 3,
      "explanationMm": "e4",
    },
  ],
  "lessonUrl": "https://www.atuthin.com/",
  "relatedTopics": ["greetings"],
};

Lesson lesson(String id, String unit, int order) =>
    Lesson.fromJson(lessonJson(id, unit, order));

void main() {
  group("lesson parsing", () {
    test("full schema parses exactly", () {
      final pack = LessonPack.fromJson({
        "packId": "demo-korea-lessons",
        "track": "korea",
        "title": "Demo",
        "lessons": [lessonJson("ko-l01", "Unit 1", 1)],
      });
      final l = pack.lessons.single;
      expect(l.id, "ko-l01");
      expect(l.track, "korea");
      expect(l.unit, "Unit 1");
      expect(l.order, 1);
      expect(l.objectivesMm, ["objective"]);
      expect(l.sections.single.examples.single.target, "안녕하세요");
      expect(l.vocab.single.word, "공장");
      expect(l.dialogue.single.speaker, "A");
      expect(l.checkpoint.length, 4);
      expect(l.checkpoint.first.options.length, 4);
      expect(l.checkpoint.first.answerIndex, 1);
      expect(l.lessonUrl, "https://www.atuthin.com/");
      expect(l.relatedTopics, ["greetings"]);
      expect(l.displayTitle(true), "သင်ခန်းစာ ko-l01");
      expect(l.displayTitle(false), "Lesson ko-l01");
    });

    test("missing optional fields default to empty, no crash", () {
      final l = Lesson.fromJson({"id": "x1"});
      expect(l.track, "");
      expect(l.unit, "");
      expect(l.sections, isEmpty);
      expect(l.vocab, isEmpty);
      expect(l.dialogue, isEmpty); // dialogue is optional
      expect(l.module, "");
      expect(l.skill, "");
      expect(l.skillOrder, 0);
      expect(l.free, isNull);
      expect(l.isSkillLesson, isFalse);
      expect(l.checkpoint, isEmpty);
      expect(l.lessonUrl, "");
    });

    test("numeric unit accepted and pack track fills missing lesson track", () {
      final pack = LessonPack.fromJson({
        "packId": "p",
        "track": "japan",
        "title": "t",
        "lessons": [
          {"id": "ja-l01", "unit": 1, "order": 1},
        ],
      });
      expect(pack.lessons.single.unit, "1");
      expect(pack.lessons.single.track, "japan");
    });

    test("toJson round-trips through fromJson", () {
      final l = lesson("ko-l01", "Unit 1", 1);
      final again = Lesson.fromJson(l.toJson());
      expect(again.id, l.id);
      expect(again.sections.single.headingMm, l.sections.single.headingMm);
      expect(again.checkpoint.length, 4);
      expect(again.dialogue.single.target, l.dialogue.single.target);
    });
  });

  group("lesson grouping and gating", () {
    final lessons = [
      lesson("ko-l03", "Unit 2", 3),
      lesson("ko-l01", "Unit 1", 1),
      lesson("ko-l02", "Unit 1", 2),
    ];

    test("sorted by order and grouped by unit in first-seen order", () {
      final groups = groupLessonsByUnit(lessons);
      expect(groups.map((g) => g.unit), ["Unit 1", "Unit 2"]);
      expect(groups.first.lessons.map((l) => l.id), ["ko-l01", "ko-l02"]);
      expect(firstLessonUnit(lessons), "Unit 1");
      expect(firstLessonUnit(const []), isNull);
    });

    test("basic-level first lessons free, rest Pro", () {
      final unit1 = lesson("ko-l01", "Unit 1", 1);
      final unit2 = lesson("ko-l03", "Unit 2", 3);
      expect(lessonIsFree(unit1, lessons), isTrue);
      expect(lessonIsFree(unit2, lessons), isFalse);
      expect(canOpenLesson(unit1, lessons, LicenceScope.none), isTrue);
      expect(canOpenLesson(unit2, lessons, LicenceScope.none), isFalse);
      expect(canOpenLesson(unit2, lessons, LicenceScope.korea), isTrue);
      expect(canOpenLesson(unit2, lessons, LicenceScope.japan), isFalse);
      expect(canOpenLesson(unit2, lessons, LicenceScope.bundle), isTrue);
    });
  });

  group("checkpoint scoring", () {
    final checkpoint = lesson("ko-l01", "Unit 1", 1).checkpoint;

    test("70 percent with all answered passes", () {
      // answers: correct, correct, correct, wrong = 3/4 = 75%
      final r = scoreCheckpoint(checkpoint, {0: 1, 1: 0, 2: 2, 3: 0});
      expect(r.correct, 3);
      expect(r.allAnswered, isTrue);
      expect(r.passed, isTrue);
    });

    test("below 70 percent does not pass", () {
      final r = scoreCheckpoint(checkpoint, {0: 1, 1: 0, 2: 0, 3: 0});
      expect(r.correct, 2);
      expect(r.passed, isFalse);
    });

    test("unanswered questions cannot pass", () {
      final r = scoreCheckpoint(checkpoint, {0: 1, 1: 0, 2: 2});
      expect(r.answered, 3);
      expect(r.allAnswered, isFalse);
      expect(r.passed, isFalse);
    });

    test("empty checkpoint never passes", () {
      final r = scoreCheckpoint(const [], const {});
      expect(r.total, 0);
      expect(r.passed, isFalse);
    });
  });

  group("lesson progress and completion (store)", () {
    AppState stateWithLessons() => AppState.test(
      testLessonPacks: [
        LessonPack(
          packId: "demo-korea-lessons",
          track: "korea",
          title: "Demo",
          lessons: [
            lesson("ko-l01", "Unit 1", 1),
            lesson("ko-l02", "Unit 2", 2),
          ],
        ),
      ],
    );

    test("progress counts done/total and next lesson", () {
      final state = stateWithLessons();
      var progress = state.lessonProgressFor("korea");
      expect(progress.done, 0);
      expect(progress.total, 2);
      expect(progress.fraction, 0);
      expect(state.nextLessonFor("korea")?.id, "ko-l01");
      // Unknown / empty track is a graceful zero, not a crash.
      expect(state.lessonProgressFor("china").total, 0);
      expect(state.lessonsFor("china"), isEmpty);

      state.markLessonComplete(state.lessonsFor("korea").first);
      progress = state.lessonProgressFor("korea");
      expect(progress.done, 1);
      expect(progress.percent, 50);
      expect(progress.remaining, 1);
      expect(state.nextLessonFor("korea")?.id, "ko-l02");
      expect(state.isLessonComplete("ko-l01"), isTrue);
    });

    test("toggle complete undoes completion", () {
      final state = stateWithLessons();
      final l = state.lessonsFor("korea").first;
      state.toggleLessonComplete(l);
      expect(state.isLessonComplete(l.id), isTrue);
      state.toggleLessonComplete(l);
      expect(state.isLessonComplete(l.id), isFalse);
    });

    test("checkpoint pass marks complete and keeps best score", () {
      final state = stateWithLessons();
      final l = state.lessonsFor("korea").first;
      final fail = scoreCheckpoint(l.checkpoint, {0: 1, 1: 1, 2: 1, 3: 1});
      expect(state.recordCheckpoint(l, fail), isFalse);
      expect(state.isLessonComplete(l.id), isFalse);
      final pass = scoreCheckpoint(l.checkpoint, {0: 1, 1: 0, 2: 2, 3: 3});
      expect(state.recordCheckpoint(l, pass), isTrue);
      expect(state.isLessonComplete(l.id), isTrue);
      expect(state.checkpointBest[l.id], 1.0);
      // A later worse attempt does not lower the best score.
      state.recordCheckpoint(l, fail);
      expect(state.checkpointBest[l.id], 1.0);
    });

    test("completion survives backup export/import round-trip", () {
      final state = stateWithLessons();
      state.markLessonComplete(state.lessonsFor("korea").first);
      final text = state.exportBackupText();
      final restored = stateWithLessons();
      expect(restored.importBackupText(text), isTrue);
      expect(restored.isLessonComplete("ko-l01"), isTrue);
      expect(restored.lessonProgressFor("korea").done, 1);
    });

    test("old backup without lesson keys imports as none done", () {
      final state = stateWithLessons();
      expect(
        state.importBackupText('{"app":"mm-lang-exam","version":1}'),
        isTrue,
      );
      expect(state.completedLessons, isEmpty);
      expect(state.checkpointBest, isEmpty);
    });
  });

  group("lesson widgets", () {
    testWidgets("level ladder shows units with progress and checkmark", (
      tester,
    ) async {
      final state = AppState.test(
        testLessonPacks: [
          LessonPack(
            packId: "demo-korea-lessons",
            track: "korea",
            title: "Demo",
            lessons: [
              lesson("ko-l01", "Unit 1", 1),
              lesson("ko-l02", "Unit 2", 2),
            ],
          ),
        ],
      );
      state.markLessonComplete(state.lessonsFor("korea").first);
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: LessonListScreen(state: state, track: "korea"),
        ),
      );
      await tester.pump();
      expect(find.text("Unit 1"), findsOneWidget);
      expect(find.text("Unit 2"), findsOneWidget);
      expect(find.textContaining("1 / 2"), findsWidgets);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      // Open Unit 2: its lesson is Pro-locked without a licence.
      await tester.tap(find.text("Unit 2"));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.lock_outline), findsWidgets);
    });

    testWidgets("empty lessons state does not crash", (tester) async {
      final state = AppState.test();
      await tester.pumpWidget(
        MaterialApp(
          home: LessonListScreen(state: state, track: "korea"),
        ),
      );
      await tester.pump();
      expect(find.byIcon(Icons.menu_book_outlined), findsOneWidget);
    });
  });
}
