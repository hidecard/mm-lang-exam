/// Home dashboard, More tab, track dashboard, mock list, wrong book,
/// weak topics, study plan, licence, settings/backup, about.
///
/// Locked-content behaviour is consistent everywhere: tapping locked
/// content opens the Licence screen (Pro chip is shown before the tap).
library;

import "package:flutter/material.dart";
import "package:flutter/services.dart" show Clipboard, ClipboardData;

import "design.dart";
import "exam_screen.dart";
import "lesson_screens.dart";
import "logic.dart";
import "models.dart";
import "shell.dart" show TrackSwitcher;
import "skill_hub.dart";
import "voice_settings.dart";
import "store.dart";
import "study_screens.dart";

IconData trackIcon(String id) => switch (id) {
  "korea" => Icons.engineering_outlined,
  "japan" => Icons.precision_manufacturing_outlined,
  "english" => Icons.school_outlined,
  "china" => Icons.storefront_outlined,
  _ => Icons.language,
};

String _levelLabel(String id) => switch (id) {
  "korea" => "EPS Basic → TOPIK 6",
  "japan" => "JLPT N5 → N1 · JFT-Basic",
  "english" => "A1 → C2 · IELTS/TOEIC",
  "china" => "HSK 1 → HSK 7-9",
  _ => "",
};

void _push(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

void _openLicence(BuildContext context, AppState state) =>
    _push(context, LicenceScreen(state: state));

// --- Home dashboard ---------------------------------------------------------

class HomeScreen extends StatelessWidget {
  final AppState state;
  const HomeScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final track = state.selectedTrack;
    return TrackScope(
      track: track,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final desktop = constraints.maxWidth >= 900;
          final header = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                s.chooseTrack,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                s.offlineNote,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 14),
              TrackSwitcher(state: state),
            ],
          );
          final mainColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ContinueCard(state: state),
              const SizedBox(height: 14),
              _StatGrid(state: state, columns: desktop ? 2 : 2),
            ],
          );
          final sideColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _WeekCard(state: state),
              const SizedBox(height: 14),
              _ReadinessCard(state: state),
            ],
          );
          return PageScroll(
            maxWidth: 1100,
            children: [
              header,
              const SizedBox(height: 16),
              if (desktop)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: mainColumn),
                    const SizedBox(width: 16),
                    Expanded(flex: 2, child: sideColumn),
                  ],
                )
              else ...[
                mainColumn,
                const SizedBox(height: 14),
                sideColumn,
              ],
              SectionHeader(title: s.chooseTrack, icon: Icons.language),
              _TrackGrid(state: state),
              const SizedBox(height: 18),
              if (state.loadError != null) ...[
                MessageBanner(
                  icon: Icons.error_outline,
                  isError: true,
                  text: s.t(
                    "Content အချို့ ဖွင့်မရပါ — app ကို ပြန်ဖွင့်ကြည့်ပါ",
                    "Some content failed to load — please restart the app",
                  ),
                ),
                const SizedBox(height: 12),
              ],
              OutlinedButton.icon(
                onPressed: () => _push(context, AboutScreen(state: state)),
                icon: const Icon(Icons.info_outline),
                label: Text(s.about),
              ),
              const SizedBox(height: 12),
              Text(
                s.disclaimerShort,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
            ],
          );
        },
      ),
    );
  }
}

class _ContinueCard extends StatelessWidget {
  final AppState state;
  const _ContinueCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final track = state.selectedTrack;
    final info = trackInfo(track);
    final palette = context.paletteFor(track);
    final progress = state.lessonProgressFor(track);
    final next = state.nextLessonFor(track);
    final lessons = state.lessonsFor(track);
    final nextOpen =
        next == null || canOpenLesson(next, lessons, state.licence);

    final String title;
    final String subtitle;
    final IconData buttonIcon;
    final String buttonLabel;
    final VoidCallback onPressed;
    if (next != null) {
      title = next.displayTitle(s.mm);
      subtitle = [
        if (next.unit.isNotEmpty) next.unit,
        "${s.lessonsDone} ${progress.done} / ${progress.total}",
      ].join(" · ");
      buttonIcon = nextOpen ? Icons.play_arrow : Icons.lock_outline;
      buttonLabel = nextOpen ? s.continueLearning : s.pro;
      onPressed = () {
        if (!nextOpen) {
          _openLicence(context, state);
          return;
        }
        _push(
          context,
          LessonReaderScreen(
            state: state,
            lesson: next,
            onOpenLicence: () => _openLicence(context, state),
          ),
        );
      };
    } else if (progress.total > 0) {
      title = s.allLessonsDone;
      subtitle = s.t(
        "Mock စာမေးပွဲဖြင့် အဆင့် စစ်ကြည့်ပါ",
        "Check your level with a mock exam",
      );
      buttonIcon = Icons.assignment_outlined;
      buttonLabel = s.mock;
      onPressed = () =>
          _push(context, MockListScreen(state: state, track: track));
    } else {
      title = s.practice;
      subtitle = s.t(
        "မေးခွန်းများ လေ့ကျင့်ပြီး စတင်ပါ",
        "Start by practising questions",
      );
      buttonIcon = Icons.fitness_center_outlined;
      buttonLabel = s.start;
      onPressed = () => _push(
        context,
        PracticeScreen(
          state: state,
          track: track,
          onOpenLicence: () => _openLicence(context, state),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: palette.container,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.identity.withValues(alpha: 0.35)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(trackIcon(track), color: palette.identity, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "${s.continueLearning} · ${s.mm ? info.nameMm : info.nameEn}",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                      color: palette.onContainer,
                    ),
                  ),
                ),
                if (progress.total > 0)
                  ProgressRing(
                    fraction: progress.fraction,
                    size: 48,
                    color: palette.identity,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                height: 1.45,
                color: palette.onContainer,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(height: 1.55, color: palette.onContainer),
            ),
            if (progress.total > 0) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress.fraction,
                  minHeight: 8,
                  color: palette.identity,
                  backgroundColor: palette.identity.withValues(alpha: 0.18),
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: onPressed,
              icon: Icon(buttonIcon),
              label: Text(buttonLabel),
              style: FilledButton.styleFrom(
                backgroundColor: palette.identity,
                foregroundColor: palette.onIdentity,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  final AppState state;
  final int columns;
  const _StatGrid({required this.state, required this.columns});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final track = state.selectedTrack;
    final due = state.dueVocabCount(track);
    final wrong = state.wrongFor(track).length;
    final tiles = <Widget>[
      StatTile(
        icon: Icons.local_fire_department_outlined,
        value: state.streak > 0 ? "${state.streak}" : "0",
        label: state.streak > 0
            ? "${s.streak} (${s.streakDays})"
            : "${s.streak} · ${s.startStreak}",
        color: context.semantic.warning,
      ),
      StatTile(
        icon: Icons.flag_outlined,
        value: "${state.todayActivity} / ${state.dailyGoal}",
        label: state.todayActivity >= state.dailyGoal
            ? s.goalDone
            : "${s.dailyGoal} (${s.dailyGoalUnit})",
        onTap: () => _editDailyGoal(context, state),
      ),
      StatTile(
        icon: Icons.style_outlined,
        value: "$due",
        label: due == 0
            ? "${s.vocab} · ${s.allCaughtUp}"
            : "${s.due} · ${s.vocab}",
        onTap: () => _push(
          context,
          VocabScreen(
            state: state,
            track: track,
            onOpenLicence: () => _openLicence(context, state),
          ),
        ),
      ),
      StatTile(
        icon: Icons.bookmark_outline,
        value: "$wrong",
        label: wrong == 0 ? "${s.wrongBook} · ${s.allCaughtUp}" : s.wrongBook,
        color: context.semantic.wrong,
        onTap: () =>
            _push(context, WrongBookScreen(state: state, track: track)),
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 560 ? 4 : 2;
        final w = (c.maxWidth - (cols - 1) * 12) / cols;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      },
    );
  }
}

Future<void> _editDailyGoal(BuildContext context, AppState state) async {
  final s = state.s;
  final picked = await showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.dailyGoal),
      content: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final g in [5, 10, 20, 30, 50])
            ChoiceChip(
              label: Text("$g"),
              selected: state.dailyGoal == g,
              onSelected: (_) => Navigator.pop(ctx, g),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.cancel)),
      ],
    ),
  );
  if (picked != null) state.setDailyGoal(picked);
}

class _WeekCard extends StatelessWidget {
  final AppState state;
  const _WeekCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final week = state.weekActivity;
    final palette = context.trackPalette;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.calendar_month_outlined,
                  size: 20,
                  color: palette.identity,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.thisWeek,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  "${week.where((d) => d).length} / 7",
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < 7; i++)
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: week[i]
                          ? palette.identity
                          : scheme.surfaceContainer,
                      border: i == 6
                          ? Border.all(color: palette.identity, width: 2)
                          : null,
                    ),
                    child: Icon(
                      week[i] ? Icons.check : Icons.remove,
                      size: 17,
                      color: week[i]
                          ? palette.onIdentity
                          : scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              state.streak > 0
                  ? s.t(
                      "ဆက်တိုက် ${state.streak} ရက် ကျက်နေသည်",
                      "${state.streak}-day streak",
                    )
                  : s.startStreak,
              style: TextStyle(height: 1.55, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReadinessCard extends StatelessWidget {
  final AppState state;
  const _ReadinessCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final track = state.selectedTrack;
    final attempts = state.attempts.where((a) => a.track == track).toList();
    final examDate = state.examDates[track];
    final days = examDate == null ? null : daysUntil(examDate, DateTime.now());
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _push(context, PlanScreen(state: state, track: track)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.insights_outlined,
                    size: 20,
                    color: context.trackPalette.identity,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.plan,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 10),
              if (attempts.isEmpty)
                Text(
                  s.t(
                    "Mock မဖြေရသေးပါ — ပထမ mock ဖြေပြီး အဆင့် စစ်ပါ",
                    "No mock yet — take your first mock to gauge your level",
                  ),
                  style: TextStyle(
                    height: 1.55,
                    color: scheme.onSurfaceVariant,
                  ),
                )
              else
                Text(
                  s.t(
                    "နောက်ဆုံး mock: ${(attempts.last.fraction * 100).round()}% (ခန့်မှန်း) · ${attempts.length} ${s.attempts}",
                    "Last mock: ${(attempts.last.fraction * 100).round()}% (estimate) · ${attempts.length} ${s.attempts}",
                  ),
                  style: const TextStyle(
                    height: 1.55,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              const SizedBox(height: 6),
              Text(
                days == null
                    ? s.t(
                        "ဖြေရက် သတ်မှတ်ရန် နှိပ်ပါ",
                        "Tap to set your exam date",
                      )
                    : days < 0
                    ? s.examPassed
                    : "${s.examDate}: ${dayKey(examDate!)} · $days ${s.daysLeft}",
                style: TextStyle(height: 1.55, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackGrid extends StatelessWidget {
  final AppState state;
  const _TrackGrid({required this.state});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 840 ? 2 : 1;
        final w = (c.maxWidth - (cols - 1) * 14) / cols;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: [
            for (final t in kTracks)
              SizedBox(
                width: w,
                child: _TrackCard(state: state, info: t),
              ),
          ],
        );
      },
    );
  }
}

class _TrackCard extends StatelessWidget {
  final AppState state;
  final TrackInfo info;
  const _TrackCard({required this.state, required this.info});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final palette = context.paletteFor(info.id);
    final progress = state.lessonProgressFor(info.id);
    final selected = state.selectedTrack == info.id;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? palette.identity : scheme.outlineVariant,
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          state.setSelectedTrack(info.id);
          _push(context, TrackScreen(state: state, track: info.id));
        },
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 7,
                decoration: BoxDecoration(
                  color: palette.identity,
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(16),
                  ),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: palette.container,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              trackIcon(info.id),
                              color: palette.identity,
                              size: 25,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.mm
                                      ? "${info.nameMm} · ${info.nameEn}"
                                      : info.nameEn,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                Text(
                                  "${s.mm ? info.examMm : info.examEn} · ${_levelLabel(info.id)}",
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.5,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (selected)
                            Icon(
                              Icons.check_circle,
                              color: palette.identity,
                              size: 22,
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          MetaTag(
                            icon: Icons.menu_book_outlined,
                            label:
                                "${s.lessons} ${progress.done}/${progress.total}",
                          ),
                          MetaTag(
                            icon: Icons.quiz_outlined,
                            label:
                                "${state.questionsFor(info.id).length} ${s.questions}",
                          ),
                          MetaTag(
                            icon: Icons.assignment_outlined,
                            label: "${state.mocksFor(info.id).length} mock",
                          ),
                          MetaTag(
                            icon: Icons.style_outlined,
                            label: "${state.vocabFor(info.id).length} vocab",
                          ),
                          TierChip(pro: !state.unlocked(info.id), s: s),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: progress.fraction,
                                minHeight: 7,
                                color: palette.identity,
                                backgroundColor: palette.identity.withValues(
                                  alpha: 0.16,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            "${progress.percent}%",
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const Icon(Icons.chevron_right, size: 20),
                        ],
                      ),
                    ],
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

// --- Feature groups shared by Track screen and More tab --------------------

typedef _Feature = (IconData, String, String, VoidCallback);

List<(String, IconData, List<_Feature>)> _featureGroups(
  BuildContext context,
  AppState state,
  String track,
) {
  final s = state.s;
  final info = trackInfo(track);
  final progress = state.lessonProgressFor(track);
  final examDate = state.examDates[track];
  void go(Widget page) => _push(context, page);
  return [
    (
      s.learnGroup,
      Icons.menu_book_outlined,
      [
        (
          Icons.menu_book_outlined,
          s.lessons,
          s.t(
            "အဆင့်ဆင့် သင်ယူရန် · ပြီးပြီး ${progress.done}/${progress.total} (${progress.percent}%)",
            "Learn step by step · done ${progress.done}/${progress.total} (${progress.percent}%)",
          ),
          () => go(
            LessonListScreen(
              state: state,
              track: track,
              onOpenLicence: () => _openLicence(context, state),
            ),
          ),
        ),
        (
          Icons.style_outlined,
          s.vocab,
          "${s.due}: ${state.dueVocabCount(track)}",
          () => go(
            VocabScreen(
              state: state,
              track: track,
              onOpenLicence: () => _openLicence(context, state),
            ),
          ),
        ),
        (
          Icons.translate_outlined,
          s.characters,
          s.t("မှတ်မိမှု + အသံထွက်", "Recognition + reading"),
          () => go(CharacterScreen(state: state, track: track)),
        ),
      ],
    ),
    (
      s.testGroup,
      Icons.assignment_outlined,
      [
        (
          Icons.assignment_outlined,
          s.mock,
          info.formats
              .map((f) => "${f.name}: ${f.questions}Q/${f.minutes}${s.minutes}")
              .join(" · "),
          () => go(MockListScreen(state: state, track: track)),
        ),
        (
          Icons.fitness_center_outlined,
          s.practice,
          s.t(
            "အကြောင်းအရာ / အခန်းလိုက် · ချက်ချင်း အဖြေပြ",
            "By topic/chapter · instant feedback",
          ),
          () => go(
            PracticeScreen(
              state: state,
              track: track,
              onOpenLicence: () => _openLicence(context, state),
            ),
          ),
        ),
        if (track == "english") ...[
          (
            Icons.edit_note_outlined,
            s.writing,
            s.t(
              "Model + rubric · band score အစစ် မပေးပါ",
              "Model + rubric · no real band score",
            ),
            () => go(
              WritingSpeakingScreen(
                state: state,
                track: track,
                speaking: false,
                onOpenLicence: () => _openLicence(context, state),
              ),
            ),
          ),
          (
            Icons.record_voice_over_outlined,
            s.speaking,
            s.t("Prompt + timer + self-check", "Prompt + timer + self-check"),
            () => go(
              WritingSpeakingScreen(
                state: state,
                track: track,
                speaking: true,
                onOpenLicence: () => _openLicence(context, state),
              ),
            ),
          ),
        ],
      ],
    ),
    (
      s.reviewGroup,
      Icons.bookmark_outline,
      [
        (
          Icons.bookmark_outline,
          s.wrongBook,
          "${state.wrongFor(track).length} ${s.questions}",
          () => go(WrongBookScreen(state: state, track: track)),
        ),
        (
          Icons.analytics_outlined,
          s.weak,
          s.t("အဖြေမှတ်တမ်းမှ တွက်သည်", "From your answer history"),
          () => go(WeakScreen(state: state, track: track)),
        ),
      ],
    ),
    (
      s.planGroup,
      Icons.calendar_month_outlined,
      [
        (
          Icons.calendar_month_outlined,
          s.plan,
          examDate == null
              ? s.t("ဖြေရက် သတ်မှတ်ရန်", "Set your exam date")
              : s.t(
                  "ဖြေရန် ${daysUntil(examDate, DateTime.now())} ရက် ကျန်",
                  "${daysUntil(examDate, DateTime.now())} day(s) to exam",
                ),
          () => go(PlanScreen(state: state, track: track)),
        ),
        (
          Icons.workspace_premium_outlined,
          s.licence,
          state.unlocked(track)
              ? s.t("Pro ဖွင့်ပြီး", "Pro unlocked")
              : "${fmtMmk(kPricePerTrackMmk)} / track · ${fmtMmk(kPriceBundleMmk)} bundle",
          () => _openLicence(context, state),
        ),
      ],
    ),
  ];
}

class _FeatureTile extends StatelessWidget {
  final _Feature feature;
  const _FeatureTile({required this.feature});

  @override
  Widget build(BuildContext context) {
    final palette = context.trackPalette;
    return Card(
      child: ListTile(
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: palette.container,
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(feature.$1, color: palette.identity, size: 22),
        ),
        title: Text(feature.$2),
        subtitle: Text(feature.$3),
        trailing: const Icon(Icons.chevron_right),
        onTap: feature.$4,
      ),
    );
  }
}

Widget _groupedFeatures(BuildContext context, AppState state, String track) {
  final groups = _featureGroups(context, state, track);
  return LayoutBuilder(
    builder: (context, c) {
      final twoCol = c.maxWidth >= 840;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final group in groups) ...[
            SectionHeader(title: group.$1, icon: group.$2),
            if (twoCol)
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final f in group.$3)
                    SizedBox(
                      width: (c.maxWidth - 12) / 2,
                      child: _FeatureTile(feature: f),
                    ),
                ],
              )
            else
              for (final f in group.$3) ...[
                _FeatureTile(feature: f),
                const SizedBox(height: 10),
              ],
          ],
        ],
      );
    },
  );
}

/// More tab: every tool for the selected track plus app settings.
class MoreScreen extends StatelessWidget {
  final AppState state;
  const MoreScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final track = state.selectedTrack;
    return TrackScope(
      track: track,
      child: PageScroll(
        maxWidth: 1100,
        children: [
          TrackSwitcher(state: state),
          SkillHubSection(
            state: state,
            track: track,
            onOpenLicence: () => _openLicence(context, state),
          ),
          _groupedFeatures(context, state, track),
          SectionHeader(title: s.settings, icon: Icons.settings_outlined),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: Text(s.settings),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _push(context, SettingsScreen(state: state)),
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(s.about),
                  subtitle: Text("Mm Lang Exam $kAppVersion"),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _push(context, AboutScreen(state: state)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

// --- Track dashboard ---------------------------------------------------------

class TrackScreen extends StatelessWidget {
  final AppState state;
  final String track;
  const TrackScreen({super.key, required this.state, required this.track});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final info = trackInfo(track);
    final progress = state.lessonProgressFor(track);
    final next = state.nextLessonFor(track);
    final lessons = state.lessonsFor(track);
    final nextOpen =
        next == null || canOpenLesson(next, lessons, state.licence);
    return TrackScope(
      track: track,
      child: Scaffold(
        appBar: AppBar(
          title: Text(s.mm ? "${info.nameMm} · ${info.nameEn}" : info.nameEn),
        ),
        body: Builder(
          builder: (context) {
            final palette = context.paletteFor(track);
            final scheme = Theme.of(context).colorScheme;
            return PageScroll(
              maxWidth: 1100,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: palette.container,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: palette.identity.withValues(alpha: 0.35),
                    ),
                  ),
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: palette.identity,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              trackIcon(track),
                              color: palette.onIdentity,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.mm ? info.examMm : info.examEn,
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                    height: 1.4,
                                    color: palette.onContainer,
                                  ),
                                ),
                                Text(
                                  _levelLabel(track),
                                  style: TextStyle(
                                    height: 1.5,
                                    color: palette.onContainer,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TierChip(pro: !state.unlocked(track), s: s),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final f in info.formats)
                            MetaTag(
                              icon: Icons.description_outlined,
                              label:
                                  "${f.name} · ${f.questions}Q · ${f.minutes} ${s.minutes}",
                            ),
                        ],
                      ),
                      for (final f in info.formats)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            "${f.name}: ${s.mm ? f.noteMm : f.noteEn}",
                            style: TextStyle(
                              height: 1.55,
                              color: palette.onContainer,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ProgressRing(
                              fraction: progress.fraction,
                              size: 54,
                              color: palette.identity,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "${s.lessonsDone}: ${progress.done} / ${progress.total} (${progress.percent}%)",
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    next == null
                                        ? (progress.total > 0
                                              ? s.allLessonsDone
                                              : s.noLessons)
                                        : "${s.nextLesson}: ${next.displayTitle(s.mm)}",
                                    style: TextStyle(
                                      height: 1.55,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (next != null) ...[
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: () {
                              if (!nextOpen) {
                                _openLicence(context, state);
                                return;
                              }
                              _push(
                                context,
                                LessonReaderScreen(
                                  state: state,
                                  lesson: next,
                                  onOpenLicence: () =>
                                      _openLicence(context, state),
                                ),
                              );
                            },
                            icon: Icon(
                              nextOpen ? Icons.play_arrow : Icons.lock_outline,
                            ),
                            label: Text(nextOpen ? s.continueLearning : s.pro),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SkillHubSection(
                  state: state,
                  track: track,
                  onOpenLicence: () => _openLicence(context, state),
                ),
                _groupedFeatures(context, state, track),
                const SizedBox(height: 16),
                LinkRow(label: s.lesson, url: info.lessonUrl, s: s),
                const SizedBox(height: 16),
              ],
            );
          },
        ),
      ),
    );
  }
}

// --- Mock list ---------------------------------------------------------------

class MockListScreen extends StatelessWidget {
  final AppState state;
  final String track;
  final bool embedded;
  const MockListScreen({
    super.key,
    required this.state,
    required this.track,
    this.embedded = false,
  });

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final mocks = state.mocksFor(track);
    final body = mocks.isEmpty
        ? EmptyState(
            icon: Icons.assignment_outlined,
            title: s.noContent,
            message: s.t(
              "Mock pack ထည့်ပြီးမှ ပေါ်ပါမည်",
              "Mocks appear when a mock pack is added",
            ),
            actionLabel: s.practice,
            actionIcon: Icons.fitness_center_outlined,
            onAction: () => _push(
              context,
              PracticeScreen(
                state: state,
                track: track,
                onOpenLicence: () => _openLicence(context, state),
              ),
            ),
          )
        : PageScroll(
            maxWidth: 960,
            children: [
              Text(
                s.t(
                  "${mocks.length} mock · အခမဲ့ ၁ စုံ · Pro: အားလုံး",
                  "${mocks.length} mocks · 1 free · Pro: all",
                ),
                style: TextStyle(
                  height: 1.55,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              for (final group in _mockGroups(mocks)) ...[
                SectionHeader(
                  title: group.$1.isEmpty ? s.mock : group.$1,
                  icon: Icons.assignment_outlined,
                ),
                for (final (index, mock) in group.$2) ...[
                  _mockCard(context, index, mock),
                  const SizedBox(height: 10),
                ],
              ],
              const SizedBox(height: 8),
              Text(
                s.disclaimerShort,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
            ],
          );
    if (embedded) return TrackScope(track: track, child: body);
    return TrackScope(
      track: track,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            "${s.mm ? trackInfo(track).nameMm : trackInfo(track).nameEn} · ${s.mock}",
          ),
        ),
        body: body,
      ),
    );
  }

  /// Group mocks by level in canonical ladder order (format fallback for
  /// old packs without a level). Index stays the track-wide index so the
  /// 1-free-mock rule is unchanged.
  List<(String, List<(int, MockExam)>)> _mockGroups(List<MockExam> mocks) {
    final byLevel = <String, List<(int, MockExam)>>{};
    for (var i = 0; i < mocks.length; i++) {
      final key = mocks[i].level.isNotEmpty ? mocks[i].level : mocks[i].format;
      byLevel.putIfAbsent(key, () => []).add((i, mocks[i]));
    }
    final keys = byLevel.keys.toList()
      ..sort((a, b) {
        final r = levelRank(track, a).compareTo(levelRank(track, b));
        return r != 0 ? r : a.compareTo(b);
      });
    return [for (final k in keys) (k, byLevel[k]!)];
  }

  Widget _mockCard(BuildContext context, int index, MockExam mock) {
    final s = state.s;
    final open = canOpenMock(index, state.licence, track);
    final best = state.bestFraction(mock.id);
    final attempts = state.attemptsFor(mock.id);
    final last = state.lastAttemptFor(mock.id);
    final palette = context.paletteFor(track);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          if (!open) {
            _openLicence(context, state);
            return;
          }
          _push(context, ExamScreen(state: state, mock: mock));
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: palette.container,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  open ? Icons.assignment_outlined : Icons.lock_outline,
                  color: palette.identity,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mock.title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        MetaTag(
                          icon: Icons.quiz_outlined,
                          label: "${mock.questionCount} ${s.questions}",
                        ),
                        MetaTag(
                          icon: Icons.timer_outlined,
                          label: "${mock.durationMin} ${s.minutes}",
                        ),
                        if (mock.level.isNotEmpty) MetaTag(label: mock.level),
                        TierChip(pro: !mockIsFree(index), s: s),
                        if (attempts > 0)
                          MetaTag(
                            icon: Icons.history,
                            label: "$attempts ${s.attempts}",
                          ),
                        if (last != null)
                          MetaTag(
                            icon: Icons.event_outlined,
                            label: "${s.lastAttempt} ${dayKey(last)}",
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (best != null)
                Column(
                  children: [
                    ProgressRing(
                      fraction: best,
                      size: 50,
                      color: palette.identity,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.best,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.3,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                )
              else
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Icon(Icons.chevron_right),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Wrong book ---------------------------------------------------------------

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
    final dueToday = entries.where((e) => e.srs.dueOn(DateTime.now())).length;
    return TrackScope(
      track: track,
      child: Scaffold(
        appBar: AppBar(title: Text(s.wrongBook)),
        body: questions.isEmpty
            ? EmptyState(
                icon: Icons.bookmark_outline,
                title: s.t(
                  "မှားခဲ့သော မေးခွန်း မရှိသေးပါ",
                  "No wrong questions yet",
                ),
                message: s.t(
                  "Practice/mock တွင် မှားသော မေးခွန်းများ ဒီမှာ စုပြီး ပြန်လေ့ကျင့်နိုင်မည်",
                  "Wrong answers from practice and mocks collect here so you can fix them",
                ),
                actionLabel: s.practice,
                actionIcon: Icons.fitness_center_outlined,
                onAction: () => _push(
                  context,
                  PracticeScreen(
                    state: state,
                    track: track,
                    onOpenLicence: () => _openLicence(context, state),
                  ),
                ),
              )
            : PageScroll(
                maxWidth: 860,
                children: [
                  MessageBanner(
                    icon: Icons.bookmark_outline,
                    text: s.t(
                      "${questions.length} ${s.questions} · ${s.dueToday} $dueToday",
                      "${questions.length} questions · $dueToday due today",
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: () => _push(
                      context,
                      PracticeScreen(
                        state: state,
                        track: track,
                        fixedQuestions: questions,
                        wrongReview: true,
                        onOpenLicence: () => _openLicence(context, state),
                      ),
                    ),
                    icon: const Icon(Icons.replay),
                    label: Text(
                      s.t(
                        "ပြန်လေ့ကျင့်ရန် (spaced repetition)",
                        "Review (spaced repetition)",
                      ),
                    ),
                  ),
                  for (final group in _wrongGroups(entries)) ...[
                    SectionHeader(
                      title: group.$1.isEmpty ? s.wrongBook : group.$1,
                      icon: Icons.topic_outlined,
                    ),
                    for (final e in group.$2) ...[
                      _wrongCard(context, e),
                      const SizedBox(height: 10),
                    ],
                  ],
                  const SizedBox(height: 8),
                ],
              ),
      ),
    );
  }

  List<(String, List<WrongEntry>)> _wrongGroups(List<WrongEntry> entries) {
    final order = <String>[];
    final byTopic = <String, List<WrongEntry>>{};
    for (final e in entries) {
      final q = state.questionById(e.questionId);
      if (q == null) continue;
      final topic = q.topic.isNotEmpty ? q.topic : q.section;
      if (!byTopic.containsKey(topic)) order.add(topic);
      byTopic.putIfAbsent(topic, () => []).add(e);
    }
    return [for (final t in order) (t, byTopic[t]!)];
  }

  Widget _wrongCard(BuildContext context, WrongEntry e) {
    final s = state.s;
    final q = state.questionById(e.questionId)!;
    final due = e.srs.dueOn(DateTime.now());
    final sem = context.semantic;
    return Card(
      child: ListTile(
        leading: Icon(Icons.bookmark, color: sem.wrong),
        title: Text(q.prompt, maxLines: 3, overflow: TextOverflow.ellipsis),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              MetaTag(
                icon: Icons.cancel_outlined,
                label: "${s.wrongCount} ${e.wrongCount}",
                color: sem.wrong,
              ),
              MetaTag(
                icon: Icons.event_outlined,
                label: due
                    ? s.dueToday
                    : "${s.nextReview} ${dayKey(e.srs.due)}",
                color: due ? sem.warning : null,
              ),
              if (q.level.isNotEmpty) MetaTag(label: q.level),
            ],
          ),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _showWrongDetail(context, e),
      ),
    );
  }

  void _showWrongDetail(BuildContext context, WrongEntry e) {
    final s = state.s;
    final q = state.questionById(e.questionId)!;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          q.prompt,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 12),
        if (q.isMcq && q.answerIndex < q.options.length)
          FeedbackPanel(
            correct: true,
            title: "${s.correct}: ${q.options[q.answerIndex]}",
            explanation: q.explanationMm.isEmpty ? null : q.explanationMm,
            explanationLabel: s.explanation,
          ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: () {
            Navigator.pop(context);
            _push(
              context,
              PracticeScreen(
                state: state,
                track: track,
                fixedQuestions: [q],
                wrongReview: true,
                onOpenLicence: () => _openLicence(context, state),
              ),
            );
          },
          icon: const Icon(Icons.replay),
          label: Text(s.reviewMistakes),
        ),
      ],
    );
    if (MediaQuery.sizeOf(context).width > Breakpoints.desktop) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(s.wrongBook),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(child: content),
          ),
        ),
      );
    } else {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            20 + MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: SingleChildScrollView(child: content),
        ),
      );
    }
  }
}

// --- Weak topics ---------------------------------------------------------------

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
    return TrackScope(
      track: track,
      child: Scaffold(
        appBar: AppBar(title: Text(s.weak)),
        body: stats.isEmpty
            ? EmptyState(
                icon: Icons.analytics_outlined,
                title: s.t("အဖြေမှတ်တမ်း မရှိသေးပါ", "No answer history yet"),
                message: s.t(
                  "Practice/mock အရင် လုပ်ပါ — အားနည်းသော အကြောင်းအရာများ ဒီမှာ ပေါ်မည်",
                  "Do practice or a mock first — weak topics will appear here",
                ),
                actionLabel: s.practice,
                actionIcon: Icons.fitness_center_outlined,
                onAction: () => _push(
                  context,
                  PracticeScreen(
                    state: state,
                    track: track,
                    onOpenLicence: () => _openLicence(context, state),
                  ),
                ),
              )
            : PageScroll(
                maxWidth: 860,
                children: [
                  for (final st in stats) ...[
                    _weakCard(context, st),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 8),
                ],
              ),
      ),
    );
  }

  Widget _weakCard(BuildContext context, TopicStat st) {
    final s = state.s;
    final sem = context.semantic;
    final enough = st.total >= 2;
    final color = !enough
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : st.accuracy < 0.5
        ? sem.wrong
        : st.accuracy < 0.75
        ? sem.warning
        : sem.correct;
    final canFilter = state
        .questionsFor(track)
        .any((q) => q.topic == st.topic || q.chapter == st.topic);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _push(
          context,
          PracticeScreen(
            state: state,
            track: track,
            initialFilter: canFilter ? st.topic : null,
            onOpenLicence: () => _openLicence(context, state),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    enough && st.accuracy < 0.5
                        ? Icons.trending_down
                        : Icons.trending_up,
                    color: color,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      st.topic,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    "${st.correct}/${st.total} · ${(st.accuracy * 100).round()}%",
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: st.accuracy,
                  minHeight: 8,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.16),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (!enough)
                    MetaTag(icon: Icons.info_outline, label: s.notEnoughData),
                  const Spacer(),
                  Text(
                    s.practiseThis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: context.trackPalette.identity,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: context.trackPalette.identity,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- Study plan -----------------------------------------------------------------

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
    final progress = state.lessonProgressFor(track);
    final days = date == null ? null : daysUntil(date, DateTime.now());
    final next = state.nextLessonFor(track);
    final palette = context.paletteFor(track);
    return TrackScope(
      track: track,
      child: Scaffold(
        appBar: AppBar(title: Text(s.plan)),
        body: PageScroll(
          maxWidth: 960,
          children: [
            Container(
              decoration: BoxDecoration(
                color: palette.container,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: palette.identity.withValues(alpha: 0.35),
                ),
              ),
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.event_outlined, color: palette.identity),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.examDate,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            height: 1.4,
                            color: palette.onContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    date == null
                        ? s.t("ဖြေရက် မသတ်မှတ်ရသေးပါ", "Exam date not set")
                        : days! < 0
                        ? "${dayKey(date)} · ${s.examPassed}"
                        : "${dayKey(date)} · $days ${s.daysLeft}",
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                      color: palette.onContainer,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () async {
                          final now = DateTime.now();
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: (date != null && !date.isBefore(now))
                                ? date
                                : now.add(const Duration(days: 30)),
                            firstDate: DateTime(now.year, now.month, now.day),
                            lastDate: now.add(const Duration(days: 730)),
                          );
                          if (picked != null) state.setExamDate(track, picked);
                        },
                        icon: const Icon(Icons.event_outlined),
                        label: Text(s.pickDate),
                        style: FilledButton.styleFrom(
                          backgroundColor: palette.identity,
                          foregroundColor: palette.onIdentity,
                        ),
                      ),
                      if (date != null)
                        OutlinedButton.icon(
                          onPressed: () => state.setExamDate(track, null),
                          icon: const Icon(Icons.clear),
                          label: Text(s.clearDate),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            LayoutBuilder(
              builder: (context, c) {
                final cols = c.maxWidth >= 720 ? 4 : 2;
                final w = (c.maxWidth - (cols - 1) * 12) / cols;
                final tiles = <Widget>[
                  StatTile(
                    icon: Icons.quiz_outlined,
                    value: "$seen / $total",
                    label: s.t("လေ့ကျင့်ပြီး မေးခွန်း", "Questions practised"),
                  ),
                  StatTile(
                    icon: Icons.menu_book_outlined,
                    value: "${progress.done} / ${progress.total}",
                    label: "${s.lessonsDone} (${progress.percent}%)",
                  ),
                  StatTile(
                    icon: Icons.style_outlined,
                    value: "${state.dueVocabCount(track)}",
                    label: "${s.due} vocab",
                    onTap: () => _push(
                      context,
                      VocabScreen(
                        state: state,
                        track: track,
                        onOpenLicence: () => _openLicence(context, state),
                      ),
                    ),
                  ),
                  StatTile(
                    icon: Icons.bookmark_outline,
                    value: "${state.wrongFor(track).length}",
                    label: s.wrongBook,
                    color: context.semantic.wrong,
                    onTap: () => _push(
                      context,
                      WrongBookScreen(state: state, track: track),
                    ),
                  ),
                ];
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final t in tiles) SizedBox(width: w, child: t),
                  ],
                );
              },
            ),
            const SizedBox(height: 14),
            _WeekCard(state: state),
            if (next != null) ...[
              SectionHeader(title: s.nextLesson, icon: Icons.play_arrow),
              Card(
                child: ListTile(
                  leading: Icon(
                    Icons.menu_book_outlined,
                    color: palette.identity,
                  ),
                  title: Text(next.displayTitle(s.mm)),
                  subtitle: Text(
                    [
                      if (next.unit.isNotEmpty) next.unit,
                      if (next.level.isNotEmpty) next.level,
                    ].join(" · "),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    final lessons = state.lessonsFor(track);
                    if (!canOpenLesson(next, lessons, state.licence)) {
                      _openLicence(context, state);
                      return;
                    }
                    _push(
                      context,
                      LessonReaderScreen(
                        state: state,
                        lesson: next,
                        onOpenLicence: () => _openLicence(context, state),
                      ),
                    );
                  },
                ),
              ),
            ],
            if (days != null && days >= 0) ...[
              SectionHeader(title: s.dailyGoal, icon: Icons.flag_outlined),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.quiz_outlined),
                      title: Text(
                        s.t(
                          "တစ်ရက် မေးခွန်း ${dailyTarget(remaining, days)} ခု လေ့ကျင့်ပါ (ကျန် $remaining)",
                          "Practise ${dailyTarget(remaining, days)} questions/day ($remaining left)",
                        ),
                      ),
                    ),
                    if (progress.remaining > 0) ...[
                      const Divider(indent: 16, endIndent: 16),
                      ListTile(
                        leading: const Icon(Icons.menu_book_outlined),
                        title: Text(
                          s.t(
                            "တစ်ရက် သင်ခန်းစာ ${dailyTarget(progress.remaining, days)} ခု သင်ယူပါ (ကျန် ${progress.remaining})",
                            "Study ${dailyTarget(progress.remaining, days)} lesson(s)/day (${progress.remaining} left)",
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              s.t(
                "အစီအစဉ်သည် လမ်းညွှန်သာဖြစ်သည် — အောင်ရန် အာမခံချက် မဟုတ်ပါ။",
                "This plan is guidance only, not a pass guarantee.",
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

// --- Licence ---------------------------------------------------------------------

class LicenceScreen extends StatefulWidget {
  final AppState state;
  const LicenceScreen({super.key, required this.state});

  @override
  State<LicenceScreen> createState() => _LicenceScreenState();
}

class _LicenceScreenState extends State<LicenceScreen> {
  final _controller = TextEditingController();
  String? _message;
  bool _messageOk = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _scopeLabel() {
    final s = widget.state.s;
    return switch (widget.state.licence) {
      LicenceScope.none => s.freePlan,
      LicenceScope.bundle => s.t(
        "Pro Bundle (ဘာသာ ၄ ခု)",
        "Pro Bundle (all 4 tracks)",
      ),
      LicenceScope.korea => "Pro · ${trackInfo("korea").nameEn}",
      LicenceScope.japan => "Pro · ${trackInfo("japan").nameEn}",
      LicenceScope.english => "Pro · ${trackInfo("english").nameEn}",
      LicenceScope.china => "Pro · ${trackInfo("china").nameEn}",
    };
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    final scheme = Theme.of(context).colorScheme;
    Widget planCard({
      required String title,
      required String price,
      required List<String> lines,
      required bool highlighted,
    }) {
      final palette = context.trackPalette;
      return Container(
        decoration: BoxDecoration(
          color: highlighted ? palette.container : scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: highlighted ? palette.identity : scheme.outlineVariant,
            width: highlighted ? 1.6 : 1,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              price,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                height: 1.35,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 10),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      size: 18,
                      color: context.semantic.correct,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(line, style: const TextStyle(height: 1.55)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.licence)),
      body: PageScroll(
        maxWidth: 960,
        children: [
          MessageBanner(
            icon: Icons.workspace_premium_outlined,
            text: "${s.currentPlan}: ${_scopeLabel()}",
            isSuccess: widget.state.licence != LicenceScope.none,
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              final cards = <Widget>[
                planCard(
                  title: s.freePlan,
                  price: s.t("ထာဝရ အခမဲ့", "Free forever"),
                  highlighted: false,
                  lines: [
                    s.t(
                      "ဘာသာတိုင်း အခြေခံ level ပထမ $kFreeMainLessonsPerTrack သင်ခန်းစာ + skill တိုင်း ပထမ $kFreeSkillLessonsPerSkill ခု",
                      "Per track: first $kFreeMainLessonsPerTrack basic-level lessons + first $kFreeSkillLessonsPerSkill per skill",
                    ),
                    s.t("Mock ၁ စုံ / ဘာသာ", "1 mock per track"),
                    s.t(
                      "Practice: skill/level တိုင်း $kFreePracticePerSkillLevel · vocab $kFreeVocabPerTrack / ဘာသာ",
                      "Practice: $kFreePracticePerSkillLevel per skill & level · vocab $kFreeVocabPerTrack per track",
                    ),
                  ],
                ),
                planCard(
                  title: "Pro",
                  price: "${fmtMmk(kPricePerTrackMmk)} / track · lifetime",
                  highlighted: false,
                  lines: [
                    s.t(
                      "ရွေးထားသော ဘာသာ အားလုံး ဖွင့်သည်",
                      "Unlocks everything in one track",
                    ),
                    s.t(
                      "သင်ခန်းစာ · mock · practice · vocab အားလုံး",
                      "All lessons, mocks, practice and vocab",
                    ),
                  ],
                ),
                planCard(
                  title: "Pro Bundle",
                  price: "${fmtMmk(kPriceBundleMmk)} · lifetime",
                  highlighted: true,
                  lines: [
                    s.t("ဘာသာ ၄ ခုလုံး ဖွင့်သည်", "Unlocks all 4 tracks"),
                    s.t(
                      "Korea · Japan · English · China",
                      "Korea · Japan · English · China",
                    ),
                  ],
                ),
              ];
              if (c.maxWidth >= 840) {
                final w = (c.maxWidth - 24) / 3;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final card in cards) SizedBox(width: w, child: card),
                  ],
                );
              }
              return Column(
                children: [
                  for (final card in cards) ...[
                    card,
                    const SizedBox(height: 12),
                  ],
                ],
              );
            },
          ),
          SectionHeader(title: s.unlockStatus, icon: Icons.lock_open_outlined),
          Card(
            child: Column(
              children: [
                for (var i = 0; i < kTracks.length; i++) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  Builder(
                    builder: (context) {
                      final t = kTracks[i];
                      final unlocked = widget.state.unlocked(t.id);
                      final palette = context.paletteFor(t.id);
                      return ListTile(
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: palette.container,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            trackIcon(t.id),
                            color: palette.identity,
                            size: 21,
                          ),
                        ),
                        title: Text(
                          s.mm ? "${t.nameMm} · ${t.nameEn}" : t.nameEn,
                        ),
                        trailing: unlocked
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_circle,
                                    color: context.semantic.correct,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(s.unlocked),
                                ],
                              )
                            : TierChip(pro: true, s: s),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          MessageBanner(icon: Icons.devices_outlined, text: s.oneDeviceOneKey),
          SectionHeader(
            title: s.t("Device code", "Device code"),
            icon: Icons.smartphone_outlined,
          ),
          Card(
            child: ListTile(
              title: SelectableText(
                widget.state.deviceCode,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              subtitle: Text(
                s.t(
                  "Pro ဝယ်ရန် ဒီ code ကို ရောင်းသူထံ ပို့ပါ",
                  "Send this code to the seller to buy Pro",
                ),
              ),
              trailing: IconButton(
                icon: const Icon(Icons.copy_outlined),
                tooltip: s.t("Copy", "Copy"),
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: widget.state.deviceCode),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          s.t("Device code copy ပြီး", "Device code copied"),
                        ),
                      ),
                    );
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.t(
                      "Telegram $kLicenceBuyTelegram မှာ ဝယ်ပါ",
                      "Buy on Telegram $kLicenceBuyTelegram",
                    ),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.t(
                      "Track တစ်ခု ${fmtMmk(kPricePerTrackMmk)} · Bundle ${fmtMmk(kPriceBundleMmk)} (lifetime)။ အောက်က button နှိပ်ရင် Device code ပါတဲ့ စာ copy ဖြစ်မယ် — Telegram မှာ paste ပို့ပါ။",
                      "${fmtMmk(kPricePerTrackMmk)} per track · ${fmtMmk(kPriceBundleMmk)} bundle (lifetime). Tap below to copy a message with your Device code, then paste it in Telegram.",
                    ),
                    style: const TextStyle(height: 1.55),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final scope in [
                        LicenceScope.korea,
                        LicenceScope.japan,
                        LicenceScope.english,
                        LicenceScope.china,
                        LicenceScope.bundle,
                      ])
                        OutlinedButton.icon(
                          icon: const Icon(Icons.send_outlined, size: 18),
                          label: Text(
                            scope == LicenceScope.bundle
                                ? "Bundle"
                                : trackInfo(scope.name).nameEn,
                          ),
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(
                                text: licenceBuyMessage(
                                  scope,
                                  widget.state.deviceCode,
                                ),
                              ),
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    s.t(
                                      "Copy ပြီး — Telegram $kLicenceBuyTelegram မှာ paste ပို့ပါ",
                                      "Copied — paste it to $kLicenceBuyTelegram on Telegram",
                                    ),
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SectionHeader(title: s.activate, icon: Icons.key_outlined),
          TextField(
            controller: _controller,
            autocorrect: false,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: s.t("Licence key ထည့်ပါ", "Enter licence key"),
              hintText: "MMLANG-ALL-XXXX-XXXX-XXXX",
              suffixIcon: IconButton(
                icon: const Icon(Icons.content_paste_outlined),
                tooltip: s.paste,
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  if (data?.text != null) {
                    setState(() => _controller.text = data!.text!.trim());
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () {
              final check = widget.state.applyLicenceKey(_controller.text);
              setState(() {
                _messageOk = check.ok;
                _message = switch (check.verdict) {
                  LicenceVerdict.valid => s.proUnlocked,
                  LicenceVerdict.wrongDevice => s.t(
                    "ဒီ key က တခြား device အတွက် ဖြစ်သည် — Device code ပို့ပြီး key အသစ် တောင်းပါ",
                    "This key is for another device — send your Device code and ask for a new key",
                  ),
                  LicenceVerdict.invalid => s.keyInvalid,
                };
              });
            },
            icon: const Icon(Icons.key_outlined),
            label: Text(s.activate),
          ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            MessageBanner(
              icon: _messageOk
                  ? Icons.check_circle_outline
                  : Icons.error_outline,
              text: _message!,
              isSuccess: _messageOk,
              isError: !_messageOk,
            ),
          ],
          const SizedBox(height: 14),
          Text(
            s.t(
              "Licence စစ်ဆေးမှုသည် offline ဖြစ်သည် (internet မလို)။",
              "Licence checking is offline (no internet needed).",
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// --- Settings / backup -------------------------------------------------------------

class SettingsScreen extends StatefulWidget {
  final AppState state;
  const SettingsScreen({super.key, required this.state});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _restore = TextEditingController();
  String? _message;
  bool _messageOk = true;

  @override
  void dispose() {
    _restore.dispose();
    super.dispose();
  }

  Future<void> _confirmRestore() async {
    final s = widget.state.s;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.restoreConfirmTitle),
        content: Text(s.restoreConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.t("Restore လုပ်ရန်", "Restore")),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final restored = widget.state.importBackupText(_restore.text);
    setState(() {
      _messageOk = restored;
      _message = restored
          ? s.t("Restore ပြီးပါပြီ", "Restored")
          : s.t("Backup text မမှန်ပါ", "Invalid backup text");
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.settings)),
      body: PageScroll(
        maxWidth: 760,
        children: [
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.language_outlined),
                  title: Text(s.t("မြန်မာ UI", "Myanmar UI")),
                  subtitle: Text(
                    s.t("ပိတ်လျှင် English UI", "Off = English UI"),
                  ),
                  value: widget.state.langMm,
                  onChanged: widget.state.setLangMm,
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.dark_mode_outlined),
                  title: Text(s.t("Dark mode", "Dark mode")),
                  subtitle: Text(
                    s.t(
                      "ဖုန်း system အတိုင်း လိုက်သည် (manual toggle မပါ)",
                      "Follows system (no manual toggle)",
                    ),
                  ),
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: Text(s.dailyGoal),
                  subtitle: Text(
                    "${widget.state.dailyGoal} ${s.dailyGoalUnit} · ${s.t("ဒီနေ့", "today")} ${widget.state.todayActivity}",
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _editDailyGoal(context, widget.state),
                ),
              ],
            ),
          ),
          VoiceDiagnosticsSection(state: widget.state),
          SectionHeader(
            title: s.t("Backup / Restore", "Backup / Restore"),
            icon: Icons.backup_outlined,
          ),
          Text(
            s.t(
              "Progress အားလုံး ဖုန်းထဲမှာသာ ရှိသည်။ Backup file/text ကို သိမ်းထားပါ။",
              "All progress stays on this device. Keep your backup file/text safe.",
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () async {
                  final path = await widget.state.exportBackup();
                  if (!mounted) return;
                  setState(() {
                    _messageOk = true;
                    _message = s.t(
                      "Backup သိမ်းပြီး: $path",
                      "Backup saved: $path",
                    );
                  });
                },
                icon: const Icon(Icons.save_outlined),
                label: Text(s.t("Backup file သိမ်းရန်", "Save backup file")),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: widget.state.exportBackupText()),
                  );
                  if (!mounted) return;
                  setState(() {
                    _messageOk = true;
                    _message = s.t("Backup text ကူးပြီး", "Backup text copied");
                  });
                },
                icon: const Icon(Icons.copy_outlined),
                label: Text(s.t("Backup text ကူးရန်", "Copy backup text")),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _restore,
            maxLines: 5,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: s.t(
                "Restore: backup text ထည့်ပါ",
                "Restore: paste backup text",
              ),
              suffixIcon: IconButton(
                icon: const Icon(Icons.content_paste_outlined),
                tooltip: s.paste,
                onPressed: () async {
                  final data = await Clipboard.getData(Clipboard.kTextPlain);
                  if (data?.text != null) {
                    setState(() => _restore.text = data!.text!);
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _restore.text.trim().isEmpty ? null : _confirmRestore,
            icon: const Icon(Icons.restore_outlined),
            label: Text(s.t("Restore လုပ်ရန်", "Restore")),
          ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            MessageBanner(
              icon: _messageOk
                  ? Icons.check_circle_outline
                  : Icons.error_outline,
              text: _message!,
              isSuccess: _messageOk,
              isError: !_messageOk,
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

// --- About ---------------------------------------------------------------------------

class AboutScreen extends StatelessWidget {
  final AppState state;
  const AboutScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final lessons = kTracks.fold(
      0,
      (sum, t) => sum + state.lessonsFor(t.id).length,
    );
    final questions = kTracks.fold(
      0,
      (sum, t) => sum + state.questionsFor(t.id).length,
    );
    final mocks = kTracks.fold(
      0,
      (sum, t) => sum + state.mocksFor(t.id).length,
    );
    return Scaffold(
      appBar: AppBar(title: Text(s.about)),
      body: PageScroll(
        maxWidth: 760,
        children: [
          Center(
            child: Column(
              children: [
                const AppMark(size: 76),
                const SizedBox(height: 14),
                Text(
                  "Mm Lang Exam $kAppVersion",
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  s.offlineNote,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    height: 1.55,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, c) {
              final w = (c.maxWidth - 24) / 3;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  SizedBox(
                    width: w,
                    child: StatTile(
                      icon: Icons.menu_book_outlined,
                      value: "$lessons",
                      label: s.lessons,
                    ),
                  ),
                  SizedBox(
                    width: w,
                    child: StatTile(
                      icon: Icons.quiz_outlined,
                      value: "$questions",
                      label: s.questions,
                    ),
                  ),
                  SizedBox(
                    width: w,
                    child: StatTile(
                      icon: Icons.assignment_outlined,
                      value: "$mocks",
                      label: "mock",
                    ),
                  ),
                ],
              );
            },
          ),
          SectionHeader(title: s.about, icon: Icons.info_outline),
          Text(s.disclaimer, style: const TextStyle(height: 1.65)),
          const SizedBox(height: 12),
          MessageBanner(
            icon: Icons.headphones_outlined,
            text: s.t(
              "Listening အသံသည် ဖုန်းထဲက TTS voice ကို သုံးသည် (voice download လိုလျှင် Settings > အသံ စစ်ဆေးရန် တွင် ကြည့်ပါ)။ Voice မရှိလျှင် script fallback ကို ရှင်းရှင်း ဖော်ပြသည်။ Speaking တွင် ကိုယ့်အသံ သွင်း၍ ပြန်နားထောင်နိုင်သည် — AI အမှတ်ပေးစနစ် မဟုတ်ပါ။ Writing/Speaking သည် model + rubric self-check သာဖြစ်ပြီး band score အစစ် မပေးပါ။",
              "Listening audio uses your phone's TTS voice (see Settings > Voice check if a voice download is needed); without a voice, the script fallback is labelled honestly. Speaking lets you record and play back your own voice — it is not AI scoring. Writing/Speaking are model + rubric self-check only, with no real band score.",
            ),
          ),
          const SizedBox(height: 14),
          LinkRow(label: "AtuThin", url: "https://www.atuthin.com/", s: s),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
