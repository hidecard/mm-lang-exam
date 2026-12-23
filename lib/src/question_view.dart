/// Shared question rendering (mock + practice + review).
library;

import "package:flutter/material.dart";

import "listening.dart";
import "models.dart";
import "strings.dart";

class QuestionCard extends StatelessWidget {
  final Question q;
  final S s;
  final int? selected;
  final bool showAnswer;
  final ValueChanged<int>? onSelect;
  const QuestionCard({
    super.key,
    required this.q,
    required this.s,
    this.selected,
    this.showAnswer = false,
    this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 6, children: [
          if (q.section.isNotEmpty) Chip(label: Text(q.section)),
          if (q.level.isNotEmpty) Chip(label: Text(q.level)),
          if (q.topic.isNotEmpty) Chip(label: Text(q.topic)),
          if (q.chapter.isNotEmpty) Chip(label: Text(q.chapter)),
        ]),
        const SizedBox(height: 10),
        if (q.passage != null && q.passage!.isNotEmpty) ...[
          Card(
            color: scheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SelectableText(q.passage!),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (q.isListening) ...[
          ListeningPlayer(question: q, s: s),
          const SizedBox(height: 10),
        ],
        SelectableText(q.prompt,
            style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        for (var i = 0; i < q.options.length; i++)
          Card(
            color: showAnswer && i == q.answerIndex
                ? scheme.primaryContainer
                : showAnswer && i == selected && i != q.answerIndex
                    ? scheme.errorContainer
                    : null,
            child: ListTile(
              leading: CircleAvatar(child: Text("${i + 1}")),
              title: Text(q.options[i]),
              trailing: showAnswer && i == q.answerIndex
                  ? const Icon(Icons.check_circle)
                  : showAnswer && i == selected
                      ? const Icon(Icons.cancel)
                      : selected == i
                          ? const Icon(Icons.radio_button_checked)
                          : const Icon(Icons.radio_button_unchecked),
              onTap: onSelect == null ? null : () => onSelect!(i),
            ),
          ),
        if (showAnswer && q.explanationMm.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(s.explanation, style: Theme.of(context).textTheme.titleSmall),
          SelectableText(q.explanationMm),
        ],
        if (showAnswer && q.lessonUrl != null && q.lessonUrl!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.school, size: 18),
            const SizedBox(width: 6),
            Expanded(child: SelectableText("${s.lesson}: ${q.lessonUrl}")),
          ]),
        ],
      ],
    );
  }
}
