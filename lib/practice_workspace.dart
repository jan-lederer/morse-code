import 'package:flutter/material.dart';

import 'morse.dart';
import 'practice_controls.dart';
import 'practice_goals.dart';
import 'app_palette.dart';
import 'app_strings.dart';

/// Keeps the target, key, feedback, and progress in one bounded viewport.
class PracticeWorkspace extends StatelessWidget {
  final GlobalKey? walkthroughKey;
  final GlobalKey? walkthroughControlsKey;
  final bool dark, playing, hideHint;

  /// The shared input field.
  final Widget input;
  final bool fourChoices;
  final bool examMode;
  final int examQuestion, examLives;
  final String examStatus;
  final String target, result, group, hintCharacter;

  /// Optional buttons for people who prefer them over tap and hold.
  final bool signalButtons;
  final ValueChanged<bool>? onSignalButtons;
  final ValueChanged<bool>? onSetup;
  final GoalStatus? goal;

  /// Position of the letter to send within [target].
  final int targetIndex;
  final Map<String, String> groups;
  final ValueChanged<String> onGroup;
  final ValueChanged<PracticeMode> onMode;
  final VoidCallback? onNewSession;
  final VoidCallback onHint, onListen, onNext;
  final List<String> choices;
  final ValueChanged<String> onChoice;
  const PracticeWorkspace({
    super.key,
    this.walkthroughKey,
    this.walkthroughControlsKey,
    required this.dark,
    required this.playing,
    required this.hideHint,
    this.fourChoices = false,
    this.examMode = false,
    this.examQuestion = 0,
    this.examLives = 3,
    this.examStatus = '',
    required this.target,
    this.hintCharacter = '',
    required this.result,
    required this.group,
    this.signalButtons = false,
    this.onSignalButtons,
    this.onSetup,
    this.goal,
    required this.input,
    this.targetIndex = 0,
    required this.groups,
    required this.onGroup,
    required this.onHint,
    required this.onListen,
    required this.onNext,
    this.choices = const [],
    this.onChoice = _ignoreChoice,
    required this.onMode,
    this.onNewSession,
  });
  static void _ignoreChoice(String _) {}
  static const green = Color(0xFF648D78);
  Color get accent => morseAccentFor(dark);
  Color get ink => dark ? const Color(0xFFF1F5FA) : const Color(0xFF172235);
  Color get muted => dark ? const Color(0xFFB6C3D4) : const Color(0xFF56657B);
  Color get line => dark ? const Color(0xFF35465C) : const Color(0xFFDDE5EF);
  Color get surface => dark ? const Color(0xFF131D2D) : Colors.white;
  Text label(
    String text, {
    double size = 12,
    Color? color,
    FontWeight weight = FontWeight.w400,
    Key? key,
  }) => Text(
    tr(text),
    key: key,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(fontSize: size, color: color ?? ink, fontWeight: weight),
  );
  Widget panel(Widget child, {Key? key}) => Container(
    key: key,
    decoration: BoxDecoration(
      color: surface,
      border: Border.all(color: line),
      borderRadius: BorderRadius.circular(16),
    ),
    padding: const EdgeInsets.all(10),
    child: child,
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1200),
        child: LayoutBuilder(
          builder: (context, c) {
            final horizontal = c.maxWidth > c.maxHeight * 1.05;
            return Column(
              key: const ValueKey('practice-workspace'),
              children: [
                KeyedSubtree(
                  key: walkthroughControlsKey,
                  child: PracticeHeader(
                    mode: fourChoices
                        ? PracticeMode.sendChoices
                        : PracticeMode.send,
                    group: group,
                    groups: groups,
                    onMode: onMode,
                    onGroup: onGroup,
                    onSetup: onSetup,
                    goal: goal,
                    exam: examMode,
                    examQuestion: examQuestion,
                    examLives: examLives,
                    examStatus: examStatus,
                    signalButtons: signalButtons,
                    onSignalButtons: onSignalButtons,
                  ),
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: horizontal
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 4, child: challenge(true)),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 5,
                              child: fourChoices ? _choices() : input,
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            Expanded(flex: 3, child: challenge(false)),
                            const SizedBox(height: 10),
                            Expanded(
                              flex: 2,
                              child: fourChoices ? _choices() : input,
                            ),
                          ],
                        ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );

  Widget targetLetter() => FittedBox(
    fit: BoxFit.contain,
    child: target.length == 1 || result == 'correct'
        ? label(
            target,
            key: const ValueKey('practice-target'),
            size: 100,
            weight: FontWeight.w500,
          )
        // Finished letters step back and the one to send stands out.
        : Text.rich(
            TextSpan(
              children: [
                for (var i = 0; i < target.length; i++)
                  TextSpan(
                    text: target[i],
                    style: TextStyle(
                      color: i < targetIndex
                          ? green
                          : i == targetIndex
                          ? accent
                          : ink,
                      decoration: i == targetIndex
                          ? TextDecoration.underline
                          : null,
                      decorationColor: accent,
                      decorationThickness: 1.5,
                    ),
                  ),
              ],
            ),
            key: const ValueKey('practice-target'),
            maxLines: 1,
            style: const TextStyle(fontSize: 100, fontWeight: FontWeight.w500),
          ),
  );
  Widget hint() => label(
    hideHint
        ? '? ? ?'
        : symbols(
            morse[hintCharacter.isNotEmpty
                ? hintCharacter
                : target.isEmpty
                ? 'E'
                : target[0]]!,
          ),
    key: const ValueKey('practice-hint'),
    size: 24,
    color: accent,
    weight: FontWeight.w500,
  );
  Widget challenge(bool horizontal) => panel(
    Column(
      children: [
        Expanded(
          child: horizontal
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: targetLetter(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Center(child: hint())),
                  ],
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: targetLetter(),
                ),
        ),
        if (!horizontal) SizedBox(height: 30, child: Center(child: hint())),
        PracticeSignalActions(
          playing: playing,
          hideHint: hideHint,
          onListen: onListen,
          onHint: onHint,
          onSkip: examMode ? null : onNext,
        ),
        if (examStatus.isNotEmpty)
          SizedBox(
            height: 32,
            child: Center(
              child: TextButton.icon(
                key: const ValueKey('terminal-new-exam'),
                onPressed: onNewSession,
                icon: const Icon(Icons.refresh, size: 15),
                label: Text(tr('New exam')),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
              ),
            ),
          )
        else
          SizedBox(
            height: 24,
            child: Center(
              child: Semantics(
                liveRegion: true,
                child: label(
                  result == 'progress'
                      ? 'Good. Send the next letter.'
                      : result.isEmpty
                      ? ''
                      : result == 'correct'
                      ? 'Correct! Next letter…'
                      : 'You sent $result. Try $target again.',
                  key: const ValueKey('practice-feedback'),
                  size: 11,
                  color: result == 'correct'
                      ? green
                      : result.isEmpty
                      ? muted
                      : accent,
                  weight: result.isEmpty ? FontWeight.w400 : FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    ),
    key: walkthroughKey,
  );

  Widget _choices() => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 8.0;
      final tileWidth = (constraints.maxWidth - gap) / 2;
      final tileHeight = (constraints.maxHeight - gap) / 2;
      return GridView.count(
        crossAxisCount: 2,
        childAspectRatio: tileWidth / tileHeight,
        mainAxisSpacing: gap,
        crossAxisSpacing: gap,
        physics: const NeverScrollableScrollPhysics(),
        children: choices
            .map(
              (code) => OutlinedButton(
                key: ValueKey('send-choice-$code'),
                onPressed: _locked ? null : () => onChoice(code),
                style: OutlinedButton.styleFrom(
                  backgroundColor: morseAccentSoftFor(dark),
                  foregroundColor: accent,
                  side: BorderSide(color: accent.withValues(alpha: .5)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  symbols(code),
                  style: const TextStyle(fontSize: 32),
                ),
              ),
            )
            .toList(),
      );
    },
  );
  bool get _locked =>
      examStatus.isNotEmpty ||
      result == 'correct' ||
      result == 'exam-passed' ||
      result == 'exam-failed';
}
