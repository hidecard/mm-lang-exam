/// Home (4-track picker), track dashboard, mock list, wrong book,
/// weak topics, study plan, licence, settings/backup, about.
library;

import "package:flutter/material.dart";
import "package:flutter/services.dart" show Clipboard, ClipboardData;

import "exam_screen.dart";
import "lesson_screens.dart";
import "logic.dart";
import "store.dart";
import "study_screens.dart";

IconData trackIcon(String id) => switch (id) {
      "korea" => Icons.factory,
      "japan" => Icons.precision_manufacturing,
      "english" => Icons.school,
      "china" => Icons.storefront,
      _ => Icons.language,
    };

class HomeScreen extends StatelessWidget {
  final AppState state;
  const HomeScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.appName),
        actions: [
          IconButton(
            icon: const Icon(Icons.workspace_premium),
            tooltip: s.licence,
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => LicenceScreen(state: state))),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: s.settings,
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => SettingsScreen(state: state))),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(s.chooseTrack, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(s.offlineNote),
          if (state.streak > 0)
            Text(s.t("ဆက်တိုက် ကျက်ရက်: ${state.streak}",
                "Study streak: ${state.streak} day(s)")),
          if (state.loadError != null)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: const Icon(Icons.error_outline),
                title: Text(s.t("Content ဖွင့်မရပါ", "Content failed to load")),
                subtitle: Text(state.loadError!),
              ),
            ),
          const SizedBox(height: 12),
          for (final t in kTracks)
            Card(
              child: ListTile(
                leading: CircleAvatar(child: Icon(trackIcon(t.id))),
                title: Text(s.mm ? "${t.nameMm} · ${t.nameEn}" : t.nameEn),
                subtitle: Text(
                    "${s.mm ? t.examMm : t.examEn}\n"
                    "${state.questionsFor(t.id).length} ${s.questions} · "
                    "${state.mocksFor(t.id).length} mock · "
                    "${state.vocabFor(t.id).length} vocab · "
                    "${s.lessons} ${state.lessonProgressFor(t.id).done}/"
                    "${state.lessonProgressFor(t.id).total}"
                    "${state.unlocked(t.id) ? " · Pro" : " · ${s.free}"}"),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => TrackScreen(state: state, track: t.id))),
              ),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => AboutScreen(state: state))),
            icon: const Icon(Icons.info_outline),
            label: Text(s.about),
          ),
          const SizedBox(height: 12),
          Text(s.disclaimer, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

class TrackScreen extends StatelessWidget {
  final AppState state;
  final String track;
  const TrackScreen({super.key, required this.state, required this.track});

  void _push(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final info = trackInfo(track);
    final examDate = state.examDates[track];
    final lessonProgress = state.lessonProgressFor(track);
    final tiles = <(IconData, String, String, VoidCallback)>[
      (
        Icons.menu_book_outlined,
        s.lessons,
        s.t(
            "အဆင့်ဆင့် သင်ယူရန် · ပြီးပြီး ${lessonProgress.done}/${lessonProgress.total} (${lessonProgress.percent}%)",
            "Learn step by step · done ${lessonProgress.done}/${lessonProgress.total} (${lessonProgress.percent}%)"),
        () => _push(
            context,
            LessonListScreen(
              state: state,
              track: track,
              onOpenLicence: () =>
                  _push(context, LicenceScreen(state: state)),
            )),
      ),
      (
        Icons.assignment,
        s.mock,
        info.formats
            .map((f) => "${f.name}: ${f.questions}Q/${f.minutes}${s.minutes}")
            .join(" · "),
        () => _push(context, MockListScreen(state: state, track: track)),
      ),
      (
        Icons.fitness_center,
        s.practice,
        s.t("အကြောင်းအရာ / အခန်းလိုက် · ချက်ချင်း အဖြေပြ",
            "By topic/chapter · instant feedback"),
        () => _push(context, PracticeScreen(state: state, track: track)),
      ),
      (
        Icons.style,
        s.vocab,
        "${s.due}: ${state.dueVocabCount(track)}",
        () => _push(context, VocabScreen(state: state, track: track)),
      ),
      (
        Icons.translate,
        s.characters,
        s.t("မှတ်မိမှု + အသံထွက်", "Recognition + reading"),
        () => _push(context, CharacterScreen(state: state, track: track)),
      ),
      if (track == "english") ...[
        (
          Icons.edit_note,
          s.writing,
          s.t("Model + rubric · band score အစစ် မပေးပါ",
              "Model + rubric · no real band score"),
          () => _push(
              context,
              WritingSpeakingScreen(
                  state: state, track: track, speaking: false)),
        ),
        (
          Icons.record_voice_over,
          s.speaking,
          s.t("Prompt + timer + self-check", "Prompt + timer + self-check"),
          () => _push(
              context,
              WritingSpeakingScreen(
                  state: state, track: track, speaking: true)),
        ),
      ],
      (
        Icons.bookmark,
        s.wrongBook,
        "${state.wrongFor(track).length} ${s.questions}",
        () => _push(context, WrongBookScreen(state: state, track: track)),
      ),
      (
        Icons.analytics,
        s.weak,
        s.t("အဖြေမှတ်တမ်းမှ တွက်သည်", "From your answer history"),
        () => _push(context, WeakScreen(state: state, track: track)),
      ),
      (
        Icons.calendar_month,
        s.plan,
        examDate == null
            ? s.t("ဖြေရက် သတ်မှတ်ရန်", "Set your exam date")
            : s.t("ဖြေရန် ${daysUntil(examDate, DateTime.now())} ရက် ကျန်",
                "${daysUntil(examDate, DateTime.now())} day(s) to exam"),
        () => _push(context, PlanScreen(state: state, track: track)),
      ),
      (
        Icons.workspace_premium,
        s.licence,
        state.unlocked(track)
            ? s.t("Pro ဖွင့်ပြီး", "Pro unlocked")
            : "19,000 MMK / track · 49,000 MMK bundle",
        () => _push(context, LicenceScreen(state: state)),
      ),
    ];
    return Scaffold(
      appBar: AppBar(
          title: Text(s.mm ? "${info.nameMm} · ${info.nameEn}" : info.nameEn)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(s.mm ? info.examMm : info.examEn,
              style: Theme.of(context).textTheme.titleMedium),
          for (final f in info.formats)
            ListTile(
              dense: true,
              leading: const Icon(Icons.description_outlined),
              title: Text("${f.name} — ${f.questions} ${s.questions} / "
                  "${f.minutes} ${s.minutes}"),
              subtitle: Text(s.mm ? f.noteMm : f.noteEn),
            ),
          SelectableText("${s.lesson}: ${info.lessonUrl}"),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.school_outlined),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "${s.lessonsDone}: ${lessonProgress.done} / "
                          "${lessonProgress.total} (${lessonProgress.percent}%)",
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(value: lessonProgress.fraction),
                  if (state.nextLessonFor(track) != null) ...[
                    const SizedBox(height: 8),
                    Text(s.t(
                        "နောက်သင်ခန်းစာ: ${state.nextLessonFor(track)!.displayTitle(true)}",
                        "Next lesson: ${state.nextLessonFor(track)!.displayTitle(false)}")),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final tile in tiles)
            Card(
              child: ListTile(
                leading: Icon(tile.$1),
                title: Text(tile.$2),
                subtitle: Text(tile.$3),
                trailing: const Icon(Icons.chevron_right),
                onTap: tile.$4,
              ),
            ),
        ],
      ),
    );
  }
}

class MockListScreen extends StatelessWidget {
  final AppState state;
  final String track;
  const MockListScreen({super.key, required this.state, required this.track});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final mocks = state.mocksFor(track);
    return Scaffold(
      appBar: AppBar(title: Text(s.mock)),
      body: mocks.isEmpty
          ? Center(child: Text(s.noContent))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (var i = 0; i < mocks.length; i++)
                  Builder(builder: (context) {
                    final mock = mocks[i];
                    final open = canOpenMock(i, state.licence, track);
                    final best = state.bestFraction(mock.id);
                    return Card(
                      child: ListTile(
                        leading: Icon(open ? Icons.assignment : Icons.lock),
                        title: Text(mock.title),
                        subtitle: Text(
                            "${mock.format} · ${mock.questionCount} ${s.questions} · "
                            "${mock.durationMin} ${s.minutes} · "
                            "${mockIsFree(i) ? s.free : s.pro}"
                            "${best == null ? "" : " · ${s.t("အကောင်းဆုံး", "best")} ${(best * 100).round()}% (estimate)"}"),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          if (!open) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(s.lockedPro)));
                            Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        LicenceScreen(state: state)));
                            return;
                          }
                          Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      ExamScreen(state: state, mock: mock)));
                        },
                      ),
                    );
                  }),
                const SizedBox(height: 8),
                Text(s.disclaimer,
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
    );
  }
}

class WrongBookScreen extends StatelessWidget {
  final AppState state;
  final String track;
  const WrongBookScreen({super.key, required this.state, required this.track});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final entries = state.wrongFor(track);
    final questions = [
      for (final e in entries)
        if (state.questionById(e.questionId) != null)
          state.questionById(e.questionId)!,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(s.wrongBook)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (questions.isEmpty)
            Center(
                child: Text(s.t("မှားခဲ့သော မေးခွန်း မရှိသေးပါ",
                    "No wrong questions yet")))
          else ...[
            FilledButton.icon(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => PracticeScreen(
                            state: state,
                            track: track,
                            fixedQuestions: questions,
                            wrongReview: true,
                          ))),
              icon: const Icon(Icons.replay),
              label: Text(s.t("ပြန်လေ့ကျင့်ရန် (spaced repetition)",
                  "Review (spaced repetition)")),
            ),
            const SizedBox(height: 12),
            for (final e in entries)
              if (state.questionById(e.questionId) != null)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.bookmark),
                    title: Text(state.questionById(e.questionId)!.prompt,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text(
                        "${s.t("မှားခဲ့သည်", "wrong")} ${e.wrongCount} · "
                        "${s.t("နောက်ပြန်လုပ်ရန်", "next review")} ${dayKey(e.srs.due)}"),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

class WeakScreen extends StatelessWidget {
  final AppState state;
  final String track;
  const WeakScreen({super.key, required this.state, required this.track});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final log = state.answerLog
        .where((e) => e.isNotEmpty && e[0] == track)
        .map((e) => [e.length > 1 ? e[1] : "-", e.length > 2 ? e[2] : false]);
    final stats = weakTopics(log);
    return Scaffold(
      appBar: AppBar(title: Text(s.weak)),
      body: stats.isEmpty
          ? Center(
              child: Text(s.t("အဖြေမှတ်တမ်း မရှိသေးပါ — practice/mock အရင် လုပ်ပါ",
                  "No answer history yet — do practice/mocks first")))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final st in stats)
                  Card(
                    child: ListTile(
                      leading: Icon(st.accuracy < 0.5
                          ? Icons.trending_down
                          : Icons.trending_up),
                      title: Text(st.topic),
                      subtitle: LinearProgressIndicator(value: st.accuracy),
                      trailing:
                          Text("${st.correct}/${st.total} · "
                              "${(st.accuracy * 100).round()}%"),
                    ),
                  ),
              ],
            ),
    );
  }
}

class PlanScreen extends StatelessWidget {
  final AppState state;
  final String track;
  const PlanScreen({super.key, required this.state, required this.track});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final date = state.examDates[track];
    final total = state.questionsFor(track).where((q) => q.isMcq).length;
    final seen = state
        .questionsFor(track)
        .where((q) => state.seenQuestions.contains(q.id))
        .length;
    final remaining = total - seen;
    final lessonProgress = state.lessonProgressFor(track);
    final days = date == null ? null : daysUntil(date, DateTime.now());
    return Scaffold(
      appBar: AppBar(title: Text(s.plan)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.event),
              title: Text(date == null
                  ? s.t("ဖြေရက် မသတ်မှတ်ရသေးပါ", "Exam date not set")
                  : "${dayKey(date)} · ${s.t("ကျန်", "in")} $days ${s.t("ရက်", "day(s)")}"),
              trailing: FilledButton(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: date ?? DateTime.now().add(const Duration(days: 30)),
                    firstDate: DateTime.now().subtract(const Duration(days: 1)),
                    lastDate: DateTime.now().add(const Duration(days: 730)),
                  );
                  if (picked != null) state.setExamDate(track, picked);
                },
                child: Text(s.t("ရွေးရန်", "Pick")),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ListTile(
            leading: const Icon(Icons.check_circle_outline),
            title: Text(s.t("လေ့ကျင့်ပြီး $seen / $total မေးခွန်း",
                "Practised $seen / $total questions")),
          ),
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: Text(s.t(
                "${s.lessonsDone} ${lessonProgress.done} / ${lessonProgress.total} (${lessonProgress.percent}%)",
                "Lessons done ${lessonProgress.done} / ${lessonProgress.total} (${lessonProgress.percent}%)")),
            subtitle:
                LinearProgressIndicator(value: lessonProgress.fraction),
          ),
          if (state.nextLessonFor(track) != null)
            ListTile(
              leading: const Icon(Icons.arrow_forward),
              title: Text(s.t(
                  "နောက်သင်ခန်းစာ: ${state.nextLessonFor(track)!.displayTitle(true)}",
                  "Next lesson: ${state.nextLessonFor(track)!.displayTitle(false)}")),
            ),
          ListTile(
            leading: const Icon(Icons.style),
            title: Text("${s.due} vocab: ${state.dueVocabCount(track)}"),
          ),
          ListTile(
            leading: const Icon(Icons.bookmark),
            title: Text("${s.wrongBook}: ${state.wrongFor(track).length}"),
          ),
          if (days != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.flag),
                title: Text(s.t(
                    "တစ်ရက် မေးခွန်း ${dailyTarget(remaining, days)} ခု လေ့ကျင့်ပါ (ကျန် $remaining)",
                    "Practise ${dailyTarget(remaining, days)} questions/day ($remaining left)")),
              ),
            ),
          if (days != null && lessonProgress.remaining > 0)
            Card(
              child: ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(s.t(
                    "တစ်ရက် သင်ခန်းစာ ${dailyTarget(lessonProgress.remaining, days)} ခု သင်ယူပါ (ကျန် ${lessonProgress.remaining})",
                    "Study ${dailyTarget(lessonProgress.remaining, days)} lesson(s)/day (${lessonProgress.remaining} left)")),
              ),
            ),
          const SizedBox(height: 8),
          Text(s.t(
              "အစီအစဉ်သည် လမ်းညွှန်သာဖြစ်သည် — အောင်ရန် အာမခံချက် မဟုတ်ပါ။",
              "This plan is guidance only, not a pass guarantee.")),
        ],
      ),
    );
  }
}

class LicenceScreen extends StatefulWidget {
  final AppState state;
  const LicenceScreen({super.key, required this.state});

  @override
  State<LicenceScreen> createState() => _LicenceScreenState();
}

class _LicenceScreenState extends State<LicenceScreen> {
  final _controller = TextEditingController();
  String? _message;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.licence)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.t("Free core — ထာဝရ အခမဲ့", "Free core — free forever"),
                      style: Theme.of(context).textTheme.titleMedium),
                  Text(s.t(
                      "ဘာသာတိုင်း ပထမ unit သင်ခန်းစာအားလုံး + mock ၁ စုံ + practice $kFreePracticePerTrack + vocab $kFreeVocabPerTrack",
                      "Per track: all first-unit lessons + 1 mock + $kFreePracticePerTrack practice + $kFreeVocabPerTrack vocab")),
                  const Divider(),
                  Text("Pro — 19,000 MMK / track (lifetime)",
                      style: Theme.of(context).textTheme.titleMedium),
                  Text(s.t("ရွေးထားသော ဘာသာ အားလုံး ဖွင့်သည်",
                      "Unlocks everything in one track")),
                  const SizedBox(height: 8),
                  Text("Pro Bundle — 49,000 MMK (lifetime)",
                      style: Theme.of(context).textTheme.titleMedium),
                  Text(s.t("ဘာသာ ၄ ခုလုံး ဖွင့်သည်", "Unlocks all 4 tracks")),
                  const Divider(),
                  Text(s.t(
                      "လက်ရှိ: ${widget.state.licence.name}",
                      "Current: ${widget.state.licence.name}")),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: s.t("Licence key ထည့်ပါ", "Enter licence key"),
              hintText: "MLE1-BUNDLE-XXXX-XXXX",
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () {
              final ok = widget.state.applyLicenceKey(_controller.text);
              setState(() => _message = ok
                  ? s.t("Pro ဖွင့်ပြီးပါပြီ", "Pro unlocked")
                  : s.t("Key မမှန်ပါ", "Invalid key"));
            },
            icon: const Icon(Icons.key),
            label: Text(s.t("ဖွင့်ရန်", "Activate")),
          ),
          if (_message != null) ...[
            const SizedBox(height: 8),
            Text(_message!),
          ],
          const SizedBox(height: 12),
          Text(s.t(
              "Licence စစ်ဆေးမှုသည် offline ဖြစ်သည် (internet မလို)။",
              "Licence checking is offline (no internet needed).")),
        ],
      ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  final AppState state;
  const SettingsScreen({super.key, required this.state});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _restore = TextEditingController();
  String? _message;

  @override
  void dispose() {
    _restore.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            title: Text(s.t("မြန်မာ UI", "Myanmar UI")),
            subtitle: Text(s.t("ပိတ်လျှင် English UI", "Off = English UI")),
            value: widget.state.langMm,
            onChanged: widget.state.setLangMm,
          ),
          ListTile(
            leading: const Icon(Icons.dark_mode_outlined),
            title: Text(s.t("Dark mode", "Dark mode")),
            subtitle: Text(s.t("ဖုန်း system အတိုင်း လိုက်သည် (manual toggle မပါ)",
                "Follows system (no manual toggle)")),
          ),
          const Divider(),
          Text(s.t("Backup / Restore", "Backup / Restore"),
              style: Theme.of(context).textTheme.titleMedium),
          Text(s.t(
              "Progress အားလုံး ဖုန်းထဲမှာသာ ရှိသည်။ Backup file/text ကို သိမ်းထားပါ။",
              "All progress stays on this device. Keep your backup file/text safe.")),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            FilledButton.icon(
              onPressed: () async {
                final path = await widget.state.exportBackup();
                if (!mounted) return;
                setState(() => _message =
                    s.t("Backup သိမ်းပြီး: $path", "Backup saved: $path"));
              },
              icon: const Icon(Icons.save),
              label: Text(s.t("Backup file သိမ်းရန်", "Save backup file")),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(
                    ClipboardData(text: widget.state.exportBackupText()));
                if (!mounted) return;
                setState(() =>
                    _message = s.t("Backup text ကူးပြီး", "Backup text copied"));
              },
              icon: const Icon(Icons.copy),
              label: Text(s.t("Backup text ကူးရန်", "Copy backup text")),
            ),
          ]),
          const SizedBox(height: 12),
          TextField(
            controller: _restore,
            maxLines: 5,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              labelText: s.t("Restore: backup text ထည့်ပါ",
                  "Restore: paste backup text"),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () {
              final ok = widget.state.importBackupText(_restore.text);
              setState(() => _message = ok
                  ? s.t("Restore ပြီးပါပြီ", "Restored")
                  : s.t("Backup text မမှန်ပါ", "Invalid backup text"));
            },
            icon: const Icon(Icons.restore),
            label: Text(s.t("Restore လုပ်ရန်", "Restore")),
          ),
          if (_message != null) ...[
            const SizedBox(height: 8),
            SelectableText(_message!),
          ],
        ],
      ),
    );
  }
}

class AboutScreen extends StatelessWidget {
  final AppState state;
  const AboutScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.about)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text("Mm Lang Exam 1.0.0",
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(s.offlineNote),
          const SizedBox(height: 12),
          Text(s.disclaimer),
          const SizedBox(height: 12),
          Text(s.t(
              "Listening: အသံဖိုင် မပါသေးသော မေးခွန်းများတွင် script ဖတ်၍ လေ့ကျင့်ရမည်ဟု ရှင်းရှင်း ဖော်ပြထားသည် — listening အစစ်ဟု မပြောပါ။ Writing/Speaking သည် model + rubric self-check သာဖြစ်ပြီး band score အစစ် မပေးပါ။",
              "Listening: questions without audio clearly say to read the script — they are not claimed as real listening. Writing/Speaking are model + rubric self-check only, with no real band score.")),
          const SizedBox(height: 12),
          const SelectableText("AtuThin: https://www.atuthin.com/"),
        ],
      ),
    );
  }
}
