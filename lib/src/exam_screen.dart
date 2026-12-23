/// Mock exam: timer, question palette, flag, submit, result + review.
library;

import "dart:async";

import "package:flutter/material.dart";

import "logic.dart";
import "models.dart";
import "question_view.dart";
import "store.dart";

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
  final Set<String> _flagged = {};
  int _index = 0;
  late int _secondsLeft;
  Timer? _timer;
  MockResult? _result;
  bool _reviewing = false;

  @override
  void initState() {
    super.initState();
    _questions = widget.state.mockQuestions(widget.mock);
    _secondsLeft = widget.mock.durationMin * 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _result != null) return;
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) _submit();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _submit() {
    if (_result != null) return;
    _timer?.cancel();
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
        content: Text(unanswered > 0
            ? s.t("မဖြေရသေးသော မေးခွန်း $unanswered ခု ရှိပါသည်။ တင်သွင်းမလား?",
                "$unanswered unanswered. Submit anyway?")
            : s.t("တင်သွင်းမလား?", "Submit this mock?")),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(s.t("မတင်သေး", "Not yet"))),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(s.submit)),
        ],
      ),
    );
    if (ok == true) _submit();
  }

  void _palette() {
    final s = widget.state.s;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(s.t("မေးခွန်း ရွေးရန်", "Question palette"),
              style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < _questions.length; i++)
                InkWell(
                  onTap: () {
                    setState(() => _index = i);
                    Navigator.pop(ctx);
                  },
                  child: CircleAvatar(
                    backgroundColor: _flagged.contains(_questions[i].id)
                        ? Theme.of(ctx).colorScheme.tertiaryContainer
                        : _answers.containsKey(_questions[i].id)
                            ? Theme.of(ctx).colorScheme.primaryContainer
                            : null,
                    child: Text("${i + 1}"),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(s.t("အရောင်ပါ = ဖြေပြီး · အလံ = ပြန်ကြည့်ရန် မှတ်ထား",
              "Filled = answered · flagged = marked for review")),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.s;
    if (_questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.mock.title)),
        body: Center(child: Text(s.noContent)),
      );
    }
    if (_result != null && !_reviewing) return _resultView(context);
    final q = _questions[_index];
    final reviewing = _result != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.mock.title),
        actions: [
          if (!reviewing)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(children: [
                  const Icon(Icons.timer, size: 18),
                  const SizedBox(width: 4),
                  Text(fmtClock(_secondsLeft),
                      style: TextStyle(
                          color: _secondsLeft < 300
                              ? Theme.of(context).colorScheme.error
                              : null,
                          fontWeight: FontWeight.bold)),
                ]),
              ),
            ),
          IconButton(
              icon: const Icon(Icons.grid_view),
              tooltip: s.t("မေးခွန်း ရွေးရန်", "Palette"),
              onPressed: _palette),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          LinearProgressIndicator(
              value: _questions.isEmpty
                  ? 0
                  : _answers.length / _questions.length),
          const SizedBox(height: 8),
          Text("${_index + 1} / ${_questions.length} · "
              "${s.t("ဖြေပြီး", "answered")} ${_answers.length}"),
          const SizedBox(height: 12),
          QuestionCard(
            q: q,
            s: s,
            selected: _answers[q.id],
            showAnswer: reviewing,
            onSelect: reviewing
                ? null
                : (i) => setState(() => _answers[q.id] = i),
          ),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: _index > 0 ? () => setState(() => _index--) : null,
              icon: const Icon(Icons.arrow_back),
              label: Text(s.previous),
            ),
            OutlinedButton.icon(
              onPressed: reviewing
                  ? null
                  : () => setState(() {
                        if (_flagged.contains(q.id)) {
                          _flagged.remove(q.id);
                        } else {
                          _flagged.add(q.id);
                        }
                      }),
              icon: Icon(_flagged.contains(q.id) ? Icons.flag : Icons.flag_outlined),
              label: Text(s.flag),
            ),
            FilledButton.icon(
              onPressed: _index < _questions.length - 1
                  ? () => setState(() => _index++)
                  : null,
              icon: const Icon(Icons.arrow_forward),
              label: Text(s.next),
            ),
            if (!reviewing)
              FilledButton.icon(
                onPressed: _confirmSubmit,
                icon: const Icon(Icons.send),
                label: Text(s.submit),
              ),
          ]),
        ],
      ),
    );
  }

  Widget _resultView(BuildContext context) {
    final s = widget.state.s;
    final r = _result!;
    return Scaffold(
      appBar: AppBar(title: Text(s.result)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(children: [
                Text("${r.correct} / ${r.total}",
                    style: Theme.of(context).textTheme.displaySmall),
                Text(estimateLabel(r.fraction, s.mm)),
                Text(s.t("ဖြေခဲ့သည် ${r.answered} / ${r.total}",
                    "Answered ${r.answered} / ${r.total}")),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Text(s.t("အပိုင်းလိုက်", "By section"),
              style: Theme.of(context).textTheme.titleMedium),
          for (final e in r.bySection.entries)
            ListTile(
              leading: const Icon(Icons.pie_chart),
              title: Text(e.key),
              trailing: Text("${e.value[0]} / ${e.value[1]}"),
            ),
          Text(s.t("အကြောင်းအရာလိုက်", "By topic"),
              style: Theme.of(context).textTheme.titleMedium),
          for (final e in r.byTopic.entries)
            ListTile(
              leading: const Icon(Icons.topic),
              title: Text(e.key),
              trailing: Text("${e.value[0]} / ${e.value[1]}"),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => setState(() {
              _reviewing = true;
              _index = 0;
            }),
            icon: const Icon(Icons.rate_review),
            label: Text(s.review),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.home),
            label: Text(s.t("ပြန်သွားရန်", "Back")),
          ),
          const SizedBox(height: 12),
          Text(s.disclaimer),
        ],
      ),
    );
  }
}
