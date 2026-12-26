# Mm Lang Exam

**Korea EPS Basic + TOPIK 1–6 style + Japan JLPT N5–N1 & JFT-Basic style + English A1–C2 + IELTS/TOEIC/DET style + China HSK 3.0 (levels 1–6, 7–9) style** mock exams **and step-by-step lessons** for Myanmar learners — in one fully offline Flutter app (Android + Windows + macOS), with Burmese explanations on every question.

> မြန်မာအကျဉ်း: ဘာသာ ၄ ခု (ကိုရီးယား EPS Basic + TOPIK 1–6 ပုံစံ၊ ဂျပန် JLPT N5–N1 + JFT-Basic ပုံစံ၊ အင်္ဂလိပ် A1–C2 + IELTS/TOEIC ပုံစံ၊ တရုတ် HSK 1–6, 7–9 ပုံစံ) အတွက် mock စာမေးပွဲ + အဆင့်ဆင့် သင်ခန်းစာ app ဖြစ်သည်။ လုံးဝ Offline၊ account မလို၊ ကြော်ငြာ မပါ၊ မေးခွန်းတိုင်း မြန်မာရှင်းချက် ပါသည်။ Free core ထာဝရ အခမဲ့၊ Pro ဘာသာတစ်ခု 19,000 MMK / ၄ ဘာသာ bundle 49,000 MMK (lifetime တစ်ခါဝယ်)။

## Features

- **4-track picker home** → per-track dashboard with the real exam formats:
  - Korea: EPS Basic → TOPIK 6 ladder (EPS-TOPIK style mock 40Q / 50 min)
  - Japan: JLPT N5 → N1 ladder + JFT-Basic (N5 ~62Q, N4 ~80Q, JFT-Basic ~50Q)
  - English: A1 → C2 ladder + IELTS/TOEIC extras (IELTS / TOEIC / DET style mocks)
  - China HSK 3.0: HSK 1 → HSK 6, HSK 7–9 ladder (HSK 1 40Q, HSK 2 60Q, HSK 3 70Q)
- **Lessons** for all 4 languages (not exam-only): Track → Level ladder (Basic → Advanced, canonical order per track, per-level lesson count + progress) → numbered lessons under the level (no module headers); step-by-step reader (objectives, numbered sections, examples that fit the lesson, vocab table, dialogue, related topics, AtuThin link); end-of-lesson **checkpoint quiz** with instant feedback and Burmese explanations — 70% correct marks the lesson complete (an explicit complete/undo button also works). Completion is persisted locally and feeds the track dashboard, home counts and study plan (lessons done/total, next lesson, lessons/day target).
- **Mock exams** with timer, question palette, flag-for-review, submit confirmation, result by section/topic, and full review with Burmese explanations + AtuThin lesson links.
- **Practice by topic/chapter** with instant feedback.
- **Vocabulary flashcards** with spaced repetition (Again / Good / Easy).
- **Listening audio (on-device TTS)**: listening questions are spoken by the phone's built-in TTS engine (`flutter_tts`, ko-KR/ja-JP/en-US or en-GB/zh-CN) with play/replay, 0.75×/1× speed and script show/hide (locked during a mock until review; replays counted). Vocab flashcards, lesson vocab/examples/dialogue and writing model answers have speaker buttons. **Settings > Voice check** shows per-language voice status with a test-play button and install guidance — voice data may need a one-time download in Android TTS settings, then it works fully offline. If a voice is missing the app says so and labels the script fallback honestly.
- **4-skill hub** per track (Listening / Speaking / Reading / Writing): 150 skill lessons per skill grouped by level with per-skill progress, plus question counts/seen progress; tapping a skill opens its lesson list with practice / speaking-writing self-check actions.
- **Kanji/character practice**: recognition MCQ + reading reveal (from vocab).
- **Writing** (all 4 tracks: model answer + rubric self-check, timer, model-answer listening) and **Speaking** (all 4 tracks) (prompt + timer + **record your own voice and play it back** + rubric self-check; microphone permission is requested only on the Record tap and recordings stay on the device). These never claim a real band score or AI scoring; any level is the learner's own estimate.
- **Wrong-question book** with spaced-repetition review, **weak-topic analysis** from answer history, **study plan** with exam-date countdown and daily target.
- **Local-only progress**, backup/restore via file + copy/paste JSON text.
- **Burmese UI by default**, English toggle. **Dark mode follows system** (no manual toggle).
- **No internet permission** in the Android manifest (any build type) — the offline claim is true. The only sensitive permission is `RECORD_AUDIO` for speaking practice. Icons, not emoji, in the UI.

## Pricing

| Tier | Price | Includes |
|---|---|---|
| Free core | Free forever | Per track: first 30 basic-level main lessons + first 20 skill lessons per skill (80) + 1 mock + practice first 10 per skill & level + vocab 30 |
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
// Mock:    {id, track, title, format, level, durationMin,
//           sections:[{name, questionIds[]}]}
// English writing/speaking prompts: section "writing"/"speaking",
// options [], answerIndex -1, explanationMm = model + rubric.
// LessonPack: {packId, track, title, lessons:[]}
// Lesson: {id, track ("korea"|"japan"|"english"|"china"), unit, order,
//   title, titleMm, level, module?, skill?, skillOrder?, free?, objectivesMm:[],
//   sections:[{headingMm, bodyMm, examples:[{target, reading, meaningMm}]}],
//   vocab:[{word, reading, meaningMm}],
//   dialogue:[{speaker, target, reading, meaningMm}] (optional),
//   checkpoint:[{prompt, options:[4], answerIndex, explanationMm}],
//   lessonUrl, relatedTopics:[]}
```

Lesson gating (v0.4.0): **first 30 main lessons of the basic level** (EPS Basic / N5 / A1 / HSK 1) and **first 20 skill lessons per skill** are free; the rest need Pro for that track (or the bundle). `unit` is the level label; `module` is invisible metadata, never shown. Practice free sample: first 10 questions per skill-section per level. Real lesson packs integrate by replacing/adding files under `assets/content/lessons/` and listing them in the manifest — no code change. (Note: `assets/content/lessons/` is listed separately in `pubspec.yaml` because a Flutter asset directory entry does not recurse into subdirectories.)

The repo ships **own-written content** (v0.4.0): **4,053 lessons** (1,653 main/extras — Korea 450, Japan 405, English 408 incl. 48 IELTS/TOEIC extras, China 390 — plus 2,400 skill lessons, 150 per skill per track), **10,480 questions/prompts** (Korea 2,720, Japan 2,240, English 2,540, China 2,620 — every track has Listening, Speaking, Reading and Writing; speaking/writing are model-answer + rubric self-check, never AI-scored), **20,162 vocab/character entries**, and **119 mock sets**, all with Burmese explanations and 5-question checkpoints per lesson. Every question is original — never copied from textbooks or past papers. Native-speaker review is still owed before launch (see Known TODOs). Full outline: `../OUTLINE_FULL.md` in the workspace (generated from the four track outlines).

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

- **Licence**: real offline **Ed25519** verification, 1 device 1 key (`MMLANG-<TAG>-...`, `lib/src/licence.dart`); keys issued with the seller Admin app in `tools/admin_app/`. Old placeholder `MLE1-...` keys are invalid.
- **Real-device voice QA owed**: on-device TTS voices (ko/ja/zh/en), recording and playback must be verified on a real phone (voice download flow, Xiaomi/HyperOS TTS settings path, Windows/macOS voices) before claiming audio quality.
- Native-speaker/teacher review of all four languages + Burmese glosses is still owed before launch; template-generated question shapes repeat (prompts unique, answers validated). Mocks rotate from the practice pool, so questions can repeat across mocks (never inside one). English writing models are shorter than real tasks and say so.
- AtuThin lesson links are shown as copyable text (the app has no internet permission and no url-launcher dependency, so it cannot open a browser itself).
- Release signing keystores, store listings, and real-device QA are owner tasks.
