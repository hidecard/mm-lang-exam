import "package:flutter/material.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mm_lang_exam/main.dart";
import "package:mm_lang_exam/src/models.dart";
import "package:mm_lang_exam/src/store.dart";

void main() {
  testWidgets("home shows 4-track picker", (tester) async {
    final state = AppState.test(
      testPacks: const [
        ContentPack(packId: "demo-korea", track: "korea", title: "Demo"),
      ],
    );
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MmLangExamApp(state: state));
    await tester.pump();
    expect(find.text("Mm Lang Exam"), findsOneWidget);
    expect(find.textContaining("Korea"), findsWidgets);
    expect(find.textContaining("Japan"), findsWidgets);
    // Disclaimer present on home.
    expect(find.textContaining("official"), findsWidgets);
  });

  testWidgets("backup export/import round-trips", (tester) async {
    final state = AppState.test();
    state.langMm = false;
    final text = state.exportBackupText();
    final restored = AppState.test();
    expect(restored.importBackupText(text), isTrue);
    expect(restored.langMm, isFalse);
    expect(restored.importBackupText("{}"), isFalse);
  });
}
