import 'dart:math' as math;

import 'practice_controls.dart';
import 'progress_history.dart';

const dailyGoalOptions = [10, 20, 40, 60];
const weeklyGoalOptions = [3, 5, 7];

String dayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// Calendar arithmetic, so daylight-saving changes never skip or repeat a day.
DateTime addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

DateTime startOfWeek(DateTime day) => addDays(day, 1 - day.weekday);

/// One rotating daily task. Progress is always derived from saved answers.
class DailyChallenge {
  const DailyChallenge(
    this.id,
    this.title,
    this.target, {
    this.mode,
    this.group,
  });
  final String id;

  /// English template; `{n}` is the target.
  final String title;
  final int target;

  /// What opening the challenge selects; null keeps the current choice.
  final PracticeMode? mode;
  final String? group;

  /// Neighbouring entries differ in kind because a day takes three in a row.
  static const pool = [
    DailyChallenge(
      'listen',
      '{n} correct by listening',
      10,
      mode: PracticeMode.type,
    ),
    DailyChallenge('combo', '{n} correct in a row', 10),
    DailyChallenge('numbers', '{n} correct numbers', 8, group: '0123456789'),
    DailyChallenge(
      'send',
      '{n} correct by sending',
      10,
      mode: PracticeMode.send,
    ),
    DailyChallenge('no-hint', '{n} correct with the hint hidden', 10),
    DailyChallenge(
      'phrases',
      '{n} complete words or sentences',
      5,
      group: '@words',
    ),
    DailyChallenge(
      'variety',
      '{n} different characters correct',
      12,
      group: '@symbols',
    ),
  ];

  /// Three challenges per day; no challenge repeats on the following day.
  static List<DailyChallenge> forDay(DateTime day) {
    final ordinal =
        DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    return [for (var i = 0; i < 3; i++) pool[(ordinal * 3 + i) % pool.length]];
  }
}

class ChallengeProgress {
  const ChallengeProgress(this.challenge, this.count);
  final DailyChallenge challenge;
  final int count;
  bool get done => count >= challenge.target;
}

/// Everything the UI and the home screen widget show for one moment in time.
class GoalStatus {
  const GoalStatus({
    required this.today,
    required this.dailyGoal,
    required this.weeklyGoal,
    required this.todayCorrect,
    required this.todayMet,
    required this.streak,
    required this.bestStreak,
    required this.week,
    required this.challenges,
    required this.points,
  });
  final DateTime today;
  final int dailyGoal, weeklyGoal, todayCorrect, streak, bestStreak, points;
  final bool todayMet;

  /// Monday to Sunday: whether that day's goal was reached.
  final List<bool> week;
  final List<ChallengeProgress> challenges;

  int get weekDays => week.where((met) => met).length;
  bool get weekMet => weekDays >= weeklyGoal;
  int get remainingToday => math.max(0, dailyGoal - todayCorrect);

  /// Snapshot for the home screen widget, which rolls it over to later days.
  Map<String, Object> toWidgetData() => {
    'day': dayKey(today),
    'weekStart': dayKey(startOfWeek(today)),
    'lastMetDay': streak == 0
        ? ''
        : dayKey(todayMet ? today : addDays(today, -1)),
    'count': todayCorrect,
    'goal': dailyGoal,
    'streak': streak,
    'week': week.map((met) => met ? '1' : '0').join(),
    'weeklyGoal': weeklyGoal,
  };

  double get todayFraction => (todayCorrect / dailyGoal).clamp(0, 1).toDouble();

  static int pointsForLevel(int level) => 25 * level * (level - 1);
  int get level {
    var level = 1;
    while (points >= pointsForLevel(level + 1)) {
      level++;
    }
    return level;
  }

  int get levelPoints => points - pointsForLevel(level);
  int get levelSize => pointsForLevel(level + 1) - pointsForLevel(level);
}

enum GoalEvent { dailyGoal, weeklyGoal, challenge, levelUp }

/// Goal preferences plus the days and challenges that were completed.
///
/// Completed days are stored rather than recomputed so that choosing a harder
/// goal later never breaks an existing streak.
class PracticeGoals {
  PracticeGoals({
    this.dailyGoal = 20,
    this.weeklyGoal = 5,
    Set<String>? metDays,
    Set<String>? completedChallenges,
  }) : metDays = metDays ?? {},
       completedChallenges = completedChallenges ?? {};

  int dailyGoal, weeklyGoal;
  final Set<String> metDays, completedChallenges;

  /// Reads saved goals, or credits past practice days on the first run.
  factory PracticeGoals.fromSaved(Object? value, ProgressHistory history) {
    if (value is! Map) return PracticeGoals()..creditPastDays(history);
    Set<String> strings(Object? list, RegExp format) =>
        (list is List ? list : const [])
            .whereType<String>()
            .where(format.hasMatch)
            .toSet();
    return PracticeGoals(
      dailyGoal: dailyGoalOptions.contains(value['daily'])
          ? value['daily'] as int
          : 20,
      weeklyGoal: weeklyGoalOptions.contains(value['weekly'])
          ? value['weekly'] as int
          : 5,
      metDays: strings(value['metDays'], RegExp(r'^\d{4}-\d{2}-\d{2}$')),
      completedChallenges: strings(
        value['challenges'],
        RegExp(r'^\d{4}-\d{2}-\d{2}:[a-z-]+$'),
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'daily': dailyGoal,
    'weekly': weeklyGoal,
    'metDays': metDays.toList(),
    'challenges': completedChallenges.toList(),
  };

  void creditPastDays(ProgressHistory history) {
    final counts = <String, int>{};
    for (final record in history.records.where((r) => r.correct)) {
      counts.update(
        dayKey(record.at.toLocal()),
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    metDays.addAll(
      counts.entries.where((e) => e.value >= dailyGoal).map((e) => e.key),
    );
  }

  /// Stores newly reached goals and reports what changed since [before].
  Set<GoalEvent> update(
    ProgressHistory history,
    DateTime now, {
    GoalStatus? before,
  }) {
    final events = <GoalEvent>{};
    final current = status(history, now);
    final key = dayKey(current.today);
    if (current.todayCorrect >= dailyGoal && metDays.add(key)) {
      events.add(GoalEvent.dailyGoal);
      if (current.weekDays + 1 == weeklyGoal) events.add(GoalEvent.weeklyGoal);
    }
    for (final item in current.challenges) {
      if (item.done && completedChallenges.add('$key:${item.challenge.id}')) {
        events.add(GoalEvent.challenge);
      }
    }
    if (before != null && status(history, now).level > before.level) {
      events.add(GoalEvent.levelUp);
    }
    return events;
  }

  GoalStatus status(ProgressHistory history, DateTime now) {
    final local = now.toLocal();
    final today = DateTime(local.year, local.month, local.day);
    final tomorrow = addDays(today, 1);
    bool isToday(DateTime at) => !at.isBefore(today) && at.isBefore(tomorrow);

    final records = history.records.where((r) => isToday(r.at)).toList();
    final correct = records.where((r) => r.correct).toList();
    final todayMet = metDays.contains(dayKey(today));
    final monday = startOfWeek(today);
    return GoalStatus(
      today: today,
      dailyGoal: dailyGoal,
      weeklyGoal: weeklyGoal,
      todayCorrect: correct.length,
      todayMet: todayMet,
      streak: _streakEnding(todayMet ? today : addDays(today, -1)),
      bestStreak: _bestStreak(),
      week: [
        for (var i = 0; i < 7; i++)
          metDays.contains(dayKey(addDays(monday, i))),
      ],
      challenges: [
        for (final challenge in DailyChallenge.forDay(today))
          ChallengeProgress(
            challenge,
            math.min(
              challenge.target,
              _challengeCount(challenge.id, history, records, correct, isToday),
            ),
          ),
      ],
      points: _points(history),
    );
  }

  int _streakEnding(DateTime day) {
    var streak = 0;
    while (metDays.contains(dayKey(addDays(day, -streak)))) {
      streak++;
    }
    return streak;
  }

  int _bestStreak() {
    var best = 0, run = 0;
    String? expected;
    for (final key in metDays.toList()..sort()) {
      run = key == expected ? run + 1 : 1;
      best = math.max(best, run);
      expected = dayKey(addDays(DateTime.parse(key), 1));
    }
    return best;
  }

  int _challengeCount(
    String id,
    ProgressHistory history,
    List<PracticeRecord> records,
    List<PracticeRecord> correct,
    bool Function(DateTime at) isToday,
  ) {
    switch (id) {
      case 'listen':
        return correct.where((r) => !r.mode.isSending).length;
      case 'send':
        return correct.where((r) => r.mode.isSending).length;
      case 'combo':
        var best = 0, run = 0;
        for (final record in records) {
          run = record.correct ? run + 1 : 0;
          best = math.max(best, run);
        }
        return best;
      case 'numbers':
        return correct.where((r) => '0123456789'.contains(r.letter)).length;
      case 'no-hint':
        return correct.where((r) => !r.hinted).length;
      case 'phrases':
        return history.masteryRecords
            .where((r) => r.correct && isToday(r.at))
            .length;
      case 'variety':
        return correct.map((r) => r.letter).toSet().length;
    }
    return 0;
  }

  /// Harder answers earn more: a hidden hint doubles an answer, and complete
  /// words or sentences add a bonus.
  int _points(ProgressHistory history) {
    var points = history.earlierCorrect;
    for (final record in history.records) {
      if (record.correct) points += record.hinted ? 1 : 2;
    }
    for (final record in history.masteryRecords) {
      if (record.correct) points += record.kind == 'word' ? 2 : 5;
    }
    return points + metDays.length * 20 + completedChallenges.length * 10;
  }
}
