# Mm Lang Exam

**Korea EPS-TOPIK style + Japan JLPT N5/N4 & JFT-Basic style + English IELTS/TOEIC/DET style + China HSK 3.0 (levels 1–3) style** mock exams **and step-by-step lessons** for Myanmar learners — in one fully offline Flutter app (Android + Windows + macOS), with Burmese explanations on every question.

> မြန်မာအကျဉ်း: ဘာသာ ၄ ခု (ကိုရီးယား EPS-TOPIK ပုံစံ၊ ဂျပန် JLPT N5/N4 + JFT-Basic ပုံစံ၊ အင်္ဂလိပ် IELTS/TOEIC/DET ပုံစံ၊ တရုတ် HSK 1–3 ပုံစံ) အတွက် mock စာမေးပွဲ + အဆင့်ဆင့် သင်ခန်းစာ app ဖြစ်သည်။ လုံးဝ Offline၊ account မလို၊ ကြော်ငြာ မပါ၊ မေးခွန်းတိုင်း မြန်မာရှင်းချက် ပါသည်။ Free core ထာဝရ အခမဲ့၊ Pro ဘာသာတစ်ခု 19,000 MMK / ၄ ဘာသာ bundle 49,000 MMK (lifetime တစ်ခါဝယ်)။

## Features

- **4-track picker home** → per-track dashboard with the real exam formats:
  - Korea EPS-TOPIK style: 40Q / 50 min (Reading 20 + Listening 20)
  - Japan: JLPT N5 ~62Q / 90 min, N4 ~80Q / 115 min, JFT-Basic ~50Q / 60 min
  - English: IELTS / TOEIC / DET style
  - China HSK 3.0: HSK 1 40Q, HSK 2 60Q, HSK 3 70Q
- **Lessons** for all 4 languages (not exam-only): per-track lesson list grouped by unit with completion checkmarks and a progress bar; step-by-step reader (objectives, numbered sections, examples that fit the lesson, vocab table, dialogue, related topics, AtuThin link); end-of-lesson **checkpoint quiz** with instant feedback and Burmese explanations — 70% correct marks the lesson complete (an explicit complete/undo button also works). Completion is persisted locally and feeds the track dashboard, home counts and study plan (lessons done/total, next lesson, lessons/day target).
- **Mock exams** with timer, question palette, flag-for-review, submit confirmation, result by section/topic, and full review with Burmese explanations + AtuThin lesson links.
- **Practice by topic/chapter** with instant feedback.
- **Vocabulary flashcards** with spaced repetition (Again / Good / Easy).
- **Listening player UI**: plays bundled audio when a question has `audioFile`; otherwise it honestly says audio is not included yet and offers the script to read — never presented as real listening. A `TtsHook`/`AudioHook` interface is ready for a verified on-device TTS/audio engine (not yet bundled — see TODOs).
- **Kanji/character practice**: recognition MCQ + reading reveal (from vocab).
- **English Writing** (model answer + rubric self-check, word count, timer) and **Speaking** (prompt + timer + self-check). These never claim a real band score; any level is the learner's own estimate. Microphone recording is not in the V1 engine yet and the UI says so.
- **Wrong-question book** with spaced-repetition review, **weak-topic analysis** from answer history, **study plan** with exam-date countdown and daily target.
- **Local-only progress**, backup/restore via file + copy/paste JSON text.
- **Burmese UI by default**, English toggle. **Dark mode follows system** (no manual toggle).
- **No internet permission** in the Android manifest (any build type) — the offline claim is true. Icons, not emoji, in the UI.

## Pricing

| Tier | Price | Includes |
|---|---|---|
| Free core | Free forever | Per track: all lessons in the first unit + first mock + limited practice (20) + limited vocab (30) |
| Pro (one track) | **19,000 MMK** lifetime | Everything in that track, including all lessons |
| Pro bundle | **49,000 MMK** lifetime | All 4 tracks |

Licence activation is offline (key entry on the Pro/Licence screen).

## Content packs

Content is data, not code. Packs live in `assets/content/` and are listed in `assets/content/manifest.json` (`{"packs": ["file.json", ...], "lessonPacks": ["lessons/korea-lessons.json", ...]}`). A missing `lessonPacks` key (or a missing lesson file) is tolerated: lessons simply show an empty state instead of crashing.

```jsonc
// Pack:    {packId, track, title, questions:[], vocab:[], mocks:[]}
// Question:{id, track ("korea"|"japan"|"english"|"china"), section, topic,
//           chapter, level, prompt, passage?, audioScript?, audioFile?,
//           options[], answerIndex, explanationMm, lessonUrl}
// Vocab:   {id, track, word, reading, meaningMm, example, exampleMm, level, chapter}
// Mock:    {id, track, title, format, durationMin,
//           sections:[{name, questionIds[]}]}
// English writing/speaking prompts: section "writing"/"speaking",
// options [], answerIndex -1, explanationMm = model + rubric.
// LessonPack: {packId, track, title, lessons:[]}
// Lesson: {id, track ("korea"|"japan"|"english"|"china"), unit, order,
//   title, titleMm, level, objectivesMm:[],
//   sections:[{headingMm, bodyMm, examples:[{target, reading, meaningMm}]}],
//   vocab:[{word, reading, meaningMm}],
//   dialogue:[{speaker, target, reading, meaningMm}] (optional),
//   checkpoint:[{prompt, options:[4], answerIndex, explanationMm}],
//   lessonUrl, relatedTopics:[]}
```

Lesson gating: lessons in a track's **first unit are free**; later units need Pro for that track (or the bundle). Real lesson packs integrate by replacing/adding files under `assets/content/lessons/` and listing them in the manifest — no code change. (Note: `assets/content/lessons/` is listed separately in `pubspec.yaml` because a Flutter asset directory entry does not recurse into subdirectories.)

The repo ships the **integrated V1 own-written content** (2026-12-23): Korea 800 questions + 1,500 vocab + 10 mocks (40Q/50min), Japan 800 + 1,500 (incl. 300 kanji) + 15 mocks (N5/N4/JFT), English 800 listening/reading + 40 writing models + 60 speaking prompts + 2,000 vocab + 15 mocks, China HSK 3.0 L1–3 700 + 1,000 vocab + 262 character-practice entries + 15 mocks — and **241 lessons** (Korea 60, Japan 65, English 68, China 48) with Burmese explanations and checkpoint questions. Every question is original — never copied from textbooks or past papers. Content validators pass with 0 errors; native-speaker review is still owed before launch (see Known TODOs).

## Build

```bash
flutter pub get
flutter analyze
flutter test
flutter run                 # Android / Windows / macOS device
flutter build apk --release
flutter build appbundle --release
flutter build windows --release
flutter build macos --release
```

CI (`.github/workflows/build.yml`) runs analyze + test, then builds Android APK/AAB, Windows and macOS artifacts.

## Disclaimer

This app is **not official**. EPS-TOPIK, JLPT, JFT-Basic, IELTS, TOEIC, Duolingo English Test and HSK names are used only to describe exam styles (nominative use) and imply no affiliation with or endorsement by the respective organisations. Mock scores are **estimates**; there is **no pass guarantee**. All questions are original, written for this app.

## Known TODOs (honest list)

- **Licence verifier is a placeholder**: key format/checksum only (`MLE1-<SCOPE>-XXXX-XXXX`). Replace with real offline **Ed25519** verification (embedded public key + seller signing tool) before selling Pro. See `lib/src/logic.dart`.
- **Listening audio/TTS not bundled**: hook interfaces exist (`lib/src/listening.dart`); verify an on-device TTS engine on a real phone or bundle pre-generated audio, then implement.
- **Speaking recording not implemented**: prompt + timer + self-check only; UI states this.
- Native-speaker/teacher review of all four languages + Burmese glosses is still owed before launch; template-generated question shapes repeat (prompts unique, answers validated). Mocks rotate from the practice pool, so questions can repeat across mocks (never inside one). English writing models are shorter than real tasks and say so.
- AtuThin lesson links are shown as copyable text (the app has no internet permission and no url-launcher dependency, so it cannot open a browser itself).
- Release signing keystores, store listings, and real-device QA are owner tasks.
