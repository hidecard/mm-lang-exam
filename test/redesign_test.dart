import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mm_lang_exam/main.dart";
import "package:mm_lang_exam/src/design.dart";
import "package:mm_lang_exam/src/exam_screen.dart";
import "package:mm_lang_exam/src/lesson_screens.dart";
import "package:mm_lang_exam/src/models.dart";
import "package:mm_lang_exam/src/store.dart";
import "package:mm_lang_exam/src/study_screens.dart";

Question q(String id, String prompt, int answer) => Question(
  id: id,
  track: "korea",
  section: "Reading",
  topic: "Workplace",
  chapter: "Chapter 1",
  level: "EPS",
  prompt: prompt,
  options: const ["alpha", "beta", "gamma", "delta"],
  answerIndex: answer,
  explanationMm: "ရှင်းချက် $id",
);

Lesson lesson(String id, String unit, int order) => Lesson(
  id: id,
  track: "korea",
  unit: unit,
  order: order,
  title: "Lesson $order",
  titleMm: "သင်ခန်းစာ $order",
  level: "EPS",
  objectivesMm: const ["ရည်မှန်းချက်"],
  sections: const [
    LessonSection(headingMm: "အပိုင်း ၁", bodyMm: "ရှင်းပြချက် စာသား"),
  ],
  vocab: const [
    LessonVocab(word: "공장", reading: "gongjang", meaningMm: "စက်ရုံ"),
  ],
  checkpoint: const [
    CheckpointQuestion(
      prompt: "Pick beta",
      options: ["alpha", "beta"],
      answerIndex: 1,
      explanationMm: "beta မှန်သည်",
    ),
  ],
);

AppState sampleState() {
  final state = AppState.test(
    testPacks: [
      ContentPack(
        packId: "demo-korea",
        track: "korea",
        title: "Demo",
        questions: [
          q("q1", "First question?", 1),
          q("q2", "Second question?", 0),
        ],
        vocab: const [
          Vocab(
            id: "v1",
            track: "korea",
            word: "공장",
            reading: "gongjang",
            meaningMm: "စက်ရုံ",
            example: "공장에 갑니다.",
            exampleMm: "စက်ရုံသို့ သွားသည်။",
          ),
        ],
        mocks: const [
          MockExam(
            id: "m1",
            track: "korea",
            title: "Demo Mock 1",
            format: "EPS-TOPIK",
            durationMin: 50,
            sections: [
              MockSection("Reading", ["q1", "q2"]),
            ],
          ),
        ],
      ),
    ],
    testLessonPacks: [
      LessonPack(
        packId: "demo-lessons",
        track: "korea",
        title: "Demo",
        lessons: [lesson("l1", "Unit 1", 1), lesson("l2", "Unit 1", 2)],
      ),
    ],
  );
  state.langMm = false;
  return state;
}

void setView(
  WidgetTester tester,
  Size size, {
  Brightness brightness = Brightness.light,
  double textScale = 1.0,
}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

void main() {
  testWidgets("home dashboard phone 360x800 light: bottom nav + continue", (
    tester,
  ) async {
    setView(tester, const Size(360, 800));
    await tester.pumpWidget(MmLangExamApp(state: sampleState()));
    await tester.pump();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.text("Continue learning"), findsWidgets);
    expect(find.textContaining("Korea"), findsWidgets);
    expect(find.textContaining("Japan"), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets("home dashboard desktop 1280x800 dark: rail, no bottom nav", (
    tester,
  ) async {
    setView(tester, const Size(1280, 800), brightness: Brightness.dark);
    await tester.pumpWidget(MmLangExamApp(state: sampleState()));
    await tester.pump();
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text("Continue learning"), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets("home survives 320dp at 1.3x text scale", (tester) async {
    setView(tester, const Size(320, 700), textScale: 1.3);
    await tester.pumpWidget(MmLangExamApp(state: sampleState()));
    await tester.pump();
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("level ladder phone + desktop shows levels and next lesson", (
    tester,
  ) async {
    for (final size in [const Size(360, 800), const Size(1280, 800)]) {
      setView(
        tester,
        size,
        brightness: size.width > 600 ? Brightness.dark : Brightness.light,
      );
      final state = sampleState();
      await tester.pumpWidget(
        MaterialApp(
          theme: appTheme(Brightness.light),
          darkTheme: appTheme(Brightness.dark),
          themeMode: size.width > 600 ? ThemeMode.dark : ThemeMode.light,
          home: LessonListScreen(state: state, track: "korea"),
        ),
      );
      await tester.pump();
      expect(find.text("Unit 1"), findsOneWidget);
      expect(find.textContaining("0 / 2"), findsWidgets);
      expect(find.textContaining("Next lesson"), findsWidgets);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets("practice Check -> feedback -> summary (phone)", (tester) async {
    setView(tester, const Size(360, 800));
    final state = sampleState();
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        home: PracticeScreen(state: state, track: "korea"),
      ),
    );
    await tester.pump();
    expect(find.text("First question?"), findsOneWidget);
    // Check is disabled until an answer is selected.
    Finder checkButton() => find.ancestor(
      of: find.text("Check"),
      matching: find.bySubtype<FilledButton>(),
    );
    expect(tester.widget<FilledButton>(checkButton()).onPressed, isNull);
    await tester.tap(find.text("beta"));
    await tester.pump();
    expect(tester.widget<FilledButton>(checkButton()).onPressed, isNotNull);
    await tester.tap(find.text("Check"));
    await tester.pump();
    // PageScroll is lazy now: scroll the feedback into view.
    await tester.scrollUntilVisible(
      find.textContaining("ရှင်းချက် q1"),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text("Correct"), findsWidgets);
    expect(find.textContaining("ရှင်းချက် q1"), findsOneWidget);
    await tester.tap(find.text("Continue"));
    await tester.pump();
    expect(find.text("Second question?"), findsOneWidget);
    await tester.tap(find.text("beta")); // wrong (answer is alpha)
    await tester.pump();
    await tester.tap(find.text("Check"));
    await tester.pump();
    expect(find.textContaining("Wrong"), findsWidgets);
    await tester.tap(find.text("Finish"));
    await tester.pump();
    expect(find.text("Session complete"), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining("Review mistakes (1)"),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining("Review mistakes (1)"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("practice desktop dark: grouped filter sheet opens", (
    tester,
  ) async {
    setView(tester, const Size(1280, 800), brightness: Brightness.dark);
    final state = sampleState();
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.dark),
        home: PracticeScreen(state: state, track: "korea"),
      ),
    );
    await tester.pump();
    expect(find.textContaining("Topics"), findsOneWidget);
    await tester.tap(find.textContaining("Topics"));
    await tester.pumpAndSettle();
    expect(find.text("Workplace"), findsWidgets);
    expect(find.byType(TextField), findsOneWidget);
    await tester.tap(find.text("Workplace").last);
    await tester.pumpAndSettle();
    expect(find.text("First question?"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("mock briefing -> exam -> palette -> result (phone)", (
    tester,
  ) async {
    setView(tester, const Size(360, 800));
    final state = sampleState();
    final mock = state.mocksFor("korea").first;
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        home: ExamScreen(state: state, mock: mock),
      ),
    );
    await tester.pump();
    expect(find.text("Before you start"), findsOneWidget);
    await tester.tap(find.text("Start exam"));
    await tester.pump();
    expect(find.text("First question?"), findsOneWidget);
    await tester.tap(find.text("beta"));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.grid_view_outlined));
    await tester.pumpAndSettle();
    expect(find.text("Question palette"), findsOneWidget);
    await tester.tap(find.text("2").last);
    await tester.pumpAndSettle();
    expect(find.text("Second question?"), findsOneWidget);
    await tester.tap(find.text("alpha"));
    await tester.pump();
    await tester.tap(find.text("Submit"));
    await tester.pumpAndSettle();
    await tester.tap(find.text("Submit").last);
    await tester.pumpAndSettle();
    expect(find.text("2 / 2"), findsWidgets);
    await tester.scrollUntilVisible(
      find.text("Review answers"),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text("Review answers"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets("flashcard flip, grade with interval, summary", (tester) async {
    setView(tester, const Size(360, 800));
    final state = sampleState();
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        home: VocabScreen(state: state, track: "korea"),
      ),
    );
    await tester.pump();
    expect(find.text("공장"), findsOneWidget);
    await tester.tap(find.text("Show answer"));
    await tester.pumpAndSettle();
    expect(find.text("စက်ရုံ"), findsOneWidget);
    expect(find.textContaining("1d"), findsWidgets);
    await tester.tap(find.text("Good"));
    await tester.pumpAndSettle();
    expect(find.text("Session complete"), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
