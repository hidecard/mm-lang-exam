/// Practice, vocabulary SRS, character practice, writing/speaking self-check.
library;

import "dart:async";
import "dart:io" show Directory, File;
import "dart:math";

import "package:flutter/material.dart";
import "package:flutter/services.dart" show HapticFeedback, LogicalKeyboardKey;
import "package:path_provider/path_provider.dart";

import "design.dart";
import "logic.dart";
import "models.dart";
import "question_view.dart";
import "store.dart";
import "tts.dart";

// --- Practice by topic/chapter, Check -> feedback -> Continue ---------------

class PracticeScreen extends StatefulWidget {
  final AppState state;
  final String track;
  final List<Question>? fixedQuestions; // wrong-book review
  final bool wrongReview;
  final bool embedded;
  final String? initialFilter;
  final VoidCallback? onOpenLicence;

  /// When set (from the 4-skill hub), practice is filtered to this skill.
  /// Free sample (both modes): first kFreePracticePerSkillLevel questions
  /// per skill-section per level; Pro unlocks all.
  final Skill? skill;
  const PracticeScreen({
    super.key,
    required this.state,
    required this.track,
    this.fixedQuestions,
    this.wrongReview = false,
    this.embedded = false,
    this.initialFilter,
    this.onOpenLicence,
    this.skill,
  });

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  String? _filter; // topic or chapter
  int _index = 0;
  int? _selected;
  bool _checked = false;
  bool _finished = false;
  final List<Question> _missed = [];
  int _correctCount = 0;
  int _answeredCount = 0;
  DateTime _startedAt = DateTime.now();
  List<Question>? _sessionOverride; // review-mistakes restart

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
  }

  List<Question> get _gated {
    final base = widget.state
        .questionsFor(widget.track)
        .where((q) => q.isMcq)
        .where((q) => widget.skill == null || skillOf(q) == widget.skill)
        .toList();
    return freePracticeQuestions(base, widget.state.licence, widget.track);
  }

  List<Question> get _questions {
    if (_sessionOverride != null) return _sessionOverride!;
    if (widget.fixedQuestions != null) return widget.fixedQuestions!;
    final gated = _gated;
    if (_filter == null) return gated;
    return gated
        .where((q) => q.topic == _filter || q.chapter == _filter)
        .toList();
  }

  void _resetSession() {
    _index = 0;
    _selected = null;
    _checked = false;
    _finished = false;
    _missed.clear();
    _correctCount = 0;
    _answeredCount = 0;
    _startedAt = DateTime.now();
  }

  void _check(Question q) {
    if (_selected == null || _checked) return;
    final correct = _selected == q.answerIndex;
    setState(() {
      _checked = true;
      _answeredCount++;
      if (correct) {
        _correctCount++;
      } else {
        _missed.add(q);
      }
    });
    HapticFeedback.lightImpact();
    if (widget.wrongReview) {
      widget.state.reviewWrong(q, correct);
    } else {
      widget.state.recordAnswer(q, correct);
    }
  }

  void _continue(int total) {
    widget.state.tts.stop();
    if (_index < total - 1) {
      setState(() {
        _index++;
        _selected = null;
        _checked = false;
      });
    } else {
      setState(() => _finished = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    final questions = _questions;
    final Widget body;
    if (questions.isEmpty) {
      body = EmptyState(
        icon: Icons.quiz_outlined,
        title: s.noContent,
        message: _filter != null
            ? s.t(
                "ဒီ filter အတွက် မေးခွန်း မရှိပါ (အခမဲ့ အကန့်အသတ် ဖြစ်နိုင်သည်)",
                "No questions for this filter (the free limit may apply)",
              )
            : null,
        actionLabel: _filter != null ? s.clearFilter : null,
        actionIcon: Icons.filter_alt_off_outlined,
        onAction: _filter != null
            ? () => setState(() {
                _filter = null;
                _sessionOverride = null;
                _resetSession();
              })
            : null,
      );
    } else if (_finished) {
      body = _summary(context, questions.length);
    } else {
      body = _session(context, questions);
    }
    if (widget.embedded) {
      return TrackScope(track: widget.track, child: body);
    }
    return TrackScope(
      track: widget.track,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.wrongReview
                ? s.wrongBook
                : widget.skill != null
                ? "${s.mm ? trackInfo(widget.track).nameMm : trackInfo(widget.track).nameEn} · ${skillName(widget.skill!, s)}"
                : "${s.mm ? trackInfo(widget.track).nameMm : trackInfo(widget.track).nameEn} · ${s.practice}",
          ),
        ),
        body: body,
      ),
    );
  }

  Widget _session(BuildContext context, List<Question> questions) {
    final s = widget.state.s;
    final q = questions[_index.clamp(0, questions.length - 1)];
    final correct = _selected == q.answerIndex;
    return CallbackShortcuts(
      bindings: {
        for (var i = 0; i < 4; i++)
          SingleActivator(
            [
              LogicalKeyboardKey.digit1,
              LogicalKeyboardKey.digit2,
              LogicalKeyboardKey.digit3,
              LogicalKeyboardKey.digit4,
            ][i],
          ): () =>
              _selectByKey(i, q),
        for (var i = 0; i < 4; i++)
          SingleActivator(
            [
              LogicalKeyboardKey.keyA,
              LogicalKeyboardKey.keyB,
              LogicalKeyboardKey.keyC,
              LogicalKeyboardKey.keyD,
            ][i],
          ): () =>
              _selectByKey(i, q),
        const SingleActivator(LogicalKeyboardKey.enter): () {
          if (!_checked) {
            _check(q);
          } else {
            _continue(questions.length);
          }
        },
      },
      child: Focus(
        autofocus: true,
        child: Column(
          children: [
            Expanded(
              child: PageScroll(
                maxWidth: 760,
                children: [
                  if (widget.fixedQuestions == null && _sessionOverride == null)
                    _filterBar(context),
                  if (!widget.state.unlocked(widget.track) &&
                      widget.fixedQuestions == null) ...[
                    const SizedBox(height: 10),
                    MessageBanner(
                      icon: Icons.lock_open_outlined,
                      text: s.t(
                        "အခမဲ့: skill/level တိုင်း ပထမ $kFreePracticePerSkillLevel မေးခွန်း · Pro: အားလုံး",
                        "Free: first $kFreePracticePerSkillLevel questions per skill & level · Pro: all",
                      ),
                      onTap: widget.onOpenLicence,
                    ),
                  ],
                  const SizedBox(height: 14),
                  ProgressHeader(
                    current: _index + 1,
                    total: questions.length,
                    trailing: _answeredCount == 0
                        ? null
                        : "${s.correct} $_correctCount / $_answeredCount",
                  ),
                  const SizedBox(height: 16),
                  QuestionCard(
                    key: ValueKey(q.id),
                    q: q,
                    s: s,
                    tts: widget.state.tts,
                    ttsLanguageCode: widget.state.ttsLanguageFor(widget.track),
                    selected: _selected,
                    showAnswer: _checked,
                    showExplanation: false,
                    onSelect: _checked
                        ? null
                        : (i) => setState(() => _selected = i),
                  ),
                  if (_checked) ...[
                    const SizedBox(height: 4),
                    FeedbackPanel(
                      correct: correct,
                      title: correct
                          ? s.correct
                          : "${s.wrong} — ${s.correct}: "
                                "${q.answerIndex < q.options.length ? q.options[q.answerIndex] : ""}",
                      explanation: q.explanationMm.isEmpty
                          ? null
                          : q.explanationMm,
                      explanationLabel: s.explanation,
                    ),
                    if (q.lessonUrl != null && q.lessonUrl!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      LinkRow(label: s.lesson, url: q.lessonUrl!, s: s),
                    ],
                  ],
                  const SizedBox(height: 8),
                ],
              ),
            ),
            BottomActionBar(
              maxWidth: 760,
              child: _checked
                  ? FilledButton.icon(
                      onPressed: () => _continue(questions.length),
                      icon: Icon(
                        _index < questions.length - 1
                            ? Icons.arrow_forward
                            : Icons.flag_outlined,
                      ),
                      label: Text(
                        _index < questions.length - 1
                            ? s.continueLabel
                            : s.finish,
                      ),
                    )
                  : FilledButton.icon(
                      onPressed: _selected == null ? null : () => _check(q),
                      icon: const Icon(Icons.check),
                      label: Text(s.check),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _selectByKey(int i, Question q) {
    if (_checked || i >= q.options.length) return;
    setState(() => _selected = i);
  }

  Widget _filterBar(BuildContext context) {
    final s = widget.state.s;
    final gated = _gated;
    final topics = <String, int>{};
    final chapters = <String, int>{};
    for (final q in gated) {
      if (q.topic.isNotEmpty) topics[q.topic] = (topics[q.topic] ?? 0) + 1;
      if (q.chapter.isNotEmpty) {
        chapters[q.chapter] = (chapters[q.chapter] ?? 0) + 1;
      }
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          label: Text("${s.all} (${gated.length})"),
          selected: _filter == null,
          onSelected: (_) => setState(() {
            _filter = null;
            _resetSession();
          }),
        ),
        if (topics.isNotEmpty)
          OutlinedButton.icon(
            onPressed: () => _pickFilter(context, s.topics, topics),
            icon: const Icon(Icons.topic_outlined, size: 18),
            label: Text("${s.topics} (${topics.length})"),
          ),
        if (chapters.isNotEmpty)
          OutlinedButton.icon(
            onPressed: () => _pickFilter(context, s.chapters, chapters),
            icon: const Icon(Icons.menu_book_outlined, size: 18),
            label: Text("${s.chapters} (${chapters.length})"),
          ),
        if (_filter != null)
          InputChip(
            label: Text(_filter!),
            selected: true,
            onDeleted: () => setState(() {
              _filter = null;
              _resetSession();
            }),
          ),
      ],
    );
  }

  Future<void> _pickFilter(
    BuildContext context,
    String title,
    Map<String, int> counts,
  ) async {
    final s = widget.state.s;
    final entries = counts.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        var query = "";
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final visible = entries
                .where(
                  (e) =>
                      query.isEmpty ||
                      e.key.toLowerCase().contains(query.toLowerCase()),
                )
                .toList();
            return SafeArea(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(ctx).height * 0.82,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(ctx).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            decoration: InputDecoration(
                              prefixIcon: const Icon(Icons.search),
                              hintText: s.search,
                              isDense: true,
                            ),
                            onChanged: (v) =>
                                setSheetState(() => query = v.trim()),
                          ),
                        ],
                      ),
                    ),
                    Flexible(
                      child: visible.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(s.noContent),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: visible.length,
                              itemBuilder: (ctx, i) {
                                final e = visible[i];
                                return ListTile(
                                  title: Text(e.key),
                                  trailing: MetaTag(label: "${e.value}"),
                                  selected: _filter == e.key,
                                  onTap: () => Navigator.pop(ctx, e.key),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (picked != null && mounted) {
      setState(() {
        _filter = picked;
        _sessionOverride = null;
        _resetSession();
      });
    }
  }

  Widget _summary(BuildContext context, int total) {
    final s = widget.state.s;
    final elapsed = DateTime.now().difference(_startedAt).inSeconds;
    final fraction = total == 0 ? 0.0 : _correctCount / total;
    return PageScroll(
      maxWidth: 640,
      children: [
        const SizedBox(height: 12),
        Center(
          child: Column(
            children: [
              Icon(
                fraction >= 0.7
                    ? Icons.emoji_events_outlined
                    : Icons.flag_outlined,
                size: 44,
                color: context.trackPalette.identity,
              ),
              const SizedBox(height: 12),
              Text(
                s.sessionDone,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 18),
              ProgressRing(fraction: fraction, size: 110),
            ],
          ),
        ),
        const SizedBox(height: 20),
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
                    icon: Icons.check_circle_outline,
                    value: "$_correctCount / $total",
                    label: s.correct,
                    color: context.semantic.correct,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: StatTile(
                    icon: Icons.percent_outlined,
                    value: "${(fraction * 100).round()}%",
                    label: s.accuracy,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: StatTile(
                    icon: Icons.timer_outlined,
                    value: fmtClock(elapsed),
                    label: s.timeUsed,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        if (_missed.isNotEmpty) ...[
          FilledButton.icon(
            onPressed: () => setState(() {
              _sessionOverride = List.of(_missed);
              _resetSession();
            }),
            icon: const Icon(Icons.replay),
            label: Text("${s.reviewMistakes} (${_missed.length})"),
          ),
          const SizedBox(height: 10),
        ],
        OutlinedButton.icon(
          onPressed: () => setState(() {
            _sessionOverride = null;
            _resetSession();
          }),
          icon: const Icon(Icons.restart_alt),
          label: Text(s.restart),
        ),
        if (!widget.embedded) ...[
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.check),
            label: Text(s.done),
          ),
        ],
        const SizedBox(height: 8),
      ],
    );
  }
}

// --- Vocabulary flashcards with SRS -------------------------------------------

class VocabScreen extends StatefulWidget {
  final AppState state;
  final String track;
  final VoidCallback? onOpenLicence;
  const VocabScreen({
    super.key,
    required this.state,
    required this.track,
    this.onOpenLicence,
  });

  @override
  State<VocabScreen> createState() => _VocabScreenState();
}

class _VocabScreenState extends State<VocabScreen> {
  int _index = 0;
  bool _flipped = false;
  bool _finished = false;
  late List<Vocab> _deck;
  final Map<Grade, int> _gradeCounts = {
    Grade.again: 0,
    Grade.good: 0,
    Grade.easy: 0,
  };

  @override
  void initState() {
    super.initState();
    _deck = _buildDeck();
  }

  List<Vocab> _buildDeck() {
    final all = widget.state.vocabFor(widget.track);
    final gated = <Vocab>[
      for (var i = 0; i < all.length; i++)
        if (canUseVocabItem(i, widget.state.licence, widget.track)) all[i],
    ];
    final now = DateTime.now();
    gated.sort((a, b) {
      final da = widget.state.vocabSrs[a.id]?.due ?? DateTime(2000);
      final db = widget.state.vocabSrs[b.id]?.due ?? DateTime(2000);
      final aDue = !da.isAfter(now), bDue = !db.isAfter(now);
      if (aDue != bDue) return aDue ? -1 : 1;
      return da.compareTo(db);
    });
    return gated;
  }

  void _grade(Vocab v, Grade g) {
    widget.state.tts.stop();
    widget.state.gradeVocab(v, g);
    setState(() {
      _gradeCounts[g] = (_gradeCounts[g] ?? 0) + 1;
      _flipped = false;
      if (_index < _deck.length - 1) {
        _index++;
      } else {
        _finished = true;
      }
    });
  }

  void _restart() {
    setState(() {
      _deck = _buildDeck();
      _index = 0;
      _flipped = false;
      _finished = false;
      _gradeCounts.updateAll((_, __) => 0);
    });
  }

  String _intervalLabel(Vocab v, Grade g) {
    final days = srsReview(
      widget.state.vocabSrs[v.id] ?? SrsState(),
      g,
    ).intervalDays;
    return "${days}d";
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    return TrackScope(
      track: widget.track,
      child: Scaffold(
        appBar: AppBar(title: Text(s.vocab)),
        body: _deck.isEmpty
            ? EmptyState(
                icon: Icons.style_outlined,
                title: s.noContent,
                message: s.t(
                  "Vocab pack ထည့်ပြီးမှ ပေါ်ပါမည်",
                  "Vocabulary appears when a vocab pack is added",
                ),
                actionLabel: s.back,
                actionIcon: Icons.arrow_back,
                onAction: () => Navigator.pop(context),
              )
            : _finished
            ? _summary(context)
            : _session(context),
      ),
    );
  }

  Widget _session(BuildContext context) {
    final s = widget.state.s;
    final v = _deck[_index];
    final palette = context.trackPalette;
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(
          child: PageScroll(
            maxWidth: 640,
            children: [
              ProgressHeader(
                current: _index + 1,
                total: _deck.length,
                trailing:
                    "${s.due}: ${widget.state.dueVocabCount(widget.track)}",
              ),
              if (!widget.state.unlocked(widget.track)) ...[
                const SizedBox(height: 10),
                MessageBanner(
                  icon: Icons.lock_open_outlined,
                  text: s.t(
                    "အခမဲ့: ပထမ $kFreeVocabPerTrack လုံး · Pro: အားလုံး",
                    "Free: first $kFreeVocabPerTrack words · Pro: all",
                  ),
                  onTap: widget.onOpenLicence,
                ),
              ],
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween(begin: 0.97, end: 1.0).animate(animation),
                    child: child,
                  ),
                ),
                child: Card(
                  key: ValueKey("${v.id}-$_flipped"),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _flipped = !_flipped),
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(minHeight: 300),
                      padding: const EdgeInsets.all(26),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (v.level.isNotEmpty || v.chapter.isNotEmpty)
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (v.level.isNotEmpty) MetaTag(label: v.level),
                                if (v.chapter.isNotEmpty)
                                  MetaTag(label: v.chapter),
                              ],
                            ),
                          const SizedBox(height: 14),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: SelectableText(
                                  v.word,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 38,
                                    fontWeight: FontWeight.w700,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                              SpeakButton(
                                text: v.word,
                                languageCode: widget.state.ttsLanguageFor(
                                  widget.track,
                                ),
                                tts: widget.state.tts,
                                s: s,
                              ),
                            ],
                          ),
                          if (v.reading.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              v.reading,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 17,
                                height: 1.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          if (!_flipped)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.touch_app_outlined,
                                  size: 19,
                                  color: palette.identity,
                                ),
                                const SizedBox(width: 8),
                                Flexible(child: Text(s.tapToReveal)),
                              ],
                            )
                          else ...[
                            Divider(color: scheme.outlineVariant),
                            const SizedBox(height: 14),
                            SelectableText(
                              v.meaningMm,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w600,
                                height: 1.55,
                              ),
                            ),
                            if (v.example.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: SelectableText(
                                      v.example,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        height: 1.6,
                                      ),
                                    ),
                                  ),
                                  SpeakButton(
                                    text: v.example,
                                    languageCode: widget.state.ttsLanguageFor(
                                      widget.track,
                                    ),
                                    tts: widget.state.tts,
                                    s: s,
                                  ),
                                ],
                              ),
                              if (v.exampleMm.isNotEmpty)
                                SelectableText(
                                  v.exampleMm,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    height: 1.6,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        BottomActionBar(
          maxWidth: 640,
          child: _flipped
              ? Row(
                  children: [
                    Expanded(
                      child: _gradeButton(
                        context,
                        v,
                        Grade.again,
                        s.again,
                        context.semantic.wrong,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _gradeButton(
                        context,
                        v,
                        Grade.good,
                        s.good,
                        palette.identity,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _gradeButton(
                        context,
                        v,
                        Grade.easy,
                        s.easy,
                        context.semantic.correct,
                      ),
                    ),
                  ],
                )
              : FilledButton.icon(
                  onPressed: () => setState(() => _flipped = true),
                  icon: const Icon(Icons.visibility_outlined),
                  label: Text(s.reveal),
                ),
        ),
      ],
    );
  }

  Widget _gradeButton(
    BuildContext context,
    Vocab v,
    Grade g,
    String label,
    Color color,
  ) {
    return OutlinedButton(
      onPressed: () => _grade(v, g),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color, width: 1.4),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700, height: 1.3),
          ),
          Text(
            _intervalLabel(v, g),
            style: const TextStyle(
              fontSize: 12,
              height: 1.3,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summary(BuildContext context) {
    final s = widget.state.s;
    final reviewed = _gradeCounts.values.fold(0, (a, b) => a + b);
    return PageScroll(
      maxWidth: 640,
      children: [
        const SizedBox(height: 12),
        Center(
          child: Column(
            children: [
              Icon(
                Icons.style_outlined,
                size: 44,
                color: context.trackPalette.identity,
              ),
              const SizedBox(height: 12),
              Text(
                s.sessionDone,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                "${s.reviewedCards}: $reviewed · ${s.due}: "
                "${widget.state.dueVocabCount(widget.track)}",
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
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
                    icon: Icons.replay,
                    value: "${_gradeCounts[Grade.again]}",
                    label: s.again,
                    color: context.semantic.wrong,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: StatTile(
                    icon: Icons.check_circle_outline,
                    value: "${_gradeCounts[Grade.good]}",
                    label: s.good,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: StatTile(
                    icon: Icons.bolt_outlined,
                    value: "${_gradeCounts[Grade.easy]}",
                    label: s.easy,
                    color: context.semantic.correct,
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _restart,
          icon: const Icon(Icons.restart_alt),
          label: Text(s.restart),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.check),
          label: Text(s.done),
        ),
      ],
    );
  }
}

// --- Kanji / character practice (recognition + reading) --------------------

class CharacterScreen extends StatefulWidget {
  final AppState state;
  final String track;
  const CharacterScreen({super.key, required this.state, required this.track});

  @override
  State<CharacterScreen> createState() => _CharacterScreenState();
}

class _CharacterScreenState extends State<CharacterScreen> {
  int _index = 0;
  int? _selected;
  bool _showReading = false;
  bool _finished = false;
  int _correctCount = 0;

  static const int _sessionLength = 20;

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    final vocab = widget.state
        .vocabFor(widget.track)
        .where((v) => v.word.isNotEmpty && v.meaningMm.isNotEmpty)
        .toList();
    return TrackScope(
      track: widget.track,
      child: Scaffold(
        appBar: AppBar(title: Text(s.characters)),
        body: vocab.length < 4
            ? EmptyState(
                icon: Icons.translate_outlined,
                title: s.noContent,
                actionLabel: s.back,
                actionIcon: Icons.arrow_back,
                onAction: () => Navigator.pop(context),
              )
            : _finished
            ? _summary(context, min(_sessionLength, vocab.length))
            : _body(context, vocab),
      ),
    );
  }

  Widget _body(BuildContext context, List<Vocab> vocab) {
    final s = widget.state.s;
    final total = min(_sessionLength, vocab.length);
    final v = vocab[_index % vocab.length];
    // Deterministic distractors from neighbouring vocab.
    final options = <Vocab>[v];
    var step = 1;
    while (options.length < 4 && step <= vocab.length) {
      final cand = vocab[(_index + step * 3) % vocab.length];
      if (!options.contains(cand)) options.add(cand);
      step++;
    }
    options.shuffle(Random(v.id.hashCode + _index));
    final answerIdx = options.indexOf(v);
    final revealed = _selected != null;
    return Column(
      children: [
        Expanded(
          child: PageScroll(
            maxWidth: 640,
            children: [
              ProgressHeader(
                current: _index + 1,
                total: total,
                trailing: "${s.correct} $_correctCount",
              ),
              const SizedBox(height: 14),
              Text(
                s.chooseMeaning,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(26),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: SelectableText(
                              v.word,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 52,
                                fontWeight: FontWeight.w700,
                                height: 1.3,
                              ),
                            ),
                          ),
                          SpeakButton(
                            text: v.word,
                            languageCode: widget.state.ttsLanguageFor(
                              widget.track,
                            ),
                            tts: widget.state.tts,
                            s: s,
                          ),
                        ],
                      ),
                      if (_showReading && v.reading.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          v.reading,
                          style: TextStyle(
                            fontSize: 17,
                            height: 1.5,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      TextButton.icon(
                        onPressed: () =>
                            setState(() => _showReading = !_showReading),
                        icon: Icon(
                          _showReading
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        label: Text(
                          _showReading ? s.hideReading : s.showReading,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              for (var i = 0; i < options.length; i++)
                OptionTile(
                  index: i,
                  text: options[i].meaningMm,
                  state: !revealed
                      ? OptionState.idle
                      : i == answerIdx
                      ? OptionState.correct
                      : i == _selected
                      ? OptionState.wrong
                      : OptionState.dimmed,
                  onTap: revealed
                      ? null
                      : () => setState(() {
                          _selected = i;
                          if (i == answerIdx) _correctCount++;
                        }),
                ),
              if (revealed)
                FeedbackPanel(
                  correct: _selected == answerIdx,
                  title: _selected == answerIdx
                      ? s.correct
                      : "${s.wrong} — ${s.correct}: ${v.meaningMm}",
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        BottomActionBar(
          maxWidth: 640,
          child: FilledButton.icon(
            onPressed: !revealed
                ? null
                : () => setState(() {
                    if (_index < total - 1) {
                      _index++;
                      _selected = null;
                      _showReading = false;
                    } else {
                      _finished = true;
                    }
                  }),
            icon: Icon(
              _index < total - 1 ? Icons.arrow_forward : Icons.flag_outlined,
            ),
            label: Text(_index < total - 1 ? s.next : s.finish),
          ),
        ),
      ],
    );
  }

  Widget _summary(BuildContext context, int total) {
    final s = widget.state.s;
    final fraction = total == 0 ? 0.0 : _correctCount / total;
    return PageScroll(
      maxWidth: 640,
      children: [
        const SizedBox(height: 12),
        Center(
          child: Column(
            children: [
              Icon(
                Icons.translate_outlined,
                size: 44,
                color: context.trackPalette.identity,
              ),
              const SizedBox(height: 12),
              Text(
                s.sessionDone,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 18),
              ProgressRing(fraction: fraction, size: 110),
              const SizedBox(height: 14),
              Text(
                "${s.correct} $_correctCount / $total · "
                "${s.accuracy} ${(fraction * 100).round()}%",
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () => setState(() {
            _index = 0;
            _selected = null;
            _showReading = false;
            _finished = false;
            _correctCount = 0;
          }),
          icon: const Icon(Icons.restart_alt),
          label: Text(s.restart),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.check),
          label: Text(s.done),
        ),
      ],
    );
  }
}

// --- English writing / speaking self-check ---------------------------------

class WritingSpeakingScreen extends StatefulWidget {
  final AppState state;
  final String track;
  final bool speaking;
  final VoidCallback? onOpenLicence;
  const WritingSpeakingScreen({
    super.key,
    required this.state,
    required this.track,
    required this.speaking,
    this.onOpenLicence,
  });

  @override
  State<WritingSpeakingScreen> createState() => _WritingSpeakingScreenState();
}

class _WritingSpeakingScreenState extends State<WritingSpeakingScreen> {
  int _index = 0;
  bool _revealed = false;
  bool _finished = false;
  final _text = TextEditingController();
  final Map<int, String> _drafts = {};
  final Set<int> _checks = {};
  int _seconds = 0;
  Timer? _timer;

  // Speaking recording (own voice, local file, self-check playback).
  final Map<int, String> _recordings = {}; // prompt index -> file path
  bool _recording = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  String? _recordError;

  @override
  void dispose() {
    _timer?.cancel();
    _recordTimer?.cancel();
    if (_recording) widget.state.recorder.cancel();
    widget.state.audioPlayer.stop();
    widget.state.tts.stop();
    _text.dispose();
    super.dispose();
  }

  Future<void> _toggleRecording() async {
    final s = widget.state.s;
    if (_recording) {
      _recordTimer?.cancel();
      final path = await widget.state.recorder.stop();
      if (!mounted) return;
      setState(() {
        _recording = false;
        if (path != null && path.isNotEmpty) _recordings[_index] = path;
      });
      return;
    }
    // Microphone permission is requested only here, on the record tap.
    final granted = await widget.state.recorder.hasPermission();
    if (!mounted) return;
    if (!granted) {
      setState(
        () => _recordError = s.t(
          "Microphone permission မပေးထားပါ — phone Settings > Apps > Mm Lang Exam > Permissions တွင် ခွင့်ပြုပါ။ Permission မရှိလည်း timer ဖြင့် ပြော၍ self-check လုပ်နိုင်သည်။",
          "Microphone permission not granted — allow it in phone Settings > Apps > Mm Lang Exam > Permissions. You can still speak with the timer and self-check.",
        ),
      );
      return;
    }
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory("${docs.path}/speaking");
      if (!await dir.exists()) await dir.create(recursive: true);
      final path =
          "${dir.path}/speaking-${widget.track}-$_index-"
          "${DateTime.now().millisecondsSinceEpoch}.m4a";
      await widget.state.audioPlayer.stop();
      await widget.state.tts.stop();
      await widget.state.recorder.start(path);
      if (!mounted) return;
      setState(() {
        _recording = true;
        _recordSeconds = 0;
        _recordError = null;
      });
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _recordSeconds++);
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _recordError = s.t(
          "အသံသွင်း၍ မရပါ — microphone စစ်ပြီး ထပ်ကြိုးစားပါ",
          "Could not start recording — check the microphone and try again",
        ),
      );
    }
  }

  Future<void> _togglePlayback() async {
    final path = _recordings[_index];
    if (path == null) return;
    if (widget.state.audioPlayer.playing.value) {
      await widget.state.audioPlayer.stop();
      return;
    }
    final ok = await widget.state.audioPlayer.play(path);
    if (!ok && mounted) {
      setState(
        () => _recordError = widget.state.s.t(
          "အသံဖိုင် ဖွင့်မရပါ — ထပ်သွင်းကြည့်ပါ",
          "Could not play the recording — try recording again",
        ),
      );
    }
  }

  Future<void> _deleteRecording() async {
    final path = _recordings.remove(_index);
    await widget.state.audioPlayer.stop();
    if (path != null) {
      try {
        await File(path).delete();
      } catch (_) {
        // Already gone; the UI state is what matters.
      }
    }
    if (mounted) setState(() {});
  }

  void _toggleTimer() {
    if (_timer?.isActive ?? false) {
      _timer?.cancel();
    } else {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _seconds++);
      });
    }
    setState(() {});
  }

  void _goTo(int index) {
    _drafts[_index] = _text.text;
    if (_recording) {
      _recordTimer?.cancel();
      widget.state.recorder.cancel();
      _recording = false;
    }
    widget.state.audioPlayer.stop();
    widget.state.tts.stop();
    setState(() {
      _index = index;
      _revealed = false;
      _checks.clear();
      _seconds = 0;
      _timer?.cancel();
      _text.text = _drafts[index] ?? "";
    });
  }

  int get _wordCount => _text.text.trim().isEmpty
      ? 0
      : _text.text.trim().split(RegExp(r"\s+")).length;

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    final allPrompts = widget.state
        .questionsFor(widget.track)
        .where(
          (q) => (widget.speaking ? q.isSpeaking : q.isWriting) && !q.isMcq,
        )
        .toList();
    // Same free rule as MCQ practice: first 10 per skill-section per level.
    final prompts = freePracticeQuestions(
      allPrompts,
      widget.state.licence,
      widget.track,
    );
    return TrackScope(
      track: widget.track,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.speaking
                ? s.t("Speaking", "Speaking")
                : s.t("Writing", "Writing"),
          ),
        ),
        body: prompts.isEmpty
            ? EmptyState(
                icon: widget.speaking
                    ? Icons.record_voice_over_outlined
                    : Icons.edit_note_outlined,
                title: s.noContent,
                actionLabel: s.back,
                actionIcon: Icons.arrow_back,
                onAction: () => Navigator.pop(context),
              )
            : _finished
            ? _summary(context, prompts.length)
            : _body(context, prompts),
      ),
    );
  }

  Widget _body(BuildContext context, List<Question> prompts) {
    final s = widget.state.s;
    final prompt = prompts[_index];
    final rubric = widget.speaking
        ? [
            s.t(
              "မေးခွန်းကို တိုက်ရိုက် ဖြေထားသည်",
              "Answered the question directly",
            ),
            s.t("အကြောင်းပြချက် / ဥပမာ ပေးထားသည်", "Gave reasons / examples"),
            s.t("ချိတ်ဆက်စကားလုံးများ သုံးထားသည်", "Used linking words"),
            s.t(
              "အသံထွက် ရှင်းလင်းသည် (ကိုယ်တိုင် စစ်)",
              "Pronunciation clear (self-check)",
            ),
          ]
        : [
            s.t("မေးခွန်းအားလုံး ဖြေထားသည်", "Answered all parts"),
            s.t("အပိုဒ်ခွဲထားသည်", "Clear paragraphs"),
            s.t("ဝေါဟာရ အမျိုးမျိုး သုံးထားသည်", "Varied vocabulary"),
            s.t("grammar အမှား ပြန်စစ်ထားသည်", "Checked grammar"),
          ];
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(
          child: PageScroll(
            maxWidth: 760,
            children: [
              MessageBanner(
                icon: Icons.info_outline,
                text: s.t(
                  "Self-check သာဖြစ်သည် — အမှန်တကယ် band score မပေးပါ။ ခန့်မှန်းအဆင့်သာ ကိုယ်တိုင် သတ်မှတ်ပါ။",
                  "Self-check only — this does not give a real band score. Any level you note is your own estimate.",
                ),
              ),
              if (!widget.state.unlocked(widget.track)) ...[
                const SizedBox(height: 10),
                MessageBanner(
                  icon: Icons.lock_open_outlined,
                  text: s.t(
                    "အခမဲ့: level တိုင်း ပထမ $kFreePracticePerSkillLevel ခု · Pro: အားလုံး",
                    "Free: first $kFreePracticePerSkillLevel per level · Pro: all",
                  ),
                  onTap: widget.onOpenLicence,
                ),
              ],
              const SizedBox(height: 14),
              ProgressHeader(current: _index + 1, total: prompts.length),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.trackPalette.container,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SelectableText(
                        prompt.prompt,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          height: 1.6,
                        ),
                      ),
                    ),
                    SpeakButton(
                      text: prompt.prompt,
                      languageCode: widget.state.ttsLanguageFor(widget.track),
                      tts: widget.state.tts,
                      s: s,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        iconSize: 34,
                        icon: Icon(
                          (_timer?.isActive ?? false)
                              ? Icons.pause_circle_outline
                              : Icons.play_circle_outline,
                        ),
                        tooltip: (_timer?.isActive ?? false)
                            ? s.t("ရပ်ရန်", "Pause")
                            : s.t("Timer စရန်", "Start timer"),
                        onPressed: _toggleTimer,
                      ),
                      Text(
                        fmtClock(_seconds),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.restart_alt),
                        tooltip: s.restart,
                        onPressed: () => setState(() {
                          _timer?.cancel();
                          _seconds = 0;
                        }),
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.speaking) ...[
                const SizedBox(height: 12),
                _recorderCard(context),
              ],
              if (!widget.speaking) ...[
                const SizedBox(height: 14),
                TextField(
                  controller: _text,
                  maxLines: 10,
                  minLines: 6,
                  decoration: InputDecoration(
                    hintText: s.t("ဒီမှာ ရေးပါ…", "Write here…"),
                    alignLabelWithHint: true,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.text_fields_outlined,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      s.t("စကားလုံး $_wordCount", "Words: $_wordCount"),
                      style: const TextStyle(
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
              SectionHeader(
                title: s.t("Rubric self-check", "Rubric self-check"),
                icon: Icons.checklist_outlined,
                trailing: MetaTag(
                  label: "${_checks.length} / ${rubric.length}",
                ),
              ),
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < rubric.length; i++) ...[
                      if (i > 0) const Divider(indent: 16, endIndent: 16),
                      CheckboxListTile(
                        value: _checks.contains(i),
                        title: Text(rubric[i]),
                        controlAffinity: ListTileControlAffinity.leading,
                        onChanged: (v) => setState(
                          () => v == true ? _checks.add(i) : _checks.remove(i),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () => setState(() => _revealed = !_revealed),
                icon: Icon(
                  _revealed
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                label: Text(
                  s.t("Model answer + ရှင်းချက်", "Model answer + notes"),
                ),
              ),
              if (_revealed) ...[
                const SizedBox(height: 12),
                if (_modelSpeechText(prompt) != null) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      onPressed: () => widget.state.tts.speak(
                        text: _modelSpeechText(prompt)!,
                        languageCode: widget.state.ttsLanguageFor(widget.track),
                      ),
                      icon: const Icon(Icons.volume_up_outlined),
                      label: Text(
                        s.t("Model answer နားထောင်ရန်", "Listen to model"),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: SelectableText(
                    prompt.explanationMm,
                    style: const TextStyle(height: 1.65),
                  ),
                ),
                if (prompt.lessonUrl != null &&
                    prompt.lessonUrl!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  LinkRow(label: s.lesson, url: prompt.lessonUrl!, s: s),
                ],
              ],
              const SizedBox(height: 8),
            ],
          ),
        ),
        BottomActionBar(
          maxWidth: 760,
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
                icon: const Icon(Icons.arrow_back),
                label: Text(s.previous),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () {
                    if (_index < prompts.length - 1) {
                      _goTo(_index + 1);
                    } else {
                      _drafts[_index] = _text.text;
                      _timer?.cancel();
                      setState(() => _finished = true);
                    }
                  },
                  icon: Icon(
                    _index < prompts.length - 1
                        ? Icons.arrow_forward
                        : Icons.flag_outlined,
                  ),
                  label: Text(_index < prompts.length - 1 ? s.next : s.finish),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// English model-answer text worth speaking aloud, or null when the
  /// explanation is Burmese guidance only (speaking prompts).
  String? _modelSpeechText(Question prompt) {
    var text = prompt.explanationMm;
    final marker = text.indexOf("Model answer:");
    if (marker >= 0) text = text.substring(marker + "Model answer:".length);
    // Cut at the first Burmese character: guidance after the model is
    // not part of the model answer.
    final burmese = text.indexOf(RegExp(r"[\u1000-\u109F]"));
    if (burmese >= 0) text = text.substring(0, burmese);
    text = text.trim();
    return text.length >= 40 ? text : null;
  }

  Widget _recorderCard(BuildContext context) {
    final s = widget.state.s;
    final scheme = Theme.of(context).colorScheme;
    final hasRecording = _recordings.containsKey(_index);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  _recording ? Icons.fiber_manual_record : Icons.mic_outlined,
                  color: _recording
                      ? context.semantic.wrong
                      : context.trackPalette.identity,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _recording
                        ? s.t(
                            "အသံသွင်းနေသည် ${fmtClock(_recordSeconds)}",
                            "Recording ${fmtClock(_recordSeconds)}",
                          )
                        : hasRecording
                        ? s.t(
                            "ကိုယ့်အသံ သွင်းပြီး — ပြန်နားထောင်၍ စစ်ပါ",
                            "Your recording is ready — play it back to self-check",
                          )
                        : s.t(
                            "ကိုယ့်အသံ သွင်း၍ ပြန်နားထောင်ရန်",
                            "Record your voice and play it back",
                          ),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              s.t(
                "အသံဖိုင်သည် ဖုန်းထဲမှာသာ ရှိသည်။ AI အမှတ်ပေးစနစ် မဟုတ်ပါ — rubric ဖြင့် ကိုယ်တိုင် စစ်ပါ။",
                "Recordings stay on this device. This is not AI scoring — self-check with the rubric.",
              ),
              style: TextStyle(
                fontSize: 13,
                height: 1.55,
                color: scheme.onSurfaceVariant,
              ),
            ),
            if (_recordError != null) ...[
              const SizedBox(height: 10),
              MessageBanner(
                icon: Icons.mic_off_outlined,
                text: _recordError!,
                isError: true,
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: _toggleRecording,
                  icon: Icon(_recording ? Icons.stop : Icons.mic),
                  label: Text(
                    _recording
                        ? s.t("ရပ်ရန်", "Stop")
                        : hasRecording
                        ? s.t("ထပ်သွင်းရန်", "Re-record")
                        : s.t("အသံသွင်းရန်", "Record"),
                  ),
                ),
                if (hasRecording && !_recording) ...[
                  ValueListenableBuilder<bool>(
                    valueListenable: widget.state.audioPlayer.playing,
                    builder: (context, playing, _) => OutlinedButton.icon(
                      onPressed: _togglePlayback,
                      icon: Icon(playing ? Icons.stop : Icons.play_arrow),
                      label: Text(
                        playing
                            ? s.t("ရပ်ရန်", "Stop")
                            : s.t("ပြန်နားထောင်ရန်", "Play back"),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _deleteRecording,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(s.t("ဖျက်ရန်", "Delete")),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary(BuildContext context, int total) {
    final s = widget.state.s;
    return PageScroll(
      maxWidth: 640,
      children: [
        const SizedBox(height: 12),
        Center(
          child: Column(
            children: [
              Icon(
                widget.speaking
                    ? Icons.record_voice_over_outlined
                    : Icons.edit_note_outlined,
                size: 44,
                color: context.trackPalette.identity,
              ),
              const SizedBox(height: 12),
              Text(
                s.sessionDone,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                s.t(
                  "Prompt $total ခု ပြီးပြီ (self-check)",
                  "$total prompt(s) done (self-check)",
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () => setState(() {
            _finished = false;
            _goTo(0);
          }),
          icon: const Icon(Icons.restart_alt),
          label: Text(s.restart),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.check),
          label: Text(s.done),
        ),
      ],
    );
  }
}
