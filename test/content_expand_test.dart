import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mm_lang_exam/src/design.dart";
import "package:mm_lang_exam/src/lesson_screens.dart";
import "package:mm_lang_exam/src/logic.dart";
import "package:mm_lang_exam/src/skill_hub.dart";
import "package:mm_lang_exam/src/store.dart";

/// v0.4.0 integration: real bundled content counts, canonical level
/// ladders, 150 skill lessons per skill/track, and the v0.4.0 free core
/// (30 basic main + 20/skill + 1 mock + 10 practice per skill/level).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppState state;
  setUpAll(() async {
    state = AppState();
    await state.load();
  });

  const tracks = ["korea", "japan", "english", "china"];
  // main = level lessons (+ English IELTS/TOEIC extras), skill = 4 x 150.
  const mainCounts = {"korea": 450, "japan": 405, "english": 408, "china": 390};
  const questionCounts = {
    "korea": 2720,
    "japan": 2240,
    "english": 2540,
    "china": 2620,
  };
  const vocabCounts = {
    "korea": 5000,
    "japan": 4300,
    "english": 5000,
    "china": 4862,
  };
  const mockCounts = {"korea": 27, "japan": 28, "english": 30, "china": 32};

  test("manifest loads clean: every listed pack present", () {
    expect(state.loadError, isNull);
    expect(state.packs.length, 4);
    expect(state.lessonPacks.length, 16);
  });

  test(
    "bundled totals: 4053 lessons, 10480 questions, 20162 vocab, 119 mocks",
    () {
      var lessons = 0, questions = 0, vocab = 0, mocks = 0;
      for (final track in tracks) {
        lessons += state.lessonsFor(track).length;
        questions += state.questionsFor(track).length;
        vocab += state.vocabFor(track).length;
        mocks += state.mocksFor(track).length;
        expect(
          state.mainLessonsFor(track).length,
          mainCounts[track],
          reason: "$track main lessons",
        );
        expect(
          state.skillLessonsFor(track).length,
          600,
          reason: "$track skill lessons",
        );
        expect(
          state.lessonsFor(track).length,
          mainCounts[track]! + 600,
          reason: "$track total lessons",
        );
        expect(
          state.questionsFor(track).length,
          questionCounts[track],
          reason: "$track questions",
        );
        expect(
          state.vocabFor(track).length,
          vocabCounts[track],
          reason: "$track vocab",
        );
        expect(
          state.mocksFor(track).length,
          mockCounts[track],
          reason: "$track mocks",
        );
      }
      // 1623 main/extras + 2400 skill lessons.
      expect(lessons, 4053);
      expect(questions, 10480);
      expect(vocab, 19662);
      expect(mocks, 119);
    },
  );

  test("level ladder: unit = level, canonical Basic->Advanced order", () {
    const expected = {
      "korea": [
        "EPS Basic",
        "TOPIK 1",
        "TOPIK 2",
        "TOPIK 3",
        "TOPIK 4",
        "TOPIK 5",
        "TOPIK 6",
      ],
      "japan": ["N5", "N4", "N3", "N2", "N1", "JFT-Basic"],
      "english": ["A1", "A2", "B1", "B2", "C1", "C2", "IELTS/TOEIC"],
      "china": [
        "HSK 1",
        "HSK 2",
        "HSK 3",
        "HSK 4",
        "HSK 5",
        "HSK 6",
        "HSK 7-9",
      ],
    };
    const perLevel = {
      "korea": [90, 60, 60, 60, 60, 60, 60],
      "japan": [95, 70, 70, 70, 70, 30],
      "english": [60, 60, 60, 60, 60, 60, 48],
      "china": [30, 60, 60, 60, 60, 60, 60],
    };
    for (final track in tracks) {
      final groups = groupLessonsByLevel(state.mainLessonsFor(track));
      expect(
        groups.map((g) => g.unit).toList(),
        expected[track],
        reason: "$track ladder order",
      );
      expect(
        groups.map((g) => g.lessons.length).toList(),
        perLevel[track],
        reason: "$track per-level counts",
      );
      for (final g in groups) {
        // unit is the level label; module parsed but invisible metadata.
        expect(
          g.lessons.every((l) => l.unit == g.unit && l.level == g.unit),
          isTrue,
          reason: "$track ${g.unit} unit/level",
        );
        expect(
          g.lessons.every((l) => l.module.isNotEmpty),
          isTrue,
          reason: "$track ${g.unit} module parsed",
        );
        // Numbered sequence: strictly increasing order inside the level.
        for (var i = 1; i < g.lessons.length; i++) {
          expect(
            g.lessons[i].order,
            greaterThan(g.lessons[i - 1].order),
            reason: "$track ${g.unit} sequence",
          );
        }
      }
    }
  });

  test("150 skill lessons per skill per track, grouped by level", () {
    for (final track in tracks) {
      for (final skill in Skill.values) {
        final lessons = state.skillLessonsFor(track, skill);
        expect(lessons.length, 150, reason: "$track $skill");
        expect(
          lessons.map((l) => l.skillOrder).toList(),
          [for (var i = 1; i <= 150; i++) i],
          reason: "$track $skill skillOrder 1..150",
        );
        expect(lessons.every((l) => skillFromName(l.skill) == skill), isTrue);
        final groups = groupLessonsByLevel(lessons);
        // Group levels follow the canonical ladder (subset is allowed).
        final ranks = [for (final g in groups) levelRank(track, g.unit)];
        expect(ranks, [...ranks]..sort(), reason: "$track $skill levels");
        expect(groups.fold<int>(0, (a, g) => a + g.lessons.length), 150);
      }
    }
  });

  test("free core: 30 basic main + 20 per skill + 1 mock per track", () {
    for (final track in tracks) {
      final lessons = state.lessonsFor(track);
      final main = state.mainLessonsFor(track);
      final basic = basicLevelForTrack(track);
      final freeMain = main.where((l) => lessonIsFree(l, lessons)).toList();
      expect(freeMain.length, 30, reason: "$track free main");
      expect(
        freeMain.every((l) => l.unit == basic),
        isTrue,
        reason: "$track free main all in $basic",
      );
      expect(
        freeMain,
        main.take(30).toList(),
        reason: "$track free main = first 30 of basic level",
      );
      // 31st basic lesson (where the basic level has one) is Pro.
      final basicLessons = main.where((l) => l.unit == basic).toList();
      if (basicLessons.length > 30) {
        expect(
          lessonIsFree(basicLessons[30], lessons),
          isFalse,
          reason: "$track basic #31 locked",
        );
      }
      for (final skill in Skill.values) {
        final skillLessons = state.skillLessonsFor(track, skill);
        final free = skillLessons
            .where((l) => lessonIsFree(l, lessons))
            .toList();
        expect(free.length, 20, reason: "$track $skill free skill lessons");
        expect(free.every((l) => l.skillOrder <= 20), isTrue);
        expect(
          lessonIsFree(skillLessons[20], lessons),
          isFalse,
          reason: "$track $skill #21 locked",
        );
        // Pack free flag, where present, agrees with the rule.
        for (final l in skillLessons) {
          if (l.free != null) {
            expect(
              l.free,
              lessonIsFree(l, lessons),
              reason: "${l.id} free flag",
            );
          }
        }
      }
      expect(
        lessons.where((l) => lessonIsFree(l, lessons)).length,
        110,
        reason: "$track total free lessons",
      );
      expect(canOpenLesson(main.last, lessons, LicenceScope.none), isFalse);
      expect(canOpenLesson(main.last, lessons, LicenceScope.bundle), isTrue);
      // 1 free mock per track.
      expect(mockIsFree(0), isTrue);
      expect(state.mocksFor(track).asMap().keys.where(mockIsFree).length, 1);
      expect(canOpenMock(1, LicenceScope.none, track), isFalse);
      expect(canOpenMock(1, LicenceScope.bundle, track), isTrue);
      // Mock level parsed for every mock.
      expect(
        state.mocksFor(track).every((m) => m.level.isNotEmpty),
        isTrue,
        reason: "$track mock levels",
      );
      expect(
        canUseVocabItem(kFreeVocabPerTrack, LicenceScope.none, track),
        isFalse,
      );
    }
  });

  test("free practice: first 10 per skill-section per level", () {
    // Exact free counts over all questions and over MCQ-only practice.
    const freeAll = {"korea": 280, "japan": 220, "english": 280, "china": 260};
    const freeMcq = {"korea": 140, "japan": 120, "english": 140, "china": 200};
    for (final track in tracks) {
      final questions = state.questionsFor(track);
      final free = freePracticeQuestions(questions, LicenceScope.none, track);
      expect(free.length, freeAll[track], reason: "$track free questions");
      final mcq = questions.where((q) => q.isMcq).toList();
      expect(
        freePracticeQuestions(mcq, LicenceScope.none, track).length,
        freeMcq[track],
        reason: "$track free MCQ practice",
      );
      // No (skill, level) group exceeds the cap.
      final counts = <String, int>{};
      for (final q in free) {
        final key = "${skillOf(q).name}|${q.level}";
        counts[key] = (counts[key] ?? 0) + 1;
        expect(counts[key], lessThanOrEqualTo(kFreePracticePerSkillLevel));
      }
      // Licence unlocks everything.
      expect(
        freePracticeQuestions(questions, LicenceScope.bundle, track).length,
        questions.length,
      );
    }
  });

  test("every track has all 4 skills with speaking/writing prompts", () {
    for (final track in tracks) {
      for (final stat in skillStats(state.questionsFor(track), const {})) {
        expect(
          stat.total,
          greaterThan(0),
          reason: "$track ${stat.skill} must not be empty",
        );
      }
      final speaking = state
          .questionsFor(track)
          .where((q) => q.isSpeaking && !q.isMcq)
          .length;
      final writing = state
          .questionsFor(track)
          .where((q) => q.isWriting && !q.isMcq)
          .length;
      expect(speaking, greaterThanOrEqualTo(20), reason: track);
      expect(writing, greaterThanOrEqualTo(20), reason: track);
    }
  });

  test("every lesson checkpoint has 5 valid questions", () {
    for (final track in tracks) {
      for (final lesson in state.lessonsFor(track)) {
        expect(lesson.checkpoint.length, 5, reason: lesson.id);
        for (final cp in lesson.checkpoint) {
          expect(cp.isValid, isTrue, reason: lesson.id);
        }
      }
    }
  });

  testWidgets("level picker + skill hub render (phone + desktop dark)", (
    tester,
  ) async {
    state.langMm = false;
    for (final size in [const Size(360, 800), const Size(1280, 800)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(Brightness.light),
          darkTheme: appTheme(Brightness.dark),
          themeMode: size.width > 600 ? ThemeMode.dark : ThemeMode.light,
          home: LessonListScreen(state: state, track: "korea"),
        ),
      );
      await tester.pump();
      // Ladder: basic level first with count + progress.
      expect(find.text("EPS Basic"), findsOneWidget);
      expect(find.textContaining("90 lessons"), findsOneWidget);
      expect(find.textContaining("0 / 450"), findsWidgets);
      expect(tester.takeException(), isNull);
      // Open the level: numbered lessons, no module headers.
      await tester.tap(find.text("EPS Basic"));
      await tester.pumpAndSettle();
      expect(find.textContaining("90 lessons"), findsWidgets);
      expect(find.byType(LessonRow), findsWidgets);
      expect(find.textContaining("M1:"), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
    }

    // Skill hub: 150 lessons per skill, tap opens grouped lesson list.
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        home: Scaffold(
          body: SingleChildScrollView(
            child: SkillHubSection(state: state, track: "korea"),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining("Lessons 0/150"), findsNWidgets(4));
    await tester.tap(find.text("Listening"));
    await tester.pumpAndSettle();
    expect(find.text("Practice questions"), findsOneWidget);
    expect(find.textContaining("150 skill lessons"), findsOneWidget);
    expect(find.text("EPS Basic"), findsWidgets);
    expect(find.byType(LessonRow), findsWidgets);
    expect(find.textContaining("Listening Practice"), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
