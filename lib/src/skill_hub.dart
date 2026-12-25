/// Four-skill hub: Listening / Speaking / Reading / Writing for one track.
/// Each skill has 150 skill lessons (grouped by level, first 20 free) plus
/// practice questions (first 10 per skill-section per level free).
/// Tapping a skill opens its lesson list with practice / self-check
/// actions pinned on top; Pro (track/bundle) unlocks everything.
library;

import "package:flutter/material.dart";

import "design.dart";
import "lesson_screens.dart";
import "logic.dart";
import "store.dart";
import "strings.dart";
import "study_screens.dart";

String _skillHint(Skill skill, S s) => switch (skill) {
  Skill.listening => s.t("အသံဖွင့်၍ ဖြေရန် (device TTS)", "Play audio, answer"),
  Skill.speaking => s.t(
    "အသံသွင်း၍ ကိုယ်တိုင် စစ်ရန်",
    "Record your voice, self-check",
  ),
  Skill.reading => s.t(
    "စာပိုဒ် / grammar / ဝေါဟာရ",
    "Passages, grammar, vocabulary",
  ),
  Skill.writing => s.t(
    "Model + rubric self-check",
    "Model + rubric self-check",
  ),
};

/// Open one skill: its 150 lessons grouped by level, with question
/// practice / self-check actions in the header.
void openSkill(
  BuildContext context,
  AppState state,
  String track,
  Skill skill, {
  VoidCallback? onOpenLicence,
}) {
  final s = state.s;
  final stat = skillStats(
    state.questionsFor(track),
    state.seenQuestions,
  ).firstWhere((e) => e.skill == skill);
  void practice() {
    final Widget page;
    if ((skill == Skill.speaking || skill == Skill.writing) &&
        stat.prompts > 0 &&
        stat.mcq == 0) {
      page = WritingSpeakingScreen(
        state: state,
        track: track,
        speaking: skill == Skill.speaking,
        onOpenLicence: onOpenLicence,
      );
    } else {
      page = PracticeScreen(
        state: state,
        track: track,
        skill: skill,
        onOpenLicence: onOpenLicence,
      );
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
  }

  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => SkillLessonsScreen(
        state: state,
        track: track,
        skill: skill,
        onOpenLicence: onOpenLicence,
        header: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.icon(
                onPressed: practice,
                icon: Icon(
                  skill == Skill.speaking
                      ? Icons.record_voice_over_outlined
                      : skill == Skill.writing
                      ? Icons.edit_note_outlined
                      : Icons.fitness_center_outlined,
                ),
                label: Text(
                  (skill == Skill.speaking || skill == Skill.writing) &&
                          stat.mcq == 0
                      ? s.t("Self-check လေ့ကျင့်ရန်", "Self-check practice")
                      : s.t("မေးခွန်း လေ့ကျင့်ရန်", "Practice questions"),
                ),
              ),
              if (stat.total > 0)
                Chip(
                  avatar: const Icon(Icons.quiz_outlined, size: 18),
                  label: Text(
                    s.t(
                      "${stat.total} ${s.questions} · လုပ်ပြီး ${stat.seen}",
                      "${stat.total} ${s.questions} · seen ${stat.seen}",
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class SkillHubSection extends StatelessWidget {
  final AppState state;
  final String track;
  final VoidCallback? onOpenLicence;
  const SkillHubSection({
    super.key,
    required this.state,
    required this.track,
    this.onOpenLicence,
  });

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final stats = skillStats(state.questionsFor(track), state.seenQuestions);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: s.t("4 Skill လေ့ကျင့်ရန်", "Practice the 4 skills"),
          icon: Icons.grid_view_outlined,
        ),
        LayoutBuilder(
          builder: (context, c) {
            // 2 columns on phone (safe at 320dp), 4 on desktop.
            final cols = c.maxWidth >= 840 ? 4 : 2;
            final w = (c.maxWidth - (cols - 1) * 12) / cols;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final stat in stats)
                  SizedBox(
                    width: w,
                    child: _SkillCard(
                      state: state,
                      track: track,
                      stat: stat,
                      onTap: () => openSkill(
                        context,
                        state,
                        track,
                        stat.skill,
                        onOpenLicence: onOpenLicence,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SkillCard extends StatelessWidget {
  final AppState state;
  final String track;
  final SkillStat stat;
  final VoidCallback onTap;
  const _SkillCard({
    required this.state,
    required this.track,
    required this.stat,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final palette = context.paletteFor(track);
    final scheme = Theme.of(context).colorScheme;
    // Free sample exists for every skill; Pro chip only when part of the
    // skill is actually locked for this learner.
    final lessonProgress = state.skillLessonProgressFor(track, stat.skill);
    final partlyLocked =
        !state.unlocked(track) &&
        (lessonProgress.total > kFreeSkillLessonsPerSkill ||
            stat.total > kFreePracticePerSkillLevel);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: palette.container,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      skillIcon(stat.skill),
                      color: palette.identity,
                      size: 22,
                    ),
                  ),
                  const Spacer(),
                  if (partlyLocked) TierChip(pro: true, s: s),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                skillName(stat.skill, s),
                style: Theme.of(context).textTheme.titleSmall,
                maxLines: 2,
              ),
              const SizedBox(height: 2),
              Text(
                _skillHint(stat.skill, s),
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: scheme.onSurfaceVariant,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              if (stat.total == 0 && lessonProgress.total == 0)
                Text(
                  s.t("မေးခွန်း မရှိသေးပါ", "No questions yet"),
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: scheme.onSurfaceVariant,
                  ),
                )
              else ...[
                Text(
                  s.t(
                    "သင်ခန်းစာ ${lessonProgress.done}/${lessonProgress.total} · ${stat.total} ${s.questions} · လုပ်ပြီး ${stat.seen}",
                    "Lessons ${lessonProgress.done}/${lessonProgress.total} · ${stat.total} ${s.questions} · seen ${stat.seen}",
                  ),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: lessonProgress.total > 0
                        ? lessonProgress.fraction
                        : stat.fraction,
                    minHeight: 6,
                    color: palette.identity,
                    backgroundColor: palette.identity.withValues(alpha: 0.16),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
