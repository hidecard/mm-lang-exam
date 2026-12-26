import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mm_lang_exam/src/design.dart";
import "package:mm_lang_exam/src/lesson_screens.dart";
import "package:mm_lang_exam/src/models.dart";
import "package:mm_lang_exam/src/store.dart";

void main() {
  testWidgets("450-lesson level list scrolls to the end without exception", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final lessons = [
      for (var i = 1; i <= 450; i++)
        Lesson(
          id: "ko-$i",
          track: "korea",
          unit: "EPS Basic",
          order: i,
          title: "Lesson $i",
          titleMm: "သင်ခန်းစာ $i",
        ),
    ];
    final state = AppState.test(
      testLessonPacks: [
        LessonPack(
          packId: "perf",
          track: "korea",
          title: "Perf",
          lessons: lessons,
        ),
      ],
    );
    // Free-id cache: first 30 free, rest locked (gating preserved).
    expect(state.freeLessonIds("korea").length, 30);
    expect(state.isFreeLesson(lessons.first), isTrue);
    expect(state.isFreeLesson(lessons.last), isFalse);
    expect(
      identical(state.mainLessonsFor("korea"), state.mainLessonsFor("korea")),
      isTrue,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.light),
        home: LevelLessonsScreen(
          state: state,
          track: "korea",
          level: "EPS Basic",
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining("သင်ခန်းစာ 1"), findsWidgets);
    // Fling repeatedly to the bottom; lazy builder must keep up.
    for (var i = 0; i < 40; i++) {
      await tester.fling(find.byType(ListView), const Offset(0, -3000), 6000);
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.pumpAndSettle();
    expect(find.textContaining("သင်ခန်းစာ 450"), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
