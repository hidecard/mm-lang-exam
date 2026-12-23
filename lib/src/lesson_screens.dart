/// Lessons: per-track lesson list grouped by unit, step-by-step lesson
/// reader (objectives, sections, examples, vocab table, dialogue,
/// AtuThin link) and an end-of-lesson checkpoint quiz with instant
/// feedback. Completion is persisted locally via [AppState].
///
/// Gating (simple, honest): lessons in the track's first unit are free,
/// the rest need Pro for that track (or the bundle).
library;

import "package:flutter/material.dart";
import "package:flutter/services.dart" show Clipboard, ClipboardData;

import "logic.dart";
import "models.dart";
import "store.dart";

class LessonListScreen extends StatelessWidget {
  final AppState state;
  final String track;

  /// Called when a locked (Pro) lesson is tapped, after the notice.
  final VoidCallback? onOpenLicence;
  const LessonListScreen({
    super.key,
    required this.state,
    required this.track,
    this.onOpenLicence,
  });

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    return Scaffold(
      appBar: AppBar(title: Text(s.lessons)),
      body: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final lessons = state.lessonsFor(track);
          if (lessons.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.menu_book_outlined, size: 48),
                    const SizedBox(height: 12),
                    Text(s.noLessons, textAlign: TextAlign.center),
                  ],
                ),
              ),
            );
          }
          final progress = state.lessonProgressFor(track);
          final next = state.nextLessonFor(track);
          final groups = groupLessonsByUnit(lessons);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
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
                              "${s.lessonsDone}: ${progress.done} / "
                              "${progress.total} (${progress.percent}%)",
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(value: progress.fraction),
                      if (next != null) ...[
                        const SizedBox(height: 10),
                        Text(s.t(
                            "နောက်သင်ခန်းစာ: ${next.displayTitle(true)}",
                            "Next lesson: ${next.displayTitle(false)}")),
                      ],
                      if (!state.unlocked(track)) ...[
                        const SizedBox(height: 6),
                        Text(s.firstUnitFree),
                      ],
                    ],
                  ),
                ),
              ),
              for (final group in groups) ...[
                const SizedBox(height: 16),
                Text(
                  group.unit.isEmpty
                      ? s.t("Unit", "Unit")
                      : group.unit,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 6),
                for (final lesson in group.lessons)
                  _lessonTile(context, lesson, lessons),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _lessonTile(
      BuildContext context, Lesson lesson, List<Lesson> trackLessons) {
    final s = state.s;
    final done = state.isLessonComplete(lesson.id);
    final free = lessonIsFree(lesson, trackLessons);
    final open = canOpenLesson(lesson, trackLessons, state.licence);
    final best = state.checkpointBest[lesson.id];
    return Card(
      child: ListTile(
        leading: Icon(
          done
              ? Icons.check_circle
              : open
                  ? Icons.menu_book_outlined
                  : Icons.lock_outline,
          color: done ? Theme.of(context).colorScheme.primary : null,
        ),
        title: Text(lesson.displayTitle(s.mm)),
        subtitle: Text(
          [
            if (lesson.level.isNotEmpty) lesson.level,
            "${lesson.sections.length} ${s.t("အပိုင်း", "sections")}",
            if (lesson.checkpoint.isNotEmpty)
              "checkpoint ${lesson.checkpoint.length}",
            if (best != null)
              "${s.t("checkpoint အကောင်းဆုံး", "best checkpoint")} "
                  "${(best * 100).round()}%",
            free ? s.free : s.pro,
          ].join(" · "),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {
          if (!open) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(s.lockedPro)));
            onOpenLicence?.call();
            return;
          }
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  LessonReaderScreen(state: state, lesson: lesson),
            ),
          );
        },
      ),
    );
  }
}

class LessonReaderScreen extends StatefulWidget {
  final AppState state;
  final Lesson lesson;
  const LessonReaderScreen({
    super.key,
    required this.state,
    required this.lesson,
  });

  @override
  State<LessonReaderScreen> createState() => _LessonReaderScreenState();
}

class _LessonReaderScreenState extends State<LessonReaderScreen> {
  final Map<int, int> _answers = {};
  bool _checkpointRecorded = false;

  Lesson get lesson => widget.lesson;

  void _answerCheckpoint(int questionIndex, int optionIndex) {
    if (_answers.containsKey(questionIndex)) return; // locked after feedback
    setState(() => _answers[questionIndex] = optionIndex);
    final result = scoreCheckpoint(lesson.checkpoint, _answers);
    if (result.allAnswered && !_checkpointRecorded) {
      _checkpointRecorded = true;
      widget.state.recordCheckpoint(lesson, result);
    }
  }

  void _retryCheckpoint() {
    setState(() {
      _answers.clear();
      _checkpointRecorded = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    return Scaffold(
      appBar: AppBar(title: Text(lesson.displayTitle(s.mm))),
      body: ListenableBuilder(
        listenable: widget.state,
        builder: (context, _) {
          final done = widget.state.isLessonComplete(lesson.id);
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (lesson.unit.isNotEmpty) Chip(label: Text(lesson.unit)),
                if (lesson.level.isNotEmpty) Chip(label: Text(lesson.level)),
                if (done)
                  Chip(
                    avatar: const Icon(Icons.check_circle, size: 18),
                    label: Text(s.t("ပြီးပြီး", "Completed")),
                  ),
              ]),
              if (lesson.title.isNotEmpty && lesson.titleMm.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  s.mm ? lesson.title : lesson.titleMm,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
              if (lesson.objectivesMm.isNotEmpty) ...[
                const SizedBox(height: 16),
                _heading(context, Icons.flag_outlined, s.objectives),
                for (final objective in lesson.objectivesMm)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.check_circle_outline),
                    title: Text(objective),
                  ),
              ],
              if (lesson.sections.isNotEmpty) ...[
                const SizedBox(height: 16),
                _heading(context, Icons.format_list_numbered, s.stepByStep),
                for (var i = 0; i < lesson.sections.length; i++)
                  _sectionCard(context, i, lesson.sections[i]),
              ],
              if (lesson.vocab.isNotEmpty) ...[
                const SizedBox(height: 16),
                _heading(context, Icons.table_chart_outlined, s.vocabTable),
                const SizedBox(height: 8),
                _vocabTable(context),
              ],
              if (lesson.dialogue.isNotEmpty) ...[
                const SizedBox(height: 16),
                _heading(context, Icons.forum_outlined, s.dialogue),
                const SizedBox(height: 8),
                for (final line in lesson.dialogue) _dialogueCard(context, line),
              ],
              if (lesson.relatedTopics.isNotEmpty) ...[
                const SizedBox(height: 16),
                _heading(context, Icons.link_outlined, s.relatedTopics),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final topic in lesson.relatedTopics)
                      Chip(label: Text(topic)),
                  ],
                ),
              ],
              if (lesson.checkpoint.isNotEmpty) ...[
                const SizedBox(height: 20),
                _heading(context, Icons.quiz_outlined, s.checkpoint),
                const SizedBox(height: 4),
                Text(s.checkpointHint),
                const SizedBox(height: 8),
                for (var i = 0; i < lesson.checkpoint.length; i++)
                  _checkpointCard(context, i, lesson.checkpoint[i]),
                _checkpointSummary(context),
              ],
              const SizedBox(height: 20),
              if (lesson.lessonUrl.isNotEmpty) ...[
                OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(
                        ClipboardData(text: lesson.lessonUrl));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(s.linkCopied)));
                  },
                  icon: const Icon(Icons.school_outlined),
                  label: Text(s.openAtuthin),
                ),
                const SizedBox(height: 6),
                SelectableText(lesson.lessonUrl),
                const SizedBox(height: 12),
              ],
              FilledButton.icon(
                onPressed: () => widget.state.toggleLessonComplete(lesson),
                icon: Icon(done ? Icons.undo : Icons.check_circle_outline),
                label: Text(done ? s.completedUndo : s.markComplete),
              ),
              _nextLessonButton(context),
              const SizedBox(height: 24),
            ],
          );
        },
      ),
    );
  }

  Widget _heading(BuildContext context, IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
      ],
    );
  }

  Widget _sectionCard(BuildContext context, int index, LessonSection section) {
    final s = widget.state.s;
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(child: Text("${index + 1}")),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    section.headingMm,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            if (section.bodyMm.isNotEmpty) ...[
              const SizedBox(height: 10),
              SelectableText(section.bodyMm),
            ],
            if (section.examples.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(s.examples,
                  style: Theme.of(context).textTheme.titleSmall),
              for (final example in section.examples)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        example.target,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      if (example.reading.isNotEmpty)
                        Text(
                          example.reading,
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      if (example.meaningMm.isNotEmpty)
                        SelectableText(example.meaningMm),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _vocabTable(BuildContext context) {
    final s = widget.state.s;
    final borderColor = Theme.of(context).colorScheme.outlineVariant;
    Widget cell(String text, {bool header = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Text(
            text,
            style: header
                ? Theme.of(context).textTheme.titleSmall
                : Theme.of(context).textTheme.bodyMedium,
          ),
        );
    return Table(
      border: TableBorder.all(color: borderColor),
      columnWidths: const {
        0: FlexColumnWidth(2),
        1: FlexColumnWidth(2),
        2: FlexColumnWidth(3),
      },
      children: [
        TableRow(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
          children: [
            cell(s.wordCol, header: true),
            cell(s.readingCol, header: true),
            cell(s.meaningCol, header: true),
          ],
        ),
        for (final v in lesson.vocab)
          TableRow(children: [
            cell(v.word),
            cell(v.reading),
            cell(v.meaningMm),
          ]),
      ],
    );
  }

  Widget _dialogueCard(BuildContext context, DialogueLine line) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          child: Text(line.speaker.isEmpty ? "?" : line.speaker[0]),
        ),
        title: SelectableText(line.target),
        subtitle: Text(
          [
            if (line.speaker.isNotEmpty) line.speaker,
            if (line.reading.isNotEmpty) line.reading,
            if (line.meaningMm.isNotEmpty) line.meaningMm,
          ].join("\n"),
        ),
        isThreeLine: line.reading.isNotEmpty && line.meaningMm.isNotEmpty,
      ),
    );
  }

  Widget _checkpointCard(
      BuildContext context, int index, CheckpointQuestion q) {
    final s = widget.state.s;
    final scheme = Theme.of(context).colorScheme;
    final selected = _answers[index];
    final revealed = selected != null;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              "${index + 1}. ${q.prompt}",
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < q.options.length; i++)
              Card(
                color: revealed && i == q.answerIndex
                    ? scheme.primaryContainer
                    : revealed && i == selected
                        ? scheme.errorContainer
                        : null,
                child: ListTile(
                  leading: CircleAvatar(child: Text("${i + 1}")),
                  title: Text(q.options[i]),
                  trailing: revealed && i == q.answerIndex
                      ? const Icon(Icons.check_circle)
                      : revealed && i == selected
                          ? const Icon(Icons.cancel)
                          : const Icon(Icons.radio_button_unchecked),
                  onTap: revealed ? null : () => _answerCheckpoint(index, i),
                ),
              ),
            if (revealed) ...[
              const SizedBox(height: 8),
              Text(
                selected == q.answerIndex ? s.correct : s.wrong,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              if (q.explanationMm.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(s.explanation,
                    style: Theme.of(context).textTheme.titleSmall),
                SelectableText(q.explanationMm),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _checkpointSummary(BuildContext context) {
    final s = widget.state.s;
    final result = scoreCheckpoint(lesson.checkpoint, _answers);
    if (!result.allAnswered) {
      return Text(s.t(
          "ဖြေပြီး ${result.answered} / ${result.total}",
          "Answered ${result.answered} / ${result.total}"));
    }
    return Card(
      color: result.passed
          ? Theme.of(context).colorScheme.primaryContainer
          : Theme.of(context).colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(result.passed
                    ? Icons.check_circle
                    : Icons.info_outline),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    "${result.correct} / ${result.total} "
                    "(${(result.fraction * 100).round()}%) — "
                    "${result.passed ? s.checkpointPassed : s.checkpointRetry}",
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _retryCheckpoint,
              icon: const Icon(Icons.replay),
              label: Text(s.retryCheckpoint),
            ),
          ],
        ),
      ),
    );
  }

  Widget _nextLessonButton(BuildContext context) {
    final s = widget.state.s;
    final trackLessons = widget.state.lessonsFor(lesson.track);
    final index = trackLessons.indexWhere((l) => l.id == lesson.id);
    if (index < 0 || index >= trackLessons.length - 1) {
      return const SizedBox.shrink();
    }
    final next = trackLessons[index + 1];
    final open = canOpenLesson(next, trackLessons, widget.state.licence);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: OutlinedButton.icon(
        onPressed: () {
          if (!open) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(s.lockedPro)));
            return;
          }
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  LessonReaderScreen(state: widget.state, lesson: next),
            ),
          );
        },
        icon: Icon(open ? Icons.arrow_forward : Icons.lock_outline),
        label: Text(s.t(
            "နောက်သင်ခန်းစာ: ${next.displayTitle(true)}",
            "Next lesson: ${next.displayTitle(false)}")),
      ),
    );
  }
}
