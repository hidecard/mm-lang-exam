/// Mock exam: briefing, timed exam room (timer, navigator palette, flag,
/// guarded exit), submit, result + filtered review.
library;

import "dart:async";

import "package:flutter/material.dart";

import "design.dart";
import "logic.dart";
import "models.dart";
import "listening.dart" show ListeningMode;
import "question_view.dart";
import "strings.dart";
import "store.dart";

enum _ReviewFilter { all, wrong, blank, flagged }

class ExamScreen extends StatefulWidget {
  final AppState state;
  final MockExam mock;
  const ExamScreen({super.key, required this.state, required this.mock});

  @override
  State<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends State<ExamScreen> {
  late final List<Question> _questions;
  final Map<String, int> _answers = {};

  /// Listening replays per question (unlimited, but counted and shown).
  final Map<String, int> _playCounts = {};
  final Set<String> _flagged = {};
  int _index = 0;
  late int _secondsLeft;
  Timer? _timer;
  MockResult? _result;
  bool _reviewing = false;
  bool _started = false;
  bool _timeUp = false;
  int _elapsedAtSubmit = 0;
  _ReviewFilter _reviewFilter = _ReviewFilter.all;

  @override
  void initState() {
    super.initState();
    _questions = widget.state.mockQuestions(widget.mock);
    _secondsLeft = widget.mock.durationMin * 60;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    setState(() => _started = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _result != null) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) {
        _timeUp = true;
        _submit();
      }
    });
  }

  void _retake() {
    widget.state.tts.stop();
    setState(() {
      _answers.clear();
      _playCounts.clear();
      _flagged.clear();
      _index = 0;
      _result = null;
      _reviewing = false;
      _started = false;
      _timeUp = false;
      _reviewFilter = _ReviewFilter.all;
      _secondsLeft = widget.mock.durationMin * 60;
    });
  }

  void _submit() {
    if (_result != null) return;
    widget.state.tts.stop();
    _timer?.cancel();
    _elapsedAtSubmit =
        widget.mock.durationMin * 60 - _secondsLeft.clamp(0, 1 << 31);
    final r = scoreMock(_questions, _answers);
    for (final q in _questions) {
      final a = _answers[q.id];
      if (a != null) widget.state.recordAnswer(q, a == q.answerIndex);
    }
    widget.state.recordAttempt(widget.mock, r);
    setState(() => _result = r);
  }

  Future<void> _confirmSubmit() async {
    final s = widget.state.s;
    final unanswered = _questions.length - _answers.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.submit),
        content: Text(
          s.t(
            "မဖြေရသေး $unanswered ခု · အလံထောင် ${_flagged.length} ခု။ တင်သွင်းမလား?",
            "$unanswered unanswered · ${_flagged.length} flagged. Submit anyway?",
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.t("မတင်သေး", "Not yet")),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.submit),
          ),
        ],
      ),
    );
    if (ok == true) _submit();
  }

  Future<bool> _confirmLeave() async {
    final s = widget.state.s;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.leaveExamTitle),
        content: Text(s.leaveExamBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.stay),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.leave),
          ),
        ],
      ),
    );
    return ok == true;
  }

  bool get _inExam => _started && _result == null;

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    final track = widget.mock.track.isEmpty ? "korea" : widget.mock.track;
    if (_questions.isEmpty) {
      return TrackScope(
        track: track,
        child: Scaffold(
          appBar: AppBar(title: Text(widget.mock.title)),
          body: EmptyState(
            icon: Icons.assignment_outlined,
            title: s.noContent,
            actionLabel: s.back,
            actionIcon: Icons.arrow_back,
            onAction: () => Navigator.pop(context),
          ),
        ),
      );
    }
    return TrackScope(
      track: track,
      child: PopScope(
        canPop: !_inExam,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          if (await _confirmLeave() && context.mounted) {
            Navigator.pop(context);
          }
        },
        child: !_started
            ? _briefing(context)
            : (_result != null && !_reviewing)
            ? _resultView(context)
            : _examRoom(context),
      ),
    );
  }

  Widget _briefing(BuildContext context) {
    final s = widget.state.s;
    final mock = widget.mock;
    final palette = context.paletteFor(mock.track);
    return Scaffold(
      appBar: AppBar(title: Text(mock.title)),
      body: PageScroll(
        maxWidth: 720,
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
                    Icon(
                      Icons.assignment_outlined,
                      color: palette.identity,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        s.briefing,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          height: 1.4,
                          color: palette.onContainer,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (mock.format.isNotEmpty) MetaTag(label: mock.format),
                    MetaTag(
                      icon: Icons.quiz_outlined,
                      label: "${_questions.length} ${s.questions}",
                    ),
                    MetaTag(
                      icon: Icons.timer_outlined,
                      label: "${mock.durationMin} ${s.minutes}",
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (mock.sections.isNotEmpty) ...[
            SectionHeader(
              title: s.t("အပိုင်းများ", "Sections"),
              icon: Icons.view_list_outlined,
            ),
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < mock.sections.length; i++) ...[
                    if (i > 0) const Divider(indent: 16, endIndent: 16),
                    ListTile(
                      leading: Icon(
                        Icons.description_outlined,
                        color: palette.identity,
                      ),
                      title: Text(
                        mock.sections[i].name.isEmpty
                            ? "${s.t("အပိုင်း", "Section")} ${i + 1}"
                            : mock.sections[i].name,
                      ),
                      trailing: Text(
                        "${mock.sections[i].questionIds.length} ${s.questions}",
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          SectionHeader(
            title: s.t("စည်းကမ်းများ", "Rules"),
            icon: Icons.rule_outlined,
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final rule in [
                    s.t(
                      "Timer စပြီးလျှင် ရပ်မရပါ — အချိန်ပြည့်လျှင် အလိုအလျောက် တင်သွင်းမည်",
                      "The timer cannot be paused — it auto-submits at zero",
                    ),
                    s.t(
                      "အဖြေ ရှင်းချက်များကို တင်သွင်းပြီးမှသာ မြင်ရမည်",
                      "Explanations appear only after you submit",
                    ),
                    s.t(
                      "မေးခွန်းကို အလံထောင်၍ နောက်မှ ပြန်ကြည့်နိုင်သည်",
                      "Flag questions to revisit them before submitting",
                    ),
                    s.t(
                      "Listening: အသံကို မေးခွန်းတစ်ခုချင်း ဖွင့်နိုင်သည်၊ ပြန်ဖွင့်နိုင်သည် (အကြိမ်ရေ မှတ်ထားမည်)၊ script ကို အဖြေစစ်ချိန်မှ ကြည့်နိုင်မည်။ ဖုန်းတွင် voice မရှိလျှင် script ဖတ်၍ ဖြေနိုင်ကြောင်း ရှင်းရှင်း ပြမည်။",
                      "Listening: play each question's audio, replay allowed (plays are counted), script unlocks in review. If the phone has no voice installed, the script fallback is shown honestly.",
                    ),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.check_circle_outline,
                            size: 18,
                            color: palette.identity,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              rule,
                              style: const TextStyle(height: 1.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(s.disclaimerShort, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        maxWidth: 720,
        child: FilledButton.icon(
          onPressed: _start,
          icon: const Icon(Icons.play_arrow),
          label: Text(s.startExam),
        ),
      ),
    );
  }

  List<int> get _visibleIndices {
    if (!_reviewing) {
      return [for (var i = 0; i < _questions.length; i++) i];
    }
    return [
      for (var i = 0; i < _questions.length; i++)
        if (switch (_reviewFilter) {
          _ReviewFilter.all => true,
          _ReviewFilter.wrong =>
            _answers[_questions[i].id] != null &&
                _answers[_questions[i].id] != _questions[i].answerIndex,
          _ReviewFilter.blank => !_answers.containsKey(_questions[i].id),
          _ReviewFilter.flagged => _flagged.contains(_questions[i].id),
        })
          i,
    ];
  }

  Widget _examRoom(BuildContext context) {
    final s = widget.state.s;
    final track = widget.mock.track.isEmpty ? "korea" : widget.mock.track;
    final reviewing = _result != null;
    final visible = _visibleIndices;
    if (visible.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.mock.title)),
        body: Column(
          children: [
            _reviewFilterBar(context),
            Expanded(
              child: EmptyState(
                icon: Icons.filter_alt_off_outlined,
                title: s.noContent,
                actionLabel: s.all,
                onAction: () =>
                    setState(() => _reviewFilter = _ReviewFilter.all),
              ),
            ),
          ],
        ),
      );
    }
    if (!visible.contains(_index)) _index = visible.first;
    final q = _questions[_index];
    final posInVisible = visible.indexOf(_index);
    final sem = context.semantic;
    final timerColor = _secondsLeft < 120
        ? sem.wrong
        : _secondsLeft < 600
        ? sem.warning
        : null;

    final questionPane = Column(
      children: [
        if (reviewing) _reviewFilterBar(context),
        Expanded(
          child: PageScroll(
            maxWidth: 780,
            children: [
              ProgressHeader(
                current: _index + 1,
                total: _questions.length,
                trailing:
                    "${s.answered} ${_answers.length} · ${s.flagged} ${_flagged.length}",
              ),
              const SizedBox(height: 16),
              QuestionCard(
                key: ValueKey("${q.id}-$reviewing"),
                q: q,
                s: s,
                tts: widget.state.tts,
                ttsLanguageCode: widget.state.ttsLanguageFor(track),
                listeningMode: reviewing
                    ? ListeningMode.review
                    : ListeningMode.mock,
                playCount: _playCounts[q.id] ?? 0,
                onPlay: () => setState(
                  () => _playCounts[q.id] = (_playCounts[q.id] ?? 0) + 1,
                ),
                selected: _answers[q.id],
                showAnswer: reviewing,
                onSelect: reviewing
                    ? null
                    : (i) => setState(() => _answers[q.id] = i),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        BottomActionBar(
          maxWidth: 780,
          child: Row(
            children: [
              OutlinedButton(
                onPressed: posInVisible > 0
                    ? () => setState(() => _index = visible[posInVisible - 1])
                    : null,
                child: const Icon(Icons.arrow_back),
              ),
              const SizedBox(width: 8),
              if (!reviewing)
                OutlinedButton.icon(
                  onPressed: () => setState(() {
                    if (_flagged.contains(q.id)) {
                      _flagged.remove(q.id);
                    } else {
                      _flagged.add(q.id);
                    }
                  }),
                  icon: Icon(
                    _flagged.contains(q.id) ? Icons.flag : Icons.flag_outlined,
                  ),
                  label: Text(_flagged.contains(q.id) ? s.flagged : s.flag),
                  style: _flagged.contains(q.id)
                      ? OutlinedButton.styleFrom(
                          foregroundColor: sem.warning,
                          side: BorderSide(color: sem.warning, width: 1.6),
                        )
                      : null,
                ),
              const SizedBox(width: 8),
              Expanded(
                child: posInVisible < visible.length - 1
                    ? FilledButton.icon(
                        onPressed: () =>
                            setState(() => _index = visible[posInVisible + 1]),
                        icon: const Icon(Icons.arrow_forward),
                        label: Text(s.next),
                      )
                    : reviewing
                    ? FilledButton.icon(
                        onPressed: () => setState(() => _reviewing = false),
                        icon: const Icon(Icons.assessment_outlined),
                        label: Text(s.result),
                      )
                    : FilledButton.icon(
                        onPressed: _confirmSubmit,
                        icon: const Icon(Icons.send_outlined),
                        label: Text(s.submit),
                      ),
              ),
              if (!reviewing && posInVisible < visible.length - 1) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _confirmSubmit,
                  child: const Icon(Icons.send_outlined),
                ),
              ],
            ],
          ),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.mock.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (!reviewing)
            Center(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: timerColor?.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.timer_outlined, size: 18, color: timerColor),
                    const SizedBox(width: 5),
                    Text(
                      fmtClock(_secondsLeft),
                      style: TextStyle(
                        color: timerColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.grid_view_outlined),
            tooltip: s.questionPalette,
            onPressed: () => _showPalette(context),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, c) {
          if (isDesktopWidth(c.maxWidth)) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: questionPane),
                const VerticalDivider(width: 1),
                SizedBox(
                  width: 292,
                  child: _NavigatorPanel(
                    questions: _questions,
                    answers: _answers,
                    flagged: _flagged,
                    current: _index,
                    s: s,
                    onJump: (i) => setState(() => _index = i),
                  ),
                ),
              ],
            );
          }
          return questionPane;
        },
      ),
    );
  }

  Widget _reviewFilterBar(BuildContext context) {
    final s = widget.state.s;
    final counts = {
      _ReviewFilter.all: _questions.length,
      _ReviewFilter.wrong: _questions
          .where(
            (q) => _answers[q.id] != null && _answers[q.id] != q.answerIndex,
          )
          .length,
      _ReviewFilter.blank: _questions
          .where((q) => !_answers.containsKey(q.id))
          .length,
      _ReviewFilter.flagged: _flagged.length,
    };
    final labels = {
      _ReviewFilter.all: s.all,
      _ReviewFilter.wrong: s.wrong,
      _ReviewFilter.blank: s.unanswered,
      _ReviewFilter.flagged: s.flagged,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in _ReviewFilter.values) ...[
                  ChoiceChip(
                    label: Text("${labels[f]} (${counts[f]})"),
                    selected: _reviewFilter == f,
                    onSelected: (_) => setState(() => _reviewFilter = f),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showPalette(BuildContext context) {
    final s = widget.state.s;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.82,
          ),
          child: _NavigatorPanel(
            questions: _questions,
            answers: _answers,
            flagged: _flagged,
            current: _index,
            s: s,
            onJump: (i) {
              setState(() => _index = i);
              Navigator.pop(ctx);
            },
          ),
        ),
      ),
    );
  }

  Widget _resultView(BuildContext context) {
    final s = widget.state.s;
    final r = _result!;
    final palette = context.paletteFor(widget.mock.track);
    List<MapEntry<String, List<int>>> sorted(Map<String, List<int>> m) {
      final entries = m.entries.toList();
      entries.sort((a, b) {
        final fa = a.value[1] == 0 ? 0 : a.value[0] / a.value[1];
        final fb = b.value[1] == 0 ? 0 : b.value[0] / b.value[1];
        return fa.compareTo(fb);
      });
      return entries;
    }

    Widget breakdown(String title, Map<String, List<int>> data) {
      if (data.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: title, icon: Icons.bar_chart_outlined),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  for (final e in sorted(data)) ...[
                    Row(
                      children: [
                        Expanded(child: Text(e.key)),
                        Text(
                          "${e.value[0]} / ${e.value[1]} · "
                          "${e.value[1] == 0 ? 0 : (e.value[0] / e.value[1] * 100).round()}%",
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: e.value[1] == 0 ? 0 : e.value[0] / e.value[1],
                        minHeight: 7,
                        color: palette.identity,
                        backgroundColor: palette.identity.withValues(
                          alpha: 0.16,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(s.result)),
      body: PageScroll(
        maxWidth: 760,
        children: [
          if (_timeUp) ...[
            MessageBanner(
              icon: Icons.timer_off_outlined,
              text: s.timeUp,
              isError: true,
            ),
            const SizedBox(height: 14),
          ],
          Container(
            decoration: BoxDecoration(
              color: palette.container,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: palette.identity.withValues(alpha: 0.35),
              ),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                ProgressRing(
                  fraction: r.fraction,
                  size: 116,
                  color: palette.identity,
                ),
                const SizedBox(height: 14),
                Text(
                  "${r.correct} / ${r.total}",
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                    color: palette.onContainer,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  estimateLabel(r.fraction, s.mm),
                  textAlign: TextAlign.center,
                  style: TextStyle(height: 1.6, color: palette.onContainer),
                ),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    MetaTag(
                      icon: Icons.check_circle_outline,
                      label: "${s.answered} ${r.answered} / ${r.total}",
                    ),
                    MetaTag(
                      icon: Icons.timer_outlined,
                      label: "${s.timeUsed} ${fmtClock(_elapsedAtSubmit)}",
                    ),
                    MetaTag(
                      icon: Icons.flag_outlined,
                      label: "${s.flagged} ${_flagged.length}",
                    ),
                  ],
                ),
              ],
            ),
          ),
          breakdown(
            s.t(
              "အပိုင်းလိုက် (အားနည်းဆုံး အရင်)",
              "By section (weakest first)",
            ),
            r.bySection,
          ),
          breakdown(
            s.t(
              "အကြောင်းအရာလိုက် (အားနည်းဆုံး အရင်)",
              "By topic (weakest first)",
            ),
            r.byTopic,
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () => setState(() {
              _reviewing = true;
              _reviewFilter = _ReviewFilter.all;
              _index = 0;
            }),
            icon: const Icon(Icons.rate_review_outlined),
            label: Text(s.review),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _retake,
            icon: const Icon(Icons.replay),
            label: Text(s.retake),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back),
            label: Text(s.back),
          ),
          const SizedBox(height: 12),
          Text(s.disclaimerShort, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Question navigator: scrollable grid, answered/flagged/current states.
/// Used as a desktop side panel and a phone bottom sheet.
class _NavigatorPanel extends StatelessWidget {
  final List<Question> questions;
  final Map<String, int> answers;
  final Set<String> flagged;
  final int current;
  final S s;
  final ValueChanged<int> onJump;
  const _NavigatorPanel({
    required this.questions,
    required this.answers,
    required this.flagged,
    required this.current,
    required this.s,
    required this.onJump,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.trackPalette;
    final sem = context.semantic;
    final scheme = Theme.of(context).colorScheme;
    Widget legend(Color color, IconData icon, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(fontSize: 12.5, height: 1.4)),
      ],
    );
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            s.questionPalette,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            "${s.answered} ${answers.length} / ${questions.length} · "
            "${s.flagged} ${flagged.length}",
            style: TextStyle(
              height: 1.5,
              color: scheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: GridView.builder(
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 54,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: questions.length,
              itemBuilder: (context, i) {
                final q = questions[i];
                final answered = answers.containsKey(q.id);
                final isFlagged = flagged.contains(q.id);
                final isCurrent = i == current;
                return Semantics(
                  button: true,
                  label:
                      "${i + 1}"
                      "${answered ? ", ${s.answered}" : ""}"
                      "${isFlagged ? ", ${s.flagged}" : ""}",
                  child: Material(
                    color: answered
                        ? palette.identity
                        : scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => onJump(i),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isCurrent
                                ? palette.identity
                                : scheme.outlineVariant,
                            width: isCurrent ? 2.6 : 1,
                          ),
                        ),
                        child: Stack(
                          children: [
                            Center(
                              child: Text(
                                "${i + 1}",
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  height: 1.2,
                                  color: answered
                                      ? palette.onIdentity
                                      : scheme.onSurface,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            if (isFlagged)
                              Positioned(
                                top: 2,
                                right: 2,
                                child: Icon(
                                  Icons.flag,
                                  size: 13,
                                  color: sem.warning,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              legend(palette.identity, Icons.check_circle, s.answered),
              legend(sem.warning, Icons.flag, s.flagged),
              legend(
                scheme.onSurfaceVariant,
                Icons.circle_outlined,
                s.unanswered,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
