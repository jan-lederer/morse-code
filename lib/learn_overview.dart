import 'package:flutter/material.dart';

import 'app_palette.dart';
import 'app_strings.dart';
import 'morse.dart';
import 'practice_content.dart';
import 'practice_controls.dart';
import 'progress_history.dart';

/// Long-term progress: what is mastered, how it is going, and where.
class LearnOverview extends StatefulWidget {
  const LearnOverview({
    super.key,
    required this.history,
    required this.examsPassed,
    required this.onPractice,
    required this.onExam,
    required this.dark,
    this.walkthroughMasteryKey,
  });
  final ProgressHistory history;
  final int examsPassed;
  final void Function(PracticeMode? mode, String? characters) onPractice;
  final VoidCallback onExam;
  final bool dark;
  final GlobalKey? walkthroughMasteryKey;
  @override
  State<LearnOverview> createState() => _LearnOverviewState();
}

class _LearnOverviewState extends State<LearnOverview> {
  ProgressPeriod _period = ProgressPeriod.week;

  Color get _accent => morseAccentFor(widget.dark);
  Color get _muted => Theme.of(context).colorScheme.onSurfaceVariant;

  Widget _card(String title, List<Widget> children) => SizedBox(
    width: double.infinity,
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(title),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            ...children,
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        tr('Your progress'),
        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 14),
      KeyedSubtree(key: widget.walkthroughMasteryKey, child: _mastery()),
      const SizedBox(height: 12),
      _statistics(),
      const SizedBox(height: 12),
      _modes(),
    ],
  );

  Widget _mastery() => _card('Mastery', [
    const SizedBox(height: 3),
    Text(
      trf('Strong characters fade after {n} days without practice.', {
        'n': ProgressHistory.refreshAfterDays,
      }),
      style: TextStyle(fontSize: 12, color: _muted),
    ),
    const SizedBox(height: 16),
    _masteryRow(
      'Letters & numbers',
      morse.keys.toList(),
      keyName: 'learn-character-mastery',
    ),
    const SizedBox(height: 16),
    _masteryRow(
      'Words',
      practiceWords,
      kind: 'word',
      keyName: 'learn-word-mastery',
    ),
    const SizedBox(height: 16),
    _masteryRow(
      'Sentences',
      practiceSentences,
      kind: 'sentence',
      keyName: 'learn-sentence-mastery',
    ),
    const SizedBox(height: 14),
    Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        for (final (level, label) in [
          (2, 'Strong'),
          (1, 'Learning'),
          (0, 'To learn'),
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.circle,
                size: 9,
                color: MasteryDistributionBar.colors[level],
              ),
              const SizedBox(width: 5),
              Text(tr(label), style: TextStyle(fontSize: 12, color: _muted)),
            ],
          ),
      ],
    ),
  ]);

  Widget _masteryRow(
    String title,
    List<String> items, {
    String? kind,
    required String keyName,
  }) {
    final counts = [0, 0, 0];
    var refresh = 0;
    for (final item in items) {
      counts[widget.history.masteryOf(item, kind: kind)]++;
      if (widget.history.needsRefresh(item, kind: kind)) refresh++;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                tr(title),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: Text(
                [
                  if (refresh > 0) trf('{n} to refresh', {'n': refresh}),
                  trf('{n} of {total} strong', {
                    'n': counts[2],
                    'total': items.length,
                  }),
                ].join(' · '),
                key: ValueKey('$keyName-summary'),
                textAlign: TextAlign.end,
                style: TextStyle(fontSize: 12, color: _muted),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        MasteryDistributionBar(
          key: ValueKey(keyName),
          counts: counts,
          dark: widget.dark,
        ),
      ],
    );
  }

  Widget _statistics() {
    final summary = widget.history.summary(period: _period);
    final weakest = summary.weakest.take(5).toList();
    return _card('Statistics', [
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<ProgressPeriod>(
          key: const ValueKey('statistics-period'),
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
          segments: [
            for (final period in ProgressPeriod.values)
              ButtonSegment(
                value: period,
                label: Text(tr(period.label), maxLines: 1),
              ),
          ],
          selected: {_period},
          onSelectionChanged: (value) => setState(() => _period = value.first),
        ),
      ),
      const SizedBox(height: 18),
      if (summary.attempts == 0)
        Text(
          tr('No answers in this period yet.'),
          style: TextStyle(fontSize: 13, color: _muted),
        )
      else
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _metric('Correct answers', '${summary.correct}'),
            _metric('Accuracy', '${summary.accuracy}%'),
            _metric('Active days', '${summary.activeDays}'),
          ],
        ),
      if (weakest.isNotEmpty) ...[
        const SizedBox(height: 18),
        Text(
          tr('Needs work'),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (letter, accuracy) in weakest)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: morseAccentSoftFor(widget.dark),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text.rich(
                  TextSpan(
                    text: letter,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: _accent,
                    ),
                    children: [
                      TextSpan(
                        text: '  $accuracy%',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: _muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    ]);
  }

  Widget _metric(String label, String value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          key: ValueKey('statistics-$label'),
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
        ),
        Text(tr(label), style: TextStyle(fontSize: 12, color: _muted)),
      ],
    ),
  );

  Widget _modes() {
    String result(bool sending) {
      final summary = ProgressSummary(
        widget.history.records
            .where((r) => r.mode.isSending == sending)
            .toList(),
      );
      return summary.attempts == 0
          ? tr('Not practised yet')
          : '${summary.accuracy}% · '
                '${trf('{n} answers', {'n': summary.attempts})}';
    }

    return _card('By practice mode', [
      const SizedBox(height: 6),
      _modeRow(
        'Listening',
        Icons.headphones_outlined,
        result(false),
        () => widget.onPractice(PracticeMode.type, alphabet),
      ),
      _modeRow(
        'Sending',
        Icons.touch_app_outlined,
        result(true),
        () => widget.onPractice(PracticeMode.send, alphabet),
      ),
      _modeRow(
        'Exam',
        Icons.assignment_outlined,
        trf('{n} passed', {'n': widget.examsPassed}),
        widget.onExam,
      ),
    ]);
  }

  Widget _modeRow(
    String title,
    IconData icon,
    String value,
    VoidCallback onTap,
  ) => InkWell(
    key: ValueKey('learn-mode-${title.toLowerCase()}'),
    borderRadius: BorderRadius.circular(10),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Icon(icon, size: 20, color: _accent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              tr(title),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(fontSize: 12, color: _muted),
            ),
          ),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right, size: 18, color: _muted),
        ],
      ),
    ),
  );
}
