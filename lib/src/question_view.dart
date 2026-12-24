/// Shared question rendering (mock + practice + review).
library;

import "package:flutter/material.dart";

import "design.dart";
import "listening.dart";
import "models.dart";
import "strings.dart";
import "tts.dart";

class QuestionCard extends StatefulWidget {
  final Question q;
  final S s;
  final int? selected;
  final bool showAnswer;

  /// Practice shows its own feedback panel; exam review shows the
  /// explanation inside the card.
  final bool showExplanation;
  final ValueChanged<int>? onSelect;

  /// Audio wiring for listening questions (fake TTS in tests).
  final TtsService? tts;
  final String? ttsLanguageCode;
  final ListeningMode listeningMode;
  final int? playCount;
  final VoidCallback? onPlay;
  const QuestionCard({
    super.key,
    required this.q,
    required this.s,
    this.selected,
    this.showAnswer = false,
    this.showExplanation = true,
    this.onSelect,
    this.tts,
    this.ttsLanguageCode,
    this.listeningMode = ListeningMode.practice,
    this.playCount,
    this.onPlay,
  });

  @override
  State<QuestionCard> createState() => _QuestionCardState();
}

class _QuestionCardState extends State<QuestionCard> {
  bool _passageExpanded = false;

  @override
  Widget build(BuildContext context) {
    final q = widget.q;
    final s = widget.s;
    final scheme = Theme.of(context).colorScheme;
    final passage = q.passage ?? "";
    final longPassage = passage.length > 320;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            if (q.section.isNotEmpty) MetaTag(label: q.section),
            if (q.level.isNotEmpty) MetaTag(label: q.level),
            if (q.topic.isNotEmpty) MetaTag(label: q.topic),
            if (q.chapter.isNotEmpty) MetaTag(label: q.chapter),
          ],
        ),
        const SizedBox(height: 12),
        if (passage.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.article_outlined,
                      size: 18,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      s.t("စာပိုဒ်", "Passage"),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SelectableText(
                  longPassage && !_passageExpanded
                      ? "${passage.substring(0, 320)}…"
                      : passage,
                  style: const TextStyle(fontSize: 15.5, height: 1.65),
                ),
                if (longPassage)
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _passageExpanded = !_passageExpanded),
                    icon: Icon(
                      _passageExpanded ? Icons.expand_less : Icons.expand_more,
                    ),
                    label: Text(
                      _passageExpanded
                          ? s.t("ချုံ့ရန်", "Show less")
                          : s.t("အကုန် ဖတ်ရန်", "Read full passage"),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (q.isListening) ...[
          ListeningPlayer(
            key: ValueKey("listening-${q.id}-${widget.listeningMode.name}"),
            question: q,
            s: s,
            tts: widget.tts,
            languageCode: widget.ttsLanguageCode,
            mode: widget.listeningMode,
            playCount: widget.playCount,
            onPlay: widget.onPlay,
          ),
          const SizedBox(height: 12),
        ],
        SelectableText(
          q.prompt,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            height: 1.55,
          ),
        ),
        const SizedBox(height: 14),
        for (var i = 0; i < q.options.length; i++)
          OptionTile(
            index: i,
            text: q.options[i],
            state: _optionState(i),
            onTap: widget.onSelect == null ? null : () => widget.onSelect!(i),
          ),
        if (widget.showAnswer &&
            widget.showExplanation &&
            q.explanationMm.isNotEmpty) ...[
          const SizedBox(height: 4),
          FeedbackPanel(
            correct: widget.selected == q.answerIndex,
            title: widget.selected == null
                ? s.t("အဖြေ မရွေးခဲ့ပါ", "No answer chosen")
                : widget.selected == q.answerIndex
                ? s.correct
                : s.wrong,
            explanation: q.explanationMm,
            explanationLabel: s.explanation,
          ),
        ],
        if (widget.showAnswer &&
            q.lessonUrl != null &&
            q.lessonUrl!.isNotEmpty) ...[
          const SizedBox(height: 12),
          LinkRow(label: s.lesson, url: q.lessonUrl!, s: s),
        ],
      ],
    );
  }

  OptionState _optionState(int i) {
    final q = widget.q;
    if (!widget.showAnswer) {
      return widget.selected == i ? OptionState.selected : OptionState.idle;
    }
    if (i == q.answerIndex) return OptionState.correct;
    if (i == widget.selected) return OptionState.wrong;
    return OptionState.dimmed;
  }
}
