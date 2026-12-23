/// Practice, vocabulary SRS, character practice, writing/speaking self-check.
library;

import "dart:async";
import "dart:math";

import "package:flutter/material.dart";

import "logic.dart";
import "models.dart";
import "question_view.dart";
import "store.dart";

// --- Practice by topic/chapter, instant feedback ---------------------------

class PracticeScreen extends StatefulWidget {
  final AppState state;
  final String track;
  final List<Question>? fixedQuestions; // wrong-book review
  final bool wrongReview;
  const PracticeScreen({
    super.key,
    required this.state,
    required this.track,
    this.fixedQuestions,
    this.wrongReview = false,
  });

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  String? _filter; // topic or chapter
  int _index = 0;
  int? _selected;
  bool _revealed = false;

  List<Question> get _all {
    final base = widget.fixedQuestions ??
        widget.state
            .questionsFor(widget.track)
            .where((q) => q.isMcq)
            .toList();
    if (widget.fixedQuestions != null) return base;
    // Free gating by index in track (simple, honest).
    final gated = <Question>[];
    for (var i = 0; i < base.length; i++) {
      if (canUsePracticeItem(i, widget.state.licence, widget.track)) {
        gated.add(base[i]);
      }
    }
    if (_filter == null) return gated;
    return gated
        .where((q) => q.topic == _filter || q.chapter == _filter)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    final questions = _all;
    final filters = <String>{
      for (final q in widget.state.questionsFor(widget.track).where((q) => q.isMcq))
        if (q.topic.isNotEmpty) q.topic,
      for (final q in widget.state.questionsFor(widget.track).where((q) => q.isMcq))
        if (q.chapter.isNotEmpty) q.chapter,
    }.toList()
      ..sort();
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.wrongReview ? s.wrongBook : s.practice)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.fixedQuestions == null)
            Wrap(spacing: 6, runSpacing: 6, children: [
              ChoiceChip(
                label: Text(s.t("အားလုံး", "All")),
                selected: _filter == null,
                onSelected: (_) => setState(() {
                  _filter = null;
                  _index = 0;
                  _selected = null;
                  _revealed = false;
                }),
              ),
              for (final f in filters)
                ChoiceChip(
                  label: Text(f),
                  selected: _filter == f,
                  onSelected: (_) => setState(() {
                    _filter = f;
                    _index = 0;
                    _selected = null;
                    _revealed = false;
                  }),
                ),
            ]),
          const SizedBox(height: 12),
          if (!widget.state.unlocked(widget.track) &&
              widget.fixedQuestions == null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.lock_outline),
                title: Text(s.t(
                    "အခမဲ့: ပထမ $kFreePracticePerTrack မေးခွန်း · Pro: အားလုံး",
                    "Free: first $kFreePracticePerTrack questions · Pro: all")),
              ),
            ),
          if (questions.isEmpty)
            Padding(
                padding: const EdgeInsets.all(24),
                child: Center(child: Text(s.noContent)))
          else ...[
            Text("${_index + 1} / ${questions.length}"),
            const SizedBox(height: 8),
            QuestionCard(
              q: questions[_index],
              s: s,
              selected: _selected,
              showAnswer: _revealed,
              onSelect: _revealed
                  ? null
                  : (i) {
                      final q = questions[_index];
                      setState(() {
                        _selected = i;
                        _revealed = true;
                      });
                      if (widget.wrongReview) {
                        widget.state.reviewWrong(q, i == q.answerIndex);
                      } else {
                        widget.state.recordAnswer(q, i == q.answerIndex);
                      }
                    },
            ),
            if (_revealed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _selected == questions[_index].answerIndex
                      ? s.correct
                      : s.wrong,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _index < questions.length - 1
                  ? () => setState(() {
                        _index++;
                        _selected = null;
                        _revealed = false;
                      })
                  : null,
              icon: const Icon(Icons.arrow_forward),
              label: Text(s.next),
            ),
          ],
        ],
      ),
    );
  }
}

// --- Vocabulary flashcards with SRS ----------------------------------------

class VocabScreen extends StatefulWidget {
  final AppState state;
  final String track;
  const VocabScreen({super.key, required this.state, required this.track});

  @override
  State<VocabScreen> createState() => _VocabScreenState();
}

class _VocabScreenState extends State<VocabScreen> {
  int _index = 0;
  bool _flipped = false;
  late final List<Vocab> _deckCache = _buildDeck();

  List<Vocab> get _deck => _deckCache;

  List<Vocab> _buildDeck() {
    final all = widget.state.vocabFor(widget.track);
    final gated = <Vocab>[];
    for (var i = 0; i < all.length; i++) {
      if (canUseVocabItem(i, widget.state.licence, widget.track)) {
        gated.add(all[i]);
      }
    }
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

  void _grade(Vocab v, Grade g, int total) {
    widget.state.gradeVocab(v, g);
    setState(() {
      _flipped = false;
      if (_index < total - 1) _index++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    final deck = _deck;
    return Scaffold(
      appBar: AppBar(title: Text(s.vocab)),
      body: deck.isEmpty
          ? Center(child: Text(s.noContent))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text("${s.due}: ${widget.state.dueVocabCount(widget.track)} · "
                    "${_index + 1} / ${deck.length}"),
                if (!widget.state.unlocked(widget.track))
                  Text(s.t("အခမဲ့: ပထမ $kFreeVocabPerTrack လုံး · Pro: အားလုံး",
                      "Free: first $kFreeVocabPerTrack words · Pro: all")),
                const SizedBox(height: 12),
                Card(
                  child: InkWell(
                    onTap: () => setState(() => _flipped = !_flipped),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(children: [
                        Text(deck[_index].word,
                            style: Theme.of(context).textTheme.displaySmall),
                        if (deck[_index].reading.isNotEmpty)
                          Text(deck[_index].reading,
                              style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 16),
                        if (!_flipped)
                          Text(s.t("အဓိပ္ပာယ် ကြည့်ရန် နှိပ်ပါ", "Tap to reveal meaning"))
                        else ...[
                          Text(deck[_index].meaningMm,
                              style: Theme.of(context).textTheme.titleLarge),
                          if (deck[_index].example.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            SelectableText(deck[_index].example),
                            SelectableText(deck[_index].exampleMm),
                          ],
                        ],
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_flipped)
                  Wrap(spacing: 8, alignment: WrapAlignment.center, children: [
                    OutlinedButton(
                        onPressed: () => _grade(deck[_index], Grade.again, deck.length),
                        child: Text(s.again)),
                    FilledButton(
                        onPressed: () => _grade(deck[_index], Grade.good, deck.length),
                        child: Text(s.good)),
                    FilledButton.tonal(
                        onPressed: () => _grade(deck[_index], Grade.easy, deck.length),
                        child: Text(s.easy)),
                  ]),
              ],
            ),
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

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    final vocab = widget.state
        .vocabFor(widget.track)
        .where((v) => v.word.isNotEmpty && v.meaningMm.isNotEmpty)
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(s.characters)),
      body: vocab.length < 4
          ? Center(child: Text(s.noContent))
          : _body(context, vocab),
    );
  }

  Widget _body(BuildContext context, List<Vocab> vocab) {
    final s = widget.state.s;
    final v = vocab[_index % vocab.length];
    // Deterministic distractors from neighbouring vocab.
    final options = <Vocab>[v];
    var step = 1;
    while (options.length < 4 && step <= vocab.length) {
      final cand = vocab[(_index + step * 3) % vocab.length];
      if (!options.contains(cand)) options.add(cand);
      step++;
    }
    final rng = Random(v.id.hashCode);
    options.shuffle(rng);
    final answerIdx = options.indexOf(v);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(s.t("အဓိပ္ပာယ် မှန်တာ ရွေးပါ", "Choose the correct meaning")),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              Text(v.word, style: Theme.of(context).textTheme.displayMedium),
              if (_showReading && v.reading.isNotEmpty) Text(v.reading),
              TextButton.icon(
                onPressed: () => setState(() => _showReading = !_showReading),
                icon: const Icon(Icons.visibility),
                label: Text(s.t("အသံထွက် / reading", "Reading")),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < options.length; i++)
          Card(
            color: _selected != null && i == answerIdx
                ? Theme.of(context).colorScheme.primaryContainer
                : _selected == i
                    ? Theme.of(context).colorScheme.errorContainer
                    : null,
            child: ListTile(
              title: Text(options[i].meaningMm),
              onTap: _selected != null
                  ? null
                  : () => setState(() => _selected = i),
            ),
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => setState(() {
            _index++;
            _selected = null;
            _showReading = false;
          }),
          icon: const Icon(Icons.arrow_forward),
          label: Text(s.next),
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
  const WritingSpeakingScreen({
    super.key,
    required this.state,
    required this.track,
    required this.speaking,
  });

  @override
  State<WritingSpeakingScreen> createState() => _WritingSpeakingScreenState();
}

class _WritingSpeakingScreenState extends State<WritingSpeakingScreen> {
  int _index = 0;
  bool _revealed = false;
  final _text = TextEditingController();
  final Set<int> _checks = {};
  int _seconds = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _toggleTimer() {
    if (_timer?.isActive ?? false) {
      _timer?.cancel();
      setState(() {});
    } else {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() => _seconds++);
      });
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    final prompts = widget.state
        .questionsFor(widget.track)
        .where((q) => widget.speaking ? q.isSpeaking : q.isWriting)
        .toList();
    final rubric = widget.speaking
        ? [
            s.t("မေးခွန်းကို တိုက်ရိုက် ဖြေထားသည်", "Answered the question directly"),
            s.t("အကြောင်းပြချက် / ဥပမာ ပေးထားသည်", "Gave reasons / examples"),
            s.t("ချိတ်ဆက်စကားလုံးများ သုံးထားသည်", "Used linking words"),
            s.t("အသံထွက် ရှင်းလင်းသည် (ကိုယ်တိုင် စစ်)", "Pronunciation clear (self-check)"),
          ]
        : [
            s.t("မေးခွန်းအားလုံး ဖြေထားသည်", "Answered all parts"),
            s.t("အပိုဒ်ခွဲထားသည်", "Clear paragraphs"),
            s.t("ဝေါဟာရ အမျိုးမျိုး သုံးထားသည်", "Varied vocabulary"),
            s.t("grammar အမှား ပြန်စစ်ထားသည်", "Checked grammar"),
          ];
    return Scaffold(
      appBar: AppBar(title: Text(widget.speaking ? s.speaking : s.writing)),
      body: prompts.isEmpty
          ? Center(child: Text(s.noContent))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(s.t(
                        "Self-check သာဖြစ်သည် — အမှန်တကယ် band score မပေးပါ။ ခန့်မှန်းအဆင့်သာ ကိုယ်တိုင် သတ်မှတ်ပါ။",
                        "Self-check only — this does not give a real band score. Any level you note is your own estimate.")),
                  ),
                ),
                const SizedBox(height: 12),
                Text("${_index + 1} / ${prompts.length}"),
                const SizedBox(height: 8),
                SelectableText(prompts[_index].prompt,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                Row(children: [
                  IconButton(
                    icon: Icon((_timer?.isActive ?? false)
                        ? Icons.pause_circle
                        : Icons.play_circle),
                    onPressed: _toggleTimer,
                  ),
                  Text(fmtClock(_seconds)),
                  const SizedBox(width: 12),
                  if (widget.speaking)
                    Expanded(
                      child: Text(s.t(
                          "အသံသွင်းစနစ် (mic) V1 engine တွင် မပါသေးပါ — timer ဖြင့် ပြော၍ ကိုယ်တိုင် စစ်ပါ",
                          "Microphone recording is not in the V1 engine yet — speak with the timer and self-check")),
                    ),
                ]),
                if (!widget.speaking) ...[
                  TextField(
                    controller: _text,
                    maxLines: 10,
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      hintText: s.t("ဒီမှာ ရေးပါ…", "Write here…"),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 6),
                  Text(s.t(
                      "စကားလုံး ${_text.text.trim().isEmpty ? 0 : _text.text.trim().split(RegExp(r"\s+")).length}",
                      "Words: ${_text.text.trim().isEmpty ? 0 : _text.text.trim().split(RegExp(r"\s+")).length}")),
                ],
                const SizedBox(height: 12),
                Text(s.t("Rubric self-check", "Rubric self-check"),
                    style: Theme.of(context).textTheme.titleMedium),
                for (var i = 0; i < rubric.length; i++)
                  CheckboxListTile(
                    value: _checks.contains(i),
                    title: Text(rubric[i]),
                    onChanged: (v) => setState(
                        () => v == true ? _checks.add(i) : _checks.remove(i)),
                  ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () => setState(() => _revealed = !_revealed),
                  icon: const Icon(Icons.visibility),
                  label: Text(s.t("Model answer + ရှင်းချက်", "Model answer + notes")),
                ),
                if (_revealed) ...[
                  const SizedBox(height: 10),
                  SelectableText(prompts[_index].explanationMm),
                  if (prompts[_index].lessonUrl != null)
                    SelectableText("${s.lesson}: ${prompts[_index].lessonUrl}"),
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _index < prompts.length - 1
                      ? () => setState(() {
                            _index++;
                            _revealed = false;
                            _checks.clear();
                            _seconds = 0;
                            _text.clear();
                          })
                      : null,
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(s.next),
                ),
              ],
            ),
    );
  }
}
