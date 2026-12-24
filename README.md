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
- **Listening audio (on-device TTS)**: listening questions are spoken by the phone's built-in TTS engine (`flutter_tts`, ko-KR/ja-JP/en-US or en-GB/zh-CN) with play/replay, 0.75×/1× speed and script show/hide (locked during a mock until review; replays counted). Vocab flashcards, lesson vocab/examples/dialogue and writing model answers have speaker buttons. **Settings > Voice check** shows per-language voice status with a test-play button and install guidance — voice data may need a one-time download in Android TTS settings, then it works fully offline. If a voice is missing the app says so and labels the script fallback honestly.
- **4-skill hub** per track (Listening / Speaking / Reading / Writing) with question counts and seen progress; tapping a skill opens practice filtered to that skill (same free-sample size) or the speaking/writing self-check.
- **Kanji/character practice**: recognition MCQ + reading reveal (from vocab).
- **Writing** (all 4 tracks: model answer + rubric self-check, timer, model-answer listening) and **Speaking** (all 4 tracks) (prompt + timer + **record your own voice and play it back** + rubric self-check; microphone permission is requested only on the Record tap and recordings stay on the device). These never claim a real band score or AI scoring; any level is the learner's own estimate.
- **Wrong-question book** with spaced-repetition review, **weak-topic analysis** from answer history, **study plan** with exam-date countdown and daily target.
- **Local-only progress**, backup/restore via file + copy/paste JSON text.
- **Burmese UI by default**, English toggle. **Dark mode follows system** (no manual toggle).
- **No internet permission** in the Android manifest (any build type) — the offline claim is true. The only sensitive permission is `RECORD_AUDIO` for speaking practice. Icons, not emoji, in the UI.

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

The repo ships **own-written content** (V1 2026-12-23, Pro expansion v0.3.0 2026-12-24): **363 lessons** (Korea 90, Japan 95, English 100, China 78 incl. HSK4 preview), **5,080 questions/prompts** (Korea 1,280, Japan 1,280, English 1,340, China 1,180 — every track has Listening, Speaking, Reading and Writing; speaking/writing are model-answer + rubric self-check, never AI-scored), **8,362 vocab/character entries**, and **75 mock sets**, all with Burmese explanations and checkpoint questions. Every question is original — never copied from textbooks or past papers. Content validators pass with 0 errors; native-speaker review is still owed before launch (see Known TODOs).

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
- **Real-device voice QA owed**: on-device TTS voices (ko/ja/zh/en), recording and playback must be verified on a real phone (voice download flow, Xiaomi/HyperOS TTS settings path, Windows/macOS voices) before claiming audio quality.
- Native-speaker/teacher review of all four languages + Burmese glosses is still owed before launch; template-generated question shapes repeat (prompts unique, answers validated). Mocks rotate from the practice pool, so questions can repeat across mocks (never inside one). English writing models are shorter than real tasks and say so.
- AtuThin lesson links are shown as copyable text (the app has no internet permission and no url-launcher dependency, so it cannot open a browser itself).
- Release signing keystores, store listings, and real-device QA are owner tasks.
