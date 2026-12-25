import "package:flutter/material.dart";

import "src/design.dart";
import "src/shell.dart";
import "src/startup.dart";
import "src/store.dart";

/// Startup order is load-bearing (v0.3.0 black-screen fix, see
/// src/startup.dart): binding FIRST, runApp immediately with a visible
/// splash, and only then — after the first frame — construct AppState
/// (which builds the flutter_tts service; its constructor touches a
/// platform channel and throws if the binding does not exist yet) and
/// load content, guarded with try/catch + timeout behind the splash.
/// Any failure lands on an error screen with retry + diagnostics.
void main() {
  WidgetsFlutterBinding.ensureInitialized();

  AppState? state;
  final controller = StartupController(
    loader: (log) async {
      log.stage("ဝန်ဆောင်မှုများ ပြင်ဆင်နေပါသည်… (services)");
      state = AppState();
      log.stage("သင်ခန်းစာများ ဖတ်နေပါသည်… (content)");
      await state!.load(onStage: log.stage);
      if (state!.packs.isEmpty) {
        // Nothing usable loaded: error screen + retry beats an empty
        // shell. Partial loads still open (home shows the loadError).
        throw StateError(
          "No content packs loaded. ${state!.loadError ?? ""}".trim(),
        );
      }
      log.stage(
        "ဖတ်ပြီးပါပြီ: packs=${state!.packs.length} "
        "lessons=${state!.lessonPacks.length}",
      );
    },
  );
  installStartupErrorHandlers(controller);

  runApp(
    StartupRoot(
      controller: controller,
      readyBuilder: () => MmLangExamApp(state: state!),
    ),
  );
  // Heavy work starts only after the splash has painted its first frame.
  WidgetsBinding.instance.addPostFrameCallback((_) => controller.start());
}

class MmLangExamApp extends StatelessWidget {
  final AppState state;
  const MmLangExamApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        return MaterialApp(
          title: "Mm Lang Exam",
          debugShowCheckedModeBanner: false,
          theme: appTheme(Brightness.light, track: state.selectedTrack),
          darkTheme: appTheme(Brightness.dark, track: state.selectedTrack),
          themeMode: ThemeMode.system, // dark follows system, no toggle
          home: state.loaded
              ? AppShell(state: state)
              : Scaffold(
                  body: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const AppMark(size: 72),
                        const SizedBox(height: 20),
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(state.s.loading),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}
