import "package:flutter/material.dart";

import "src/design.dart";
import "src/shell.dart";
import "src/store.dart";

void main() {
  // runApp first, load async behind loading UI (never block first frame).
  final state = AppState();
  runApp(MmLangExamApp(state: state));
  state.load();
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
