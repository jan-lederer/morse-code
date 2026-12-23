import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_palette.dart';
import 'app_strings.dart';
import 'practice_goals.dart';

const _success = Color(0xFF648D78);

/// Today's goal, the week, rotating challenges, and the long-term level.
class GoalsOverview extends StatelessWidget {
  const GoalsOverview({
    super.key,
    required this.status,
    required this.dark,
    required this.onStart,
    required this.onEdit,
    required this.onChallenge,
    this.walkthroughKey,
  });
  final GoalStatus status;
  final bool dark;
  final VoidCallback onStart, onEdit;
  final ValueChanged<DailyChallenge> onChallenge;
  final GlobalKey? walkthroughKey;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final goal = KeyedSubtree(key: walkthroughKey, child: _goalCard(context));
      final challenges = _challengeCard(context);
      if (constraints.maxWidth < 760) {
        return Column(children: [goal, const SizedBox(height: 12), challenges]);
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: goal),
          const SizedBox(width: 16),
          Expanded(child: challenges),
        ],
      );
    },
  );

  Widget _goalCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.surfaceContainerLow;
    final muted = scheme.onSurfaceVariant;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(base, scheme.primary, .2)!, base],
          stops: const [0, .7],
        ),
        border: Border.all(color: scheme.primary.withValues(alpha: .32)),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('Daily goal'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.4,
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('edit-goals'),
                tooltip: tr('Edit goals'),
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _GoalRing(status: status, dark: dark),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      status.remainingToday == 0
                          ? tr('Daily goal reached')
                          : trf('{n} more to go', {'n': status.remainingToday}),
                      key: const ValueKey('goal-remaining'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          status.streak > 0
                              ? Icons.local_fire_department
                              : Icons.local_fire_department_outlined,
                          color: status.streak > 0 ? scheme.primary : muted,
                          size: 22,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            streakText(status.streak),
                            key: const ValueKey('goal-streak'),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (status.bestStreak > 0) ...[
                      const SizedBox(height: 3),
                      Text(
                        trf('Best: {n}', {'n': status.bestStreak}),
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              if (status.weekMet) ...[
                const Icon(Icons.check_circle, size: 16, color: _success),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  tr('This week'),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  trf('{n} of {total} goal days', {
                    'n': status.weekDays,
                    'total': status.weeklyGoal,
                  }),
                  key: const ValueKey('goal-week'),
                  textAlign: TextAlign.end,
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _week(context),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.arrow_forward_rounded, size: 19),
              label: Text(
                tr('Start a practice'),
                style: const TextStyle(fontFamily: 'Roboto'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _week(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Localized initials start on Sunday; the week here starts on Monday.
    final initials = MaterialLocalizations.of(context).narrowWeekdays;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 7; i++)
          Column(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: status.week[i]
                      ? scheme.primary
                      : scheme.onSurface.withValues(alpha: .06),
                  border: i == status.today.weekday - 1
                      ? Border.all(color: scheme.primary, width: 2)
                      : null,
                ),
                child: status.week[i]
                    ? Icon(Icons.check, size: 17, color: scheme.onPrimary)
                    : null,
              ),
              const SizedBox(height: 4),
              Text(
                initials[(i + 1) % 7],
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
      ],
    );
  }

  Widget _challengeCard(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
            child: Text(
              tr('Today’s challenges'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          for (final item in status.challenges) _challenge(context, item),
          Divider(height: 17, color: scheme.outlineVariant),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        trf('Level {n}', {'n': status.level}),
                        key: const ValueKey('goal-level'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        trf('{n} / {total} points', {
                          'n': status.levelPoints,
                          'total': status.levelSize,
                        }),
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _bar(context, status.levelPoints / status.levelSize),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _challenge(BuildContext context, ChallengeProgress item) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return InkWell(
      key: ValueKey('challenge-${item.challenge.id}'),
      onTap: () => onChallenge(item.challenge),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        child: Row(
          children: [
            Icon(
              item.done ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 20,
              color: item.done ? _success : muted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    trf(item.challenge.title, {'n': item.challenge.target}),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: item.done ? muted : null,
                    ),
                  ),
                  if (!item.done) ...[
                    const SizedBox(height: 7),
                    _bar(context, item.count / item.challenge.target),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              item.done
                  ? tr('Done')
                  : '${item.count} / ${item.challenge.target}',
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bar(BuildContext context, double value) => LinearProgressIndicator(
    value: value,
    minHeight: 5,
    borderRadius: BorderRadius.circular(4),
    backgroundColor: Theme.of(context).colorScheme.outlineVariant,
  );
}

class _GoalRing extends StatelessWidget {
  const _GoalRing({required this.status, required this.dark});
  final GoalStatus status;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label:
          '${tr('Today')}: ${status.todayCorrect} '
          '${trf('of {n}', {'n': status.dailyGoal})}',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 104,
        child: CustomPaint(
          painter: _RingPainter(
            status.todayFraction,
            status.remainingToday == 0 ? _success : morseAccentFor(dark),
            scheme.onSurface.withValues(alpha: .1),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${status.todayCorrect}',
                key: const ValueKey('goal-today'),
                style: const TextStyle(
                  fontSize: 30,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                trf('of {n}', {'n': status.dailyGoal}),
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.fraction, this.color, this.track);
  final double fraction;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 10.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint);
    if (fraction > 0) {
      paint.color = color;
      canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * fraction, false, paint);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.color != color || old.track != track;
}

/// A short banner that never blocks the Morse key or the answers.
class GoalCelebration extends StatelessWidget {
  const GoalCelebration({
    super.key,
    required this.messages,
    required this.dark,
  });
  final List<String> messages;
  final bool dark;

  @override
  Widget build(BuildContext context) => Positioned(
    top: MediaQuery.paddingOf(context).top + 8,
    left: 16,
    right: 16,
    child: IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, (value - 1) * 24),
            child: child,
          ),
        ),
        child: Center(
          child: Semantics(
            liveRegion: true,
            child: Material(
              key: const ValueKey('goal-celebration'),
              elevation: 6,
              color: morseAccentFor(dark),
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_fire_department,
                      size: 22,
                      color: morseAccentForegroundFor(dark),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        messages.join('\n'),
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.35,
                          fontWeight: FontWeight.w700,
                          color: morseAccentForegroundFor(dark),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
