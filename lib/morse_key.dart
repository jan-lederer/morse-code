import 'package:flutter/material.dart';

import 'app_palette.dart';
import 'app_strings.dart';

/// What happened with the letter that was just finished.
enum LetterOutcome {
  /// Accepted; the next letter can start right away.
  accepted('Start the next letter'),

  /// The answer is complete; Practice moves on by itself.
  complete('Next one coming up…'),
  retry('Try again');

  const LetterOutcome(this.next);
  final String next;
}

/// The letter being keyed, and whether it is still open or already finished.
class LetterProgress {
  const LetterProgress({
    this.code = '',
    this.pause = Duration.zero,
    this.countdown = 0,
    this.finished = '',
    this.outcome = LetterOutcome.accepted,
  });

  /// Signals of the open letter; empty when no letter is open.
  final String code;

  /// Silence that finishes the letter. [countdown] changes on every restart.
  final Duration pause;
  final int countdown;

  /// The letter that was just finished, shown briefly.
  final String finished;
  final LetterOutcome outcome;

  static const doneColor = Color(0xFF3F6B55), retryColor = Color(0xFFB04A3A);
}

/// Shared touch key for the tree and practice views.
class MorseKey extends StatelessWidget {
  final bool dark, pressed, holdDash, keyboardHint;
  final LetterProgress progress;
  final PointerDownEventListener onDown;
  final PointerUpEventListener onUp;
  final PointerCancelEventListener onCancel;
  const MorseKey({
    super.key,
    required this.dark,
    required this.pressed,
    required this.holdDash,
    required this.onDown,
    required this.onUp,
    required this.onCancel,
    this.progress = const LetterProgress(),
    this.keyboardHint = false,
  });
  Color get accent => morseAccentFor(dark);
  Color get ink => dark ? const Color(0xFFF1F5FA) : const Color(0xFF172235);
  Color get muted => dark ? const Color(0xFFB6C3D4) : const Color(0xFF56657B);
  Color get soft => morseAccentSoftFor(dark);
  Text label(
    String text, {
    double size = 12,
    Color? color,
    FontWeight weight = FontWeight.w400,
  }) => Text(
    tr(text),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: size, color: color ?? ink, fontWeight: weight),
  );
  @override
  Widget build(BuildContext context) {
    final finished = !pressed && progress.finished.isNotEmpty;
    final open = !pressed && !finished && progress.code.isNotEmpty;
    final fill = finished
        ? (progress.outcome == LetterOutcome.retry
              ? LetterProgress.retryColor
              : LetterProgress.doneColor)
        : pressed
        ? accent
        : soft;
    final foreground = finished
        ? Colors.white
        : pressed
        ? morseAccentForegroundFor(dark)
        : null;
    final title = pressed
        ? (holdDash ? 'Keep holding…' : 'Make your signal')
        : finished
        ? 'Letter finished'
        : open
        ? 'Keep going or pause'
        : 'Tap. Hold. Connect.';
    return Semantics(
      label: finished
          ? '${progress.finished}. ${tr('Letter finished')}. ${tr(progress.outcome.next)}'
          : tr('Morse key. Tap for dot. Hold for dash.'),
      liveRegion: finished,
      button: true,
      child: Listener(
        onPointerDown: onDown,
        onPointerUp: onUp,
        onPointerCancel: onCancel,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: AnimatedContainer(
            key: const ValueKey('touch-morse-key'),
            duration: const Duration(milliseconds: 90),
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: fill,
              border: Border.all(
                color: finished ? fill : accent.withValues(alpha: .5),
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                LayoutBuilder(
                  builder: (context, bounds) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (finished)
                        Icon(
                          progress.outcome == LetterOutcome.retry
                              ? Icons.close
                              : Icons.check,
                          size: bounds.maxHeight < 65 ? 28 : 40,
                          color: foreground,
                        )
                      else
                        label(
                          pressed ? (holdDash ? '−' : '·') : '· −',
                          size: bounds.maxHeight < 65 ? 28 : 40,
                          color: foreground ?? accent,
                          weight: FontWeight.w500,
                        ),
                      const SizedBox(width: 17),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            label(
                              title,
                              size: 13,
                              color: foreground ?? ink,
                              weight: FontWeight.w600,
                            ),
                            if (bounds.maxHeight >= 50) ...[
                              const SizedBox(height: 5),
                              label(
                                finished
                                    ? progress.outcome.next
                                    : 'Tap · dot   /   Hold · dash',
                                size: finished ? 12 : 10,
                                color:
                                    foreground?.withValues(
                                      alpha: finished ? .9 : .7,
                                    ) ??
                                    muted,
                              ),
                            ],
                            if (keyboardHint && bounds.maxHeight >= 90) ...[
                              const SizedBox(height: 8),
                              label(
                                'or use your spacebar',
                                size: 10,
                                color:
                                    foreground?.withValues(alpha: .7) ?? muted,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (open)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: _PauseBar(
                      key: ValueKey(progress.countdown),
                      pause: progress.pause,
                      color: accent,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Runs empty while the key rests; the letter is finished when it is gone.
class _PauseBar extends StatelessWidget {
  const _PauseBar({super.key, required this.pause, required this.color});
  final Duration pause;
  final Color color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: const ValueKey('letter-pause'),
    tween: Tween(begin: 1, end: 0),
    duration: pause,
    builder: (context, left, _) => FractionallySizedBox(
      widthFactor: left,
      child: Container(height: 8, color: color),
    ),
  );
}
