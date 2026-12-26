import 'package:flutter/material.dart';

import 'app_strings.dart';
import 'practice_goals.dart';

enum PracticeMode {
  send('Send signals'),
  type('Type an answer'),
  choices('4 choices'),
  sendChoices('Send · 4 choices');

  const PracticeMode(this.englishLabel);
  final String englishLabel;
  String get label => tr(englishLabel);
  bool get isSending => this == send || this == sendChoices;
  bool get isChoices => this == choices || this == sendChoices;

  /// How an answer is given, without the direction.
  String get openLabel => switch (this) {
    send => 'Morse key',
    type => 'Type',
    _ => '4 choices',
  };

  static PracticeMode of({required bool sending, required bool choices}) =>
      sending
      ? (choices ? sendChoices : send)
      : (choices ? PracticeMode.choices : type);
}

class MasteryDistributionBar extends StatelessWidget {
  const MasteryDistributionBar({
    super.key,
    required this.counts,
    required this.dark,
    this.height = 10,
  });

  /// Counts are ordered red, yellow, green; the visual bar is green first.
  final List<int> counts;
  final bool dark;
  final double height;

  static const colors = [
    Color(0xFFD97968),
    Color(0xFFD6A84F),
    Color(0xFF648D78),
  ];

  @override
  Widget build(BuildContext context) {
    final order = [2, 1, 0];
    return Semantics(
      label: tr(
        'Current practice set proficiency: green ${counts[2]}, yellow ${counts[1]}, red ${counts[0]}',
      ),
      child: SizedBox(
        key: const ValueKey('mastery-distribution'),
        width: double.infinity,
        height: height,
        child: Row(
          children: [
            Expanded(
              child: Container(
                height: height,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF35465C)
                      : const Color(0xFFDDE5EF),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Row(
                  children: [
                    for (final level in order)
                      if (counts[level] > 0)
                        Expanded(
                          flex: counts[level],
                          child: ColoredBox(
                            color: colors[level],
                            child: const SizedBox.expand(),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One line that says what is being practised and how today is going.
/// Everything that can be changed sits behind it in a sheet.
class PracticeHeader extends StatelessWidget {
  const PracticeHeader({
    super.key,
    required this.mode,
    required this.group,
    required this.groups,
    required this.onMode,
    required this.onGroup,
    this.onSetup,
    this.goal,
    this.exam = false,
    this.examQuestion = 0,
    this.examLives = 3,
    this.examStatus = '',
    this.signalButtons = false,
    this.onSignalButtons,
  });
  final PracticeMode mode;
  final String group;
  final Map<String, String> groups;
  final ValueChanged<PracticeMode> onMode;
  final ValueChanged<String> onGroup;

  /// Called with true when the setup sheet opens and false when it closes.
  final ValueChanged<bool>? onSetup;
  final GoalStatus? goal;
  final bool exam;
  final int examQuestion, examLives;
  final String examStatus;
  final bool signalButtons;
  final ValueChanged<bool>? onSignalButtons;

  static const _success = Color(0xFF648D78);

  Future<void> _openSetup(BuildContext context) async {
    // Switching modes replaces the workspace below the sheet, so only the
    // callbacks of this widget are used once the sheet is open.
    onSetup?.call(true);
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _PracticeSetupSheet(
        mode: mode,
        group: group,
        groups: groups,
        exam: exam,
        onMode: onMode,
        signalButtons: signalButtons,
        onSignalButtons: onSignalButtons,
      ),
    );
    onSetup?.call(false);
    if (selected != null) onGroup(selected);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fraction = exam ? examQuestion / 20 : goal?.todayFraction;
    final detail = !exam
        ? '${tr(mode.isSending ? 'Sending' : 'Listening')} · '
              '${tr(mode.openLabel)}'
        : switch (examStatus) {
            'passed' => tr('Exam passed!'),
            'failed' => tr('Exam failed · three mistakes'),
            _ => '$examQuestion / 20',
          };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 44,
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Tooltip(
                    message: tr('Change practice'),
                    child: InkWell(
                      key: const ValueKey('practice-setup'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => _openSetup(context),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              mode.isSending
                                  ? Icons.touch_app_outlined
                                  : Icons.headphones_outlined,
                              size: 22,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tr(groups[group] ?? group)
                                        .split(' · ')
                                        .first,
                                    key: const ValueKey('practice-group'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    detail,
                                    key: ValueKey(
                                      exam ? 'exam-question' : 'practice-mode',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.expand_more, size: 20),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (exam)
                Semantics(
                  label: '${tr('Lives')}: $examLives',
                  child: Row(
                    children: [
                      for (var i = 0; i < 3; i++)
                        Icon(
                          i < examLives
                              ? Icons.favorite
                              : Icons.favorite_border,
                          size: 18,
                          color: i < examLives
                              ? MasteryDistributionBar.colors.first
                              : scheme.onSurfaceVariant,
                        ),
                    ],
                  ),
                )
              else if (goal case final goal?)
                Tooltip(
                  message: tr('Daily goal'),
                  child: Row(
                    children: [
                      Icon(
                        goal.todayMet
                            ? Icons.check_circle
                            : Icons.local_fire_department_outlined,
                        size: 18,
                        color: goal.todayMet ? _success : scheme.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${goal.todayCorrect}/${goal.dailyGoal}',
                        key: const ValueKey('practice-today'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (fraction != null)
          ExcludeSemantics(
            child: LinearProgressIndicator(
              key: const ValueKey('practice-progress'),
              value: fraction,
              minHeight: 4,
              borderRadius: BorderRadius.circular(4),
              color: !exam && goal!.todayMet ? _success : scheme.primary,
              backgroundColor: scheme.outlineVariant,
            ),
          ),
      ],
    );
  }
}

class _PracticeSetupSheet extends StatefulWidget {
  const _PracticeSetupSheet({
    required this.mode,
    required this.group,
    required this.groups,
    required this.exam,
    required this.onMode,
    required this.signalButtons,
    required this.onSignalButtons,
  });
  final PracticeMode mode;
  final String group;
  final Map<String, String> groups;
  final bool exam, signalButtons;
  final ValueChanged<PracticeMode> onMode;
  final ValueChanged<bool>? onSignalButtons;

  @override
  State<_PracticeSetupSheet> createState() => _PracticeSetupSheetState();
}

class _PracticeSetupSheetState extends State<_PracticeSetupSheet> {
  late PracticeMode _mode = widget.mode;
  late bool _signalButtons = widget.signalButtons;

  void _select({bool? sending, bool? choices}) {
    final mode = PracticeMode.of(
      sending: sending ?? _mode.isSending,
      choices: choices ?? _mode.isChoices,
    );
    setState(() => _mode = mode);
    widget.onMode(mode);
  }

  Widget _title(String text) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(
      tr(text),
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
    ),
  );

  Widget _switcher(
    String name,
    List<(bool, String, String, IconData)> options,
    bool selected,
    ValueChanged<bool> onChanged,
  ) => SizedBox(
    width: double.infinity,
    child: SegmentedButton<bool>(
      key: ValueKey(name),
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      segments: [
        for (final (value, id, text, icon) in options)
          ButtonSegment(
            value: value,
            icon: Icon(icon, size: 18),
            label: Text(
              tr(text),
              key: ValueKey('$name-$id'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      selected: {selected},
      onSelectionChanged: widget.exam
          ? null
          : (value) => onChanged(value.first),
    ),
  );

  @override
  Widget build(BuildContext context) => Padding(
    // Same distance to the system navigation bar as the settings sheet.
    padding: EdgeInsets.fromLTRB(
      12,
      12,
      12,
      12 + MediaQuery.viewPaddingOf(context).bottom,
    ),
    child: Material(
      key: const ValueKey('practice-setup-card'),
      color: Theme.of(context).colorScheme.surface,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(28),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 12, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr('Change practice'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: tr('Close'),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _title('What'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final entry in widget.groups.entries)
                        ChoiceChip(
                          key: ValueKey('practice-group-option-${entry.key}'),
                          avatar: Icon(_groupIcon(entry.value), size: 18),
                          label: Text(tr(entry.value)),
                          showCheckmark: false,
                          selected: entry.key == widget.group,
                          onSelected: (_) => Navigator.pop(context, entry.key),
                        ),
                    ],
                  ),
                  _title('How'),
                  _switcher(
                    'practice-direction',
                    const [
                      (false, 'listen', 'Listening', Icons.headphones_outlined),
                      (true, 'send', 'Sending', Icons.touch_app_outlined),
                    ],
                    _mode.isSending,
                    (sending) => _select(sending: sending),
                  ),
                  const SizedBox(height: 10),
                  _switcher(
                    'practice-answer',
                    [
                      (
                        false,
                        'open',
                        _mode.isSending ? 'Morse key' : 'Type',
                        _mode.isSending
                            ? Icons.radio_button_checked
                            : Icons.keyboard_outlined,
                      ),
                      (true, 'choices', '4 choices', Icons.grid_view_outlined),
                    ],
                    _mode.isChoices,
                    (choices) => _select(choices: choices),
                  ),
                  if (widget.onSignalButtons case final onChanged?
                      when _mode == PracticeMode.send || widget.exam)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: SwitchListTile(
                        key: const ValueKey('signal-buttons'),
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          tr('Dot and dash buttons'),
                          style: const TextStyle(fontSize: 14),
                        ),
                        subtitle: Text(
                          tr('Extra buttons if tap and hold is difficult.'),
                          style: const TextStyle(fontSize: 12),
                        ),
                        value: _signalButtons,
                        onChanged: (value) {
                          setState(() => _signalButtons = value);
                          onChanged(value);
                        },
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  IconData _groupIcon(String label) => switch (label) {
    _ when label.startsWith('Alphabet') => Icons.sort_by_alpha,
    _ when label.startsWith('Numbers') => Icons.numbers,
    _ when label.startsWith('Words') => Icons.short_text,
    _ when label.startsWith('Sentences') => Icons.subject,
    _ when label.startsWith('All symbols') => Icons.grid_view_outlined,
    _ when label.startsWith('Exam') => Icons.assignment_outlined,
    _ => Icons.list_alt_outlined,
  };
}

/// Listen, hint and skip: the same three icons in every practice mode.
class PracticeSignalActions extends StatelessWidget {
  const PracticeSignalActions({
    super.key,
    required this.playing,
    required this.hideHint,
    required this.onListen,
    required this.onHint,
    required this.onSkip,
    this.prominentListen = false,
  });
  final bool playing, hideHint, prominentListen;
  final VoidCallback onListen, onHint;

  /// Null where skipping is not allowed.
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final listenIcon = Icon(
      playing ? Icons.stop : Icons.volume_up_outlined,
      size: 21,
      color: prominentListen ? Theme.of(context).colorScheme.onPrimary : null,
    );
    final listenTooltip = tr(playing ? 'Stop' : 'Listen');
    return SizedBox(
      height: 44,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 12,
        children: [
          IconButton(
            tooltip: tr(hideHint ? 'Show hint' : 'Hide hint'),
            onPressed: onHint,
            icon: Icon(
              hideHint
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 21,
            ),
          ),
          if (prominentListen)
            IconButton.filled(
              tooltip: listenTooltip,
              onPressed: onListen,
              icon: listenIcon,
            )
          else
            IconButton(
              tooltip: listenTooltip,
              onPressed: onListen,
              icon: listenIcon,
            ),
          if (onSkip != null)
            IconButton(
              tooltip: tr('Skip letter'),
              onPressed: onSkip,
              icon: const Icon(Icons.skip_next_outlined, size: 23),
            ),
        ],
      ),
    );
  }
}
