import "dart:async";

import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:mm_lang_exam/main.dart";
import "package:mm_lang_exam/src/startup.dart";
import "package:mm_lang_exam/src/store.dart";

/// v0.3.0 black-screen regression tests. Root cause: AppState (which
/// eagerly builds the flutter_tts service; its constructor touches a
/// platform channel) was constructed before runApp() with no binding
/// initialised, so main() threw before the first frame. These tests pin
/// the fixed behaviour: visible splash immediately, error+retry on any
/// load failure (including missing plugin channels), never black.
void main() {
  Widget root(StartupController c) => StartupRoot(
    controller: c,
    readyBuilder: () =>
        const MaterialApp(home: Scaffold(body: Text("HOME-READY"))),
  );

  testWidgets("splash is visible with name, spinner and stage while loading", (
    tester,
  ) async {
    final gate = Completer<void>();
    final c = StartupController(
      loader: (log) async {
        log.stage("content ဖတ်နေပါသည်…");
        await gate.future;
      },
    );
    await tester.pumpWidget(root(c));
    c.start();
    await tester.pump();

    expect(find.byKey(const Key("startup-splash")), findsOneWidget);
    expect(find.text("Mm Lang Exam"), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(const Key("startup-stage")), findsOneWidget);
    expect(find.textContaining("content"), findsOneWidget);
    // Splash background is an explicit non-black colour.
    final scaffold = tester.widget<Scaffold>(
      find.byKey(const Key("startup-splash")),
    );
    expect(scaffold.backgroundColor, isNot(Colors.black));
    expect(scaffold.backgroundColor, isNotNull);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text("HOME-READY"), findsOneWidget);
  });

  testWidgets(
    "content failure shows error + retry + diagnostics, retry works",
    (tester) async {
      var attempts = 0;
      final c = StartupController(
        loader: (log) async {
          attempts++;
          log.stage("manifest ဖတ်နေပါသည်…");
          if (attempts == 1) throw StateError("manifest.json missing");
        },
      );
      await tester.pumpWidget(root(c));
      c.start();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key("startup-error")), findsOneWidget);
      expect(find.text("App ဖွင့်မရပါ"), findsOneWidget);
      expect(find.byKey(const Key("startup-retry")), findsOneWidget);
      final diag = tester.widget<SelectableText>(
        find.byKey(const Key("startup-diagnostics")),
      );
      expect(diag.data, contains("manifest.json missing"));
      expect(diag.data, contains("startup log"));

      await tester.tap(find.byKey(const Key("startup-retry")));
      await tester.pumpAndSettle();
      expect(find.text("HOME-READY"), findsOneWidget);
      expect(attempts, 2);
    },
  );

  testWidgets("missing plugin channel during startup -> error, not black", (
    tester,
  ) async {
    // Simulate a plugin that failed to register: the platform side
    // answers with MissingPluginException (in tests an unmocked channel
    // would silently return null instead).
    const channel = MethodChannel("mm_lang_exam/no_such_plugin");
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (_) async => throw MissingPluginException("no plugin registered"),
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final c = StartupController(
      loader: (log) async {
        log.stage("services ပြင်ဆင်နေပါသည်…");
        await channel.invokeMethod<void>("init");
      },
    );
    await tester.pumpWidget(root(c));
    c.start();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key("startup-error")), findsOneWidget);
    expect(find.byKey(const Key("startup-retry")), findsOneWidget);
    final diag = tester.widget<SelectableText>(
      find.byKey(const Key("startup-diagnostics")),
    );
    expect(diag.data, contains("MissingPluginException"));
  });

  testWidgets("hung loader times out onto the error screen", (tester) async {
    final c = StartupController(
      timeout: const Duration(milliseconds: 50),
      loader: (log) => Completer<void>().future, // never completes
    );
    await tester.pumpWidget(root(c));
    c.start();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(find.byKey(const Key("startup-error")), findsOneWidget);
    final diag = tester.widget<SelectableText>(
      find.byKey(const Key("startup-diagnostics")),
    );
    expect(diag.data, contains("TimeoutException"));
  });

  testWidgets("global FlutterError handler shows error UI before ready", (
    tester,
  ) async {
    final gate = Completer<void>();
    final c = StartupController(loader: (log) => gate.future);
    final restore = installStartupErrorHandlers(c);
    addTearDown(restore);
    await tester.pumpWidget(root(c));
    c.start();
    await tester.pump();
    expect(find.byKey(const Key("startup-splash")), findsOneWidget);

    FlutterError.onError!(
      FlutterErrorDetails(exception: StateError("boom before first frame")),
    );
    await tester.pump();
    expect(find.byKey(const Key("startup-error")), findsOneWidget);
    expect(find.textContaining("boom before first frame"), findsWidgets);
    gate.complete();
    restore(); // before the test framework's invariant checks
  });

  testWidgets("real app widget pumps home with default (unmocked) services", (
    tester,
  ) async {
    // AppState with real plugin services: construction must not throw
    // once the binding exists, and the shell must render (not black).
    final state = AppState.test();
    await tester.pumpWidget(MmLangExamApp(state: state));
    await tester.pump();
    expect(find.byType(Scaffold), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
