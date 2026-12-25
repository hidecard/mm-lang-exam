/// Startup safety net: the app must NEVER open to a black/blank screen.
///
/// Root cause of the v0.3.0 black screen (Redmi Note 13 Pro): `main()`
/// constructed `AppState()` BEFORE `runApp()` and never called
/// `WidgetsFlutterBinding.ensureInitialized()`. `AppState` eagerly builds
/// `FlutterTtsService`, whose field `FlutterTts()` calls
/// `MethodChannel.setMethodCallHandler` in its constructor. That resolves
/// `ServicesBinding.instance`, which is still null before the binding
/// exists, so `main()` threw before `runApp()` — no first frame was ever
/// drawn and the native launch theme (black in dark mode) stayed forever.
/// Tests never caught it because the test binding is pre-initialised.
///
/// Rules enforced here:
/// - Binding first, `runApp` immediately with a visible splash.
/// - Heavy work (content load, plugin construction) runs after the first
///   frame, guarded by try/catch + timeout, with a stage log.
/// - Any failure shows a screenshot-able error screen with retry and the
///   stage diagnostics — never black, never silent.
library;

import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter/material.dart";

import "design.dart" show AppMark, kAppVersion;

/// One timestamped line in the startup stage log.
class StartupStage {
  final String label;
  final Duration at;
  const StartupStage(this.label, this.at);
  String get line => "[${at.inMilliseconds}ms] $label";
}

/// Append-only stage log shown on the splash (current stage) and on the
/// error screen (full log, for screenshots).
class StartupLog extends ChangeNotifier {
  final Stopwatch _clock = Stopwatch()..start();
  final List<StartupStage> stages = [];

  String get currentStage =>
      stages.isEmpty ? "စတင်နေပါသည်…" : stages.last.label;

  String get diagnostics =>
      "Mm Lang Exam v$kAppVersion startup log\n"
      "${stages.map((s) => s.line).join("\n")}";

  void stage(String label) {
    stages.add(StartupStage(label, _clock.elapsed));
    debugPrint("[startup] ${stages.last.line}");
    notifyListeners();
  }
}

enum StartupPhase { loading, ready, failed }

/// Drives splash -> ready / error+retry. The [loader] does the heavy work
/// (construct services, load content) and reports stages via the log.
/// A loader that throws, or exceeds [timeout], lands on the error screen;
/// retry re-runs the loader from scratch.
class StartupController extends ChangeNotifier {
  StartupController({
    required this.loader,
    this.timeout = const Duration(seconds: 45),
  });

  final Future<void> Function(StartupLog log) loader;
  final Duration timeout;
  final StartupLog log = StartupLog();

  StartupPhase phase = StartupPhase.loading;
  String? errorText;
  int _generation = 0;
  bool _started = false;

  /// Begin loading. Call after the first frame so the splash paints first.
  void start() {
    if (_started) return;
    _started = true;
    unawaited(_run());
  }

  void retry() {
    if (phase == StartupPhase.loading) return;
    phase = StartupPhase.loading;
    errorText = null;
    log.stage("ထပ်ကြိုးစားနေပါသည်… (retry)");
    notifyListeners();
    unawaited(_run());
  }

  /// Record a fatal error from the global handlers. Before ready this
  /// switches to the error screen; after ready it only logs (the running
  /// app keeps its UI instead of being yanked away).
  void reportFatal(String source, Object error) {
    log.stage("ERROR ($source): $error");
    if (phase != StartupPhase.ready) {
      _generation++; // invalidate any in-flight loader
      phase = StartupPhase.failed;
      errorText = "$source: $error";
      notifyListeners();
    }
  }

  Future<void> _run() async {
    final gen = ++_generation;
    try {
      await loader(log).timeout(
        timeout,
        onTimeout: () => throw TimeoutException(
          "Startup did not finish within ${timeout.inSeconds}s "
          "(last stage: ${log.currentStage})",
        ),
      );
      if (gen != _generation) return;
      log.stage("အသင့်ဖြစ်ပါပြီ (ready)");
      phase = StartupPhase.ready;
      errorText = null;
    } catch (e) {
      if (gen != _generation) return;
      log.stage("ERROR: $e");
      phase = StartupPhase.failed;
      errorText = e.toString();
    }
    notifyListeners();
  }
}

/// Install global error handlers that feed the startup error UI instead
/// of a black screen / silent death. Returns a function restoring the
/// previous handlers (used by tests).
VoidCallback installStartupErrorHandlers(StartupController controller) {
  final prevFlutterOnError = FlutterError.onError;
  final prevPlatformOnError = PlatformDispatcher.instance.onError;
  final prevErrorWidgetBuilder = ErrorWidget.builder;

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    controller.reportFatal("FlutterError", details.exception);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    controller.reportFatal("PlatformDispatcher", error);
    return true; // handled: shown on the error screen, app stays alive
  };
  // A widget build failure must render a visible box, never blank/black.
  ErrorWidget.builder = (details) => Material(
    color: const Color(0xFFFFF3E0),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        child: Text(
          "အမှားတစ်ခု ဖြစ်သွားပါသည် (something went wrong)\n\n"
          "${details.exception}",
          style: const TextStyle(color: Color(0xFF4E2600), height: 1.5),
        ),
      ),
    ),
  );

  return () {
    FlutterError.onError = prevFlutterOnError;
    PlatformDispatcher.instance.onError = prevPlatformOnError;
    ErrorWidget.builder = prevErrorWidgetBuilder;
  };
}

/// Root widget: splash while loading, error+retry on failure, then the
/// real app from [readyBuilder]. Explicit colours (not theme-derived) so
/// the splash can never render black-on-black in either brightness.
class StartupRoot extends StatelessWidget {
  final StartupController controller;
  final Widget Function() readyBuilder;
  const StartupRoot({
    super.key,
    required this.controller,
    required this.readyBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        if (controller.phase == StartupPhase.ready) return readyBuilder();
        final dark =
            MediaQuery.platformBrightnessOf(context) == Brightness.dark;
        return MaterialApp(
          title: "Mm Lang Exam",
          debugShowCheckedModeBanner: false,
          home: controller.phase == StartupPhase.failed
              ? StartupErrorScreen(controller: controller, dark: dark)
              : StartupSplash(controller: controller, dark: dark),
        );
      },
    );
  }
}

({Color bg, Color fg, Color muted}) _palette(bool dark) => dark
    ? (
        bg: const Color(0xFF1C2029),
        fg: const Color(0xFFE8EAF0),
        muted: const Color(0xFFB9BFCB),
      )
    : (
        bg: const Color(0xFFF6F7F9),
        fg: const Color(0xFF191D26),
        muted: const Color(0xFF4A5163),
      );

/// Visible loading splash: app mark, name, spinner, current stage.
class StartupSplash extends StatelessWidget {
  final StartupController controller;
  final bool dark;
  const StartupSplash({super.key, required this.controller, this.dark = false});

  @override
  Widget build(BuildContext context) {
    final c = _palette(dark);
    return Scaffold(
      key: const Key("startup-splash"),
      backgroundColor: c.bg,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppMark(size: 72),
              const SizedBox(height: 20),
              Text(
                "Mm Lang Exam",
                style: TextStyle(
                  color: c.fg,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "ဘာသာစကား စာမေးပွဲ လေ့ကျင့်ရန်",
                style: TextStyle(color: c.muted, fontSize: 15, height: 1.6),
              ),
              const SizedBox(height: 28),
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              ListenableBuilder(
                listenable: controller.log,
                builder: (context, _) => Text(
                  controller.log.currentStage,
                  key: const Key("startup-stage"),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.muted, fontSize: 14, height: 1.6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Failure screen: Burmese explanation, retry, and the full stage log so
/// a screenshot carries enough diagnostics to fix the cause.
class StartupErrorScreen extends StatelessWidget {
  final StartupController controller;
  final bool dark;
  const StartupErrorScreen({
    super.key,
    required this.controller,
    this.dark = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = _palette(dark);
    return Scaffold(
      key: const Key("startup-error"),
      backgroundColor: c.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              Icon(Icons.error_outline, size: 56, color: c.fg),
              const SizedBox(height: 16),
              Text(
                "App ဖွင့်မရပါ",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.fg,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "စတင်ချိန်မှာ အမှားတစ်ခု ဖြစ်သွားပါသည်။ "
                "ထပ်ကြိုးစားကြည့်ပါ။ မရသေးရင် ဒီမျက်နှာပြင်ကို "
                "screenshot ရိုက်ပြီး ပို့ပေးပါ။",
                textAlign: TextAlign.center,
                style: TextStyle(color: c.muted, fontSize: 15, height: 1.65),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                key: const Key("startup-retry"),
                onPressed: controller.retry,
                icon: const Icon(Icons.refresh),
                label: const Text("ထပ်ကြိုးစားရန် (Retry)"),
              ),
              const SizedBox(height: 24),
              Text(
                "အမှား အသေးစိတ် (diagnostics)",
                style: TextStyle(
                  color: c.fg,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF12141A)
                      : const Color(0xFFEFF1F5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  "${controller.errorText ?? ""}\n\n"
                  "${controller.log.diagnostics}",
                  key: const Key("startup-diagnostics"),
                  style: TextStyle(
                    color: c.fg,
                    fontSize: 12.5,
                    height: 1.55,
                    fontFamily: "monospace",
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
