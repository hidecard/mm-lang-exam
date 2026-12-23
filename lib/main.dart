import "package:flutter/material.dart";

import "src/screens.dart";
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
        final seed = const Color(0xFF0F766E);
        ThemeData theme(Brightness b) => ThemeData(
              colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: b),
              useMaterial3: true,
              fontFamily: "NotoSansMyanmar",
            );
        return MaterialApp(
          title: "Mm Lang Exam",
          debugShowCheckedModeBanner: false,
          theme: theme(Brightness.light),
          darkTheme: theme(Brightness.dark),
          themeMode: ThemeMode.system, // dark follows system, no toggle
          home: state.loaded
              ? HomeScreen(state: state)
              : Scaffold(
                  body: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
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
