/// Lessons: per-track lesson list grouped by unit with a progress rail,
/// step-by-step lesson reader (objectives, sections, examples, vocab,
/// dialogue, AtuThin link) and an end-of-lesson checkpoint quiz with
/// instant feedback. Completion is persisted locally via [AppState].
///
/// Gating (simple, honest): lessons in the track's first unit are free,
/// the rest need Pro for that track (or the bundle). Tapping a locked
/// lesson opens the Licence screen — the same behaviour everywhere.
library;

import "package:flutter/material.dart";

import "design.dart";
import "logic.dart";
import "models.dart";
import "store.dart";
import "tts.dart";

class LessonListScreen extends StatefulWidget {
  final AppState state;
  final String track;
  final bool embedded;

  /// Called when a locked (Pro) lesson is tapped.
  final VoidCallback? onOpenLicence;
  const LessonListScreen({
    super.key,
    required this.state,
    required this.track,
    this.embedded = false,
    this.onOpenLicence,
  });

  @override
  State<LessonListScreen> createState() => _LessonListScreenState();
}

class _LessonListScreenState extends State<LessonListScreen> {
  final Set<String> _collapsed = {};

  AppState get state => widget.state;
  String get track => widget.track;

  void _openLesson(Lesson lesson, List<Lesson> lessons) {
    if (!canOpenLesson(lesson, lessons, state.licence)) {
      if (widget.onOpenLicence != null) {
        widget.onOpenLicence!();
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(state.s.lockedPro)));
      }
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LessonReaderScreen(
          state: state,
          lesson: lesson,
          onOpenLicence: widget.onOpenLicence,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = state.s;
    final body = ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final lessons = state.lessonsFor(track);
        if (lessons.isEmpty) {
          return EmptyState(
            icon: Icons.menu_book_outlined,
            title: s.noLessons,
            message: s.t(
              "အခြား ဘာသာကို ရွေးကြည့်ပါ",
              "Try another language track",
            ),
            actionLabel: widget.embedded ? null : s.back,
            actionIcon: Icons.arrow_back,
            onAction: widget.embedded ? null : () => Navigator.pop(context),
          );
        }
        final progress = state.lessonProgressFor(track);
        final next = state.nextLessonFor(track);
        final groups = groupLessonsByUnit(lessons);
        return PageScroll(
          maxWidth: 1100,
          children: [
            _headerCard(context, progress, next, lessons),
            LayoutBuilder(
              builder: (context, c) {
                final units = [
                  for (final group in groups)
                    _unitSection(context, group, lessons, next),
                ];
                if (c.maxWidth >= 900 && units.length > 1) {
                  final w = (c.maxWidth - 16) / 2;
                  return Wrap(
                    spacing: 16,
                    runSpacing: 4,
                    children: [
                      for (final u in units) SizedBox(width: w, child: u),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: units,
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
    if (widget.embedded) return TrackScope(track: track, child: body);
    return TrackScope(
      track: track,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            "${s.mm ? trackInfo(track).nameMm : trackInfo(track).nameEn} · ${s.lessons}",
          ),
        ),
        body: body,
      ),
    );
  }

  Widget _headerCard(
    BuildContext context,
    LessonProgress progress,
    Lesson? next,
    List<Lesson> lessons,
  ) {
    final s = state.s;
    final palette = context.paletteFor(track);
    final nextOpen =
        next == null || canOpenLesson(next, lessons, state.licence);
    return Container(
      decoration: BoxDecoration(
        color: palette.container,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.identity.withValues(alpha: 0.35)),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ProgressRing(
                fraction: progress.fraction,
                size: 56,
                color: palette.identity,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "${s.lessonsDone}: ${progress.done} / ${progress.total} (${progress.percent}%)",
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                        color: palette.onContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      next == null
                          ? s.allLessonsDone
                          : "${s.nextLesson}: ${next.displayTitle(s.mm)}",
                      style: TextStyle(
                        height: 1.55,
                        color: palette.onContainer,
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
              onPressed: () => _openLesson(next, lessons),
              icon: Icon(nextOpen ? Icons.play_arrow : Icons.lock_outline),
              label: Text(nextOpen ? s.continueLearning : s.pro),
              style: FilledButton.styleFrom(
                backgroundColor: palette.identity,
                foregroundColor: palette.onIdentity,
              ),
            ),
          ],
          if (!state.unlocked(track)) ...[
            const SizedBox(height: 12),
            MessageBanner(
              icon: Icons.lock_open_outlined,
              text: s.firstUnitFree,
              onTap: widget.onOpenLicence,
            ),
          ],
        ],
      ),
    );
  }

  Widget _unitSection(
    BuildContext context,
    LessonUnitGroup group,
    List<Lesson> lessons,
    Lesson? next,
  ) {
    final done = group.lessons
        .where((l) => state.isLessonComplete(l.id))
        .length;
    final total = group.lessons.length;
    final collapsed = _collapsed.contains(group.unit);
    final palette = context.paletteFor(track);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 18),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() {
            if (collapsed) {
              _collapsed.remove(group.unit);
            } else {
              _collapsed.add(group.unit);
            }
          }),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    group.unit.isEmpty ? "Unit" : group.unit,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Text(
                  "$done / $total",
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(collapsed ? Icons.expand_more : Icons.expand_less),
              ],
            ),
          ),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: total == 0 ? 0 : done / total,
            minHeight: 6,
            color: palette.identity,
            backgroundColor: palette.identity.withValues(alpha: 0.16),
          ),
        ),
        if (!collapsed) ...[
          const SizedBox(height: 12),
          for (var i = 0; i < group.lessons.length; i++)
            _lessonRow(
              context,
              group.lessons[i],
              lessons,
              next,
              isFirst: i == 0,
              isLast: i == group.lessons.length - 1,
            ),
        ],
      ],
    );
  }

  Widget _lessonRow(
    BuildContext context,
    Lesson lesson,
    List<Lesson> lessons,
    Lesson? next, {
    required bool isFirst,
    required bool isLast,
  }) {
    final s = state.s;
    final done = state.isLessonComplete(lesson.id);
    final free = lessonIsFree(lesson, lessons);
    final open = canOpenLesson(lesson, lessons, state.licence);
    final isNext = next?.id == lesson.id;
    final best = state.checkpointBest[lesson.id];
    final palette = context.paletteFor(track);
    final scheme = Theme.of(context).colorScheme;

    // Slim progress rail node: done filled+check, current ring,
    // locked lock, upcoming hollow.
    final Widget node;
    if (done) {
      node = Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: palette.identity,
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.check, size: 19, color: palette.onIdentity),
      );
    } else if (!open) {
      node = Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.lock_outline,
          size: 17,
          color: scheme.onSurfaceVariant,
        ),
      );
    } else if (isNext) {
      node = Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: palette.container,
          shape: BoxShape.circle,
          border: Border.all(color: palette.identity, width: 2.4),
        ),
        child: Icon(Icons.play_arrow, size: 18, color: palette.identity),
      );
    } else {
      node = Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: scheme.outline, width: 1.6),
        ),
        child: Icon(
          Icons.menu_book_outlined,
          size: 16,
          color: scheme.onSurfaceVariant,
        ),
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 34,
            child: Column(
              children: [
                Container(
                  width: 2.5,
                  height: 10,
                  color: isFirst
                      ? Colors.transparent
                      : palette.identity.withValues(alpha: 0.35),
                ),
                node,
                Expanded(
                  child: Container(
                    width: 2.5,
                    color: isLast
                        ? Colors.transparent
                        : palette.identity.withValues(alpha: 0.35),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(
                    color: isNext && open
                        ? palette.identity
                        : scheme.outlineVariant,
                    width: isNext && open ? 1.8 : 1,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _openLesson(lesson, lessons),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                lesson.displayTitle(s.mm),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  height: 1.5,
                                  color: done
                                      ? scheme.onSurface.withValues(alpha: 0.72)
                                      : scheme.onSurface,
                                ),
                              ),
                            ),
                            if (done)
                              Icon(
                                Icons.check_circle,
                                size: 20,
                                color: palette.identity,
                              )
                            else
                              const Icon(Icons.chevron_right, size: 20),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (isNext && open)
                              MetaTag(
                                icon: Icons.play_arrow,
                                label: s.nextLesson,
                                color: palette.identity,
                              ),
                            if (lesson.level.isNotEmpty)
                              MetaTag(label: lesson.level),
                            MetaTag(
                              icon: Icons.format_list_numbered,
                              label:
                                  "${lesson.sections.length} ${s.t("အပိုင်း", "sections")}",
                            ),
                            if (lesson.checkpoint.isNotEmpty)
                              MetaTag(
                                icon: Icons.quiz_outlined,
                                label: "checkpoint ${lesson.checkpoint.length}",
                              ),
                            if (best != null)
                              MetaTag(
                                icon: Icons.emoji_events_outlined,
                                label: "${s.best} ${(best * 100).round()}%",
                              ),
                            TierChip(pro: !free, s: s),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- Lesson reader -------------------------------------------------------------

class LessonReaderScreen extends StatefulWidget {
  final AppState state;
  final Lesson lesson;
  final VoidCallback? onOpenLicence;
  const LessonReaderScreen({
    super.key,
    required this.state,
    required this.lesson,
    this.onOpenLicence,
  });

  @override
  State<LessonReaderScreen> createState() => _LessonReaderScreenState();
}

class _LessonReaderScreenState extends State<LessonReaderScreen> {
  final Map<int, int> _answers = {};
  bool _checkpointRecorded = false;
  final _scroll = ScrollController();
  double _readFraction = 0;
  final _sectionKeys = <String, GlobalKey>{};

  Lesson get lesson => widget.lesson;

  Widget _speak(String text) => SpeakButton(
    text: text,
    languageCode: widget.state.ttsLanguageFor(
      lesson.track.isEmpty ? "korea" : lesson.track,
    ),
    tts: widget.state.tts,
    s: widget.state.s,
  );

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_scroll.hasClients) return;
      final max = _scroll.position.maxScrollExtent;
      final f = max <= 0 ? 1.0 : (_scroll.offset / max).clamp(0.0, 1.0);
      if ((f - _readFraction).abs() > 0.005 && mounted) {
        setState(() => _readFraction = f);
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  GlobalKey _keyFor(String id) => _sectionKeys.putIfAbsent(id, GlobalKey.new);

  void _jumpTo(String id) {
    final ctx = _sectionKeys[id]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        alignment: 0.02,
      );
    }
  }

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

  Lesson? get _nextLesson {
    final lessons = widget.state.lessonsFor(lesson.track);
    final i = lessons.indexWhere((l) => l.id == lesson.id);
    if (i < 0 || i >= lessons.length - 1) return null;
    return lessons[i + 1];
  }

  void _openNext() {
    final next = _nextLesson;
    if (next == null) return;
    final lessons = widget.state.lessonsFor(lesson.track);
    if (!canOpenLesson(next, lessons, widget.state.licence)) {
      if (widget.onOpenLicence != null) {
        widget.onOpenLicence!();
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(widget.state.s.lockedPro)));
      }
      return;
    }
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => LessonReaderScreen(
          state: widget.state,
          lesson: next,
          onOpenLicence: widget.onOpenLicence,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    final track = lesson.track.isEmpty ? "korea" : lesson.track;
    return TrackScope(
      track: track,
      child: ListenableBuilder(
        listenable: widget.state,
        builder: (context, _) {
          final done = widget.state.isLessonComplete(lesson.id);
          final next = _nextLesson;
          final nextOpen =
              next == null ||
              canOpenLesson(
                next,
                widget.state.lessonsFor(track),
                widget.state.licence,
              );
          return Scaffold(
            appBar: AppBar(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    lesson.displayTitle(s.mm),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (lesson.unit.isNotEmpty || lesson.level.isNotEmpty)
                    Text(
                      [
                        lesson.unit,
                        lesson.level,
                      ].where((e) => e.isNotEmpty).join(" · "),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.3,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: LinearProgressIndicator(
                  value: _readFraction,
                  minHeight: 3,
                ),
              ),
            ),
            body: LayoutBuilder(
              builder: (context, c) {
                final desktop = isDesktopWidth(c.maxWidth);
                final content = PageScroll(
                  controller: _scroll,
                  maxWidth: 780,
                  children: _content(context, done),
                );
                if (!desktop) return content;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 250, child: _toc(context)),
                    const VerticalDivider(width: 1),
                    Expanded(child: content),
                  ],
                );
              },
            ),
            bottomNavigationBar: BottomActionBar(
              maxWidth: 780,
              child: Row(
                children: [
                  Expanded(
                    child: done
                        ? OutlinedButton.icon(
                            onPressed: () =>
                                widget.state.toggleLessonComplete(lesson),
                            icon: const Icon(Icons.undo),
                            label: Text(
                              s.completedUndo,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          )
                        : FilledButton.icon(
                            onPressed: () =>
                                widget.state.toggleLessonComplete(lesson),
                            icon: const Icon(Icons.check_circle_outline),
                            label: Text(
                              s.markComplete,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                  ),
                  if (next != null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _openNext,
                        icon: Icon(
                          nextOpen ? Icons.arrow_forward : Icons.lock_outline,
                        ),
                        label: Text(
                          s.nextLesson,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _toc(BuildContext context) {
    final s = widget.state.s;
    final items = <(String, IconData, String)>[
      if (lesson.objectivesMm.isNotEmpty)
        ("objectives", Icons.flag_outlined, s.objectives),
      for (var i = 0; i < lesson.sections.length; i++)
        (
          "section-$i",
          Icons.format_list_numbered,
          lesson.sections[i].headingMm.isEmpty
              ? "${i + 1}"
              : lesson.sections[i].headingMm,
        ),
      if (lesson.vocab.isNotEmpty)
        ("vocab", Icons.table_chart_outlined, s.vocabTable),
      if (lesson.dialogue.isNotEmpty)
        ("dialogue", Icons.forum_outlined, s.dialogue),
      if (lesson.checkpoint.isNotEmpty)
        ("checkpoint", Icons.quiz_outlined, s.checkpoint),
    ];
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(s.stepByStep, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 10),
        for (final item in items)
          ListTile(
            dense: true,
            leading: Icon(item.$2, size: 19),
            title: Text(item.$3, maxLines: 2, overflow: TextOverflow.ellipsis),
            onTap: () => _jumpTo(item.$1),
          ),
      ],
    );
  }

  List<Widget> _content(BuildContext context, bool done) {
    final s = widget.state.s;
    return [
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          if (lesson.unit.isNotEmpty) MetaTag(label: lesson.unit),
          if (lesson.level.isNotEmpty) MetaTag(label: lesson.level),
          if (done)
            MetaTag(
              icon: Icons.check_circle,
              label: s.t("ပြီးပြီး", "Completed"),
              color: context.semantic.correct,
            ),
        ],
      ),
      if (lesson.title.isNotEmpty && lesson.titleMm.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(
          s.mm ? lesson.title : lesson.titleMm,
          style: Theme.of(context).textTheme.titleSmall,
        ),
      ],
      if (lesson.objectivesMm.isNotEmpty) ...[
        SectionHeader(
          key: _keyFor("objectives"),
          title: s.objectives,
          icon: Icons.flag_outlined,
        ),
        Container(
          decoration: BoxDecoration(
            color: context.trackPalette.container,
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final objective in lesson.objectivesMm)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.check_circle_outline,
                        size: 19,
                        color: context.trackPalette.identity,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          objective,
                          style: const TextStyle(height: 1.6),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
      if (lesson.sections.isNotEmpty) ...[
        SectionHeader(title: s.stepByStep, icon: Icons.format_list_numbered),
        for (var i = 0; i < lesson.sections.length; i++)
          _sectionCard(context, i, lesson.sections[i]),
      ],
      if (lesson.vocab.isNotEmpty) ...[
        SectionHeader(
          key: _keyFor("vocab"),
          title: s.vocabTable,
          icon: Icons.table_chart_outlined,
        ),
        _vocabBlock(context),
      ],
      if (lesson.dialogue.isNotEmpty) ...[
        SectionHeader(
          key: _keyFor("dialogue"),
          title: s.dialogue,
          icon: Icons.forum_outlined,
        ),
        for (final line in lesson.dialogue) _dialogueBubble(context, line),
      ],
      if (lesson.relatedTopics.isNotEmpty) ...[
        SectionHeader(title: s.relatedTopics, icon: Icons.link_outlined),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final topic in lesson.relatedTopics) MetaTag(label: topic),
          ],
        ),
      ],
      if (lesson.checkpoint.isNotEmpty) ...[
        SectionHeader(
          key: _keyFor("checkpoint"),
          title: s.checkpoint,
          icon: Icons.quiz_outlined,
        ),
        Text(s.checkpointHint, style: const TextStyle(height: 1.6)),
        const SizedBox(height: 12),
        ProgressHeader(
          current: _answers.length,
          total: lesson.checkpoint.length,
          trailing: s.t("ဖြေပြီး", "answered"),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < lesson.checkpoint.length; i++)
          _checkpointCard(context, i, lesson.checkpoint[i]),
        _checkpointSummary(context),
      ],
      if (lesson.lessonUrl.isNotEmpty) ...[
        const SizedBox(height: 18),
        LinkRow(label: s.openAtuthin, url: lesson.lessonUrl, s: s),
      ],
      const SizedBox(height: 16),
    ];
  }

  Widget _sectionCard(BuildContext context, int index, LessonSection section) {
    final s = widget.state.s;
    final palette = context.trackPalette;
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: _keyFor("section-$index"),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: palette.identity,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    "${index + 1}",
                    style: TextStyle(
                      color: palette.onIdentity,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      section.headingMm,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
              ],
            ),
            if (section.bodyMm.isNotEmpty) ...[
              const SizedBox(height: 12),
              SelectableText(
                section.bodyMm,
                style: const TextStyle(fontSize: 15.5, height: 1.7),
              ),
            ],
            if (section.examples.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(s.examples, style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              for (final example in section.examples)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: SelectableText(
                              example.target,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                height: 1.5,
                              ),
                            ),
                          ),
                          _speak(example.target),
                        ],
                      ),
                      if (example.reading.isNotEmpty)
                        Text(
                          example.reading,
                          style: TextStyle(
                            height: 1.55,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      if (example.meaningMm.isNotEmpty)
                        SelectableText(
                          example.meaningMm,
                          style: const TextStyle(height: 1.6),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _vocabBlock(BuildContext context) {
    final s = widget.state.s;
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 560) {
          // Stacked rows survive 320dp: word + reading, meaning below.
          return Card(
            child: Column(
              children: [
                for (var i = 0; i < lesson.vocab.length; i++) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 2,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            SelectableText(
                              lesson.vocab[i].word,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                                height: 1.5,
                              ),
                            ),
                            if (lesson.vocab[i].reading.isNotEmpty)
                              Text(
                                lesson.vocab[i].reading,
                                style: TextStyle(
                                  height: 1.5,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            _speak(lesson.vocab[i].word),
                          ],
                        ),
                        if (lesson.vocab[i].meaningMm.isNotEmpty)
                          SelectableText(
                            lesson.vocab[i].meaningMm,
                            style: const TextStyle(height: 1.6),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          );
        }
        Widget cell(String text, {bool header = false}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: SelectableText(
            text,
            style: header
                ? Theme.of(context).textTheme.titleSmall
                : const TextStyle(fontSize: 15, height: 1.55),
          ),
        );
        return Card(
          clipBehavior: Clip.antiAlias,
          child: Table(
            columnWidths: const {
              0: FlexColumnWidth(2),
              1: FlexColumnWidth(2),
              2: FlexColumnWidth(3),
            },
            children: [
              TableRow(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                ),
                children: [
                  cell(s.wordCol, header: true),
                  cell(s.readingCol, header: true),
                  cell(s.meaningCol, header: true),
                ],
              ),
              for (var i = 0; i < lesson.vocab.length; i++)
                TableRow(
                  decoration: BoxDecoration(
                    color: i.isOdd ? scheme.surfaceContainer : null,
                  ),
                  children: [
                    Row(
                      children: [
                        Expanded(child: cell(lesson.vocab[i].word)),
                        _speak(lesson.vocab[i].word),
                      ],
                    ),
                    cell(lesson.vocab[i].reading),
                    cell(lesson.vocab[i].meaningMm),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _dialogueBubble(BuildContext context, DialogueLine line) {
    final speakers = <String>[];
    for (final l in lesson.dialogue) {
      if (!speakers.contains(l.speaker)) speakers.add(l.speaker);
    }
    final isFirst = speakers.isEmpty || speakers.first == line.speaker;
    final palette = context.trackPalette;
    final scheme = Theme.of(context).colorScheme;
    final bubbleColor = isFirst ? palette.container : scheme.surfaceContainer;
    final fg = isFirst ? palette.onContainer : scheme.onSurface;
    return Align(
      alignment: isFirst ? Alignment.centerLeft : Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isFirst ? 4 : 16),
              bottomRight: Radius.circular(isFirst ? 16 : 4),
            ),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.person_outline, size: 16, color: fg),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      line.speaker,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                        color: fg,
                      ),
                    ),
                  ),
                  _speak(line.target),
                ],
              ),
              const SizedBox(height: 6),
              SelectableText(
                line.target,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  height: 1.55,
                  color: fg,
                ),
              ),
              if (line.reading.isNotEmpty)
                Text(line.reading, style: TextStyle(height: 1.55, color: fg)),
              if (line.meaningMm.isNotEmpty)
                SelectableText(
                  line.meaningMm,
                  style: TextStyle(height: 1.6, color: fg),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _checkpointCard(
    BuildContext context,
    int index,
    CheckpointQuestion q,
  ) {
    final s = widget.state.s;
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
              style: const TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w600,
                height: 1.55,
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < q.options.length; i++)
              OptionTile(
                index: i,
                text: q.options[i],
                state: !revealed
                    ? OptionState.idle
                    : i == q.answerIndex
                    ? OptionState.correct
                    : i == selected
                    ? OptionState.wrong
                    : OptionState.dimmed,
                onTap: revealed ? null : () => _answerCheckpoint(index, i),
              ),
            if (revealed)
              FeedbackPanel(
                correct: selected == q.answerIndex,
                title: selected == q.answerIndex ? s.correct : s.wrong,
                explanation: q.explanationMm.isEmpty ? null : q.explanationMm,
                explanationLabel: s.explanation,
              ),
          ],
        ),
      ),
    );
  }

  Widget _checkpointSummary(BuildContext context) {
    final s = widget.state.s;
    final result = scoreCheckpoint(lesson.checkpoint, _answers);
    if (!result.allAnswered) return const SizedBox.shrink();
    final sem = context.semantic;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: result.passed ? sem.correctTint : sem.warningTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: (result.passed ? sem.correct : sem.warning).withValues(
            alpha: 0.45,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                result.passed ? Icons.check_circle : Icons.info_outline,
                color: result.passed ? sem.correct : sem.warning,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "${result.correct} / ${result.total} "
                  "(${(result.fraction * 100).round()}%) — "
                  "${result.passed ? s.checkpointPassed : s.checkpointRetry}",
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    height: 1.55,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _retryCheckpoint,
            icon: const Icon(Icons.replay),
            label: Text(s.retryCheckpoint),
          ),
        ],
      ),
    );
  }
}
