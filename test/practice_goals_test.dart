import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dit_morse/app_strings.dart';
import 'package:dit_morse/main.dart';
import 'package:dit_morse/practice_controls.dart';
import 'package:dit_morse/practice_goals.dart';
import 'package:dit_morse/progress_history.dart';

import 'support/practice_setup.dart';
import 'support/sdk_fonts.dart';

var _id = 0;
List<PracticeRecord> answers(
  DateTime at,
  int count, {
  String letter = 'E',
  bool correct = true,
  bool hinted = true,
  PracticeMode mode = PracticeMode.send,
}) => [
  for (var i = 0; i < count; i++)
    PracticeRecord(
      id: 'r${_id++}',
      at: at.add(Duration(seconds: i)).toUtc(),
      mode: mode,
      letter: letter,
      correct: correct,
      session: 's',
      hinted: hinted,
    ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Wednesday.
  final now = DateTime(2026, 12, 23, 12);
  DateTime ago(int days) => addDays(now, -days).add(const Duration(hours: 9));

  test('past practice days are credited once and form the streak', () {
    final history = ProgressHistory(
      records: [
        for (final days in [1, 2, 3, 6, 7]) ...answers(ago(days), 20),
        ...answers(ago(4), 19),
      ],
    );
    final goals = PracticeGoals.fromSaved(null, history);
    final status = goals.status(history, now);
    expect(status.streak, 3);
    expect(status.bestStreak, 3);
    expect(status.todayCorrect, 0);
    expect(status.week, [true, true, false, false, false, false, false]);
  });

  test('reaching the goal extends the streak exactly once', () {
    final history = ProgressHistory(records: answers(ago(1), 20));
    final goals = PracticeGoals()..creditPastDays(history);
    history.records.addAll(answers(now, 19));
    expect(goals.update(history, now), isNot(contains(GoalEvent.dailyGoal)));
    expect(goals.status(history, now).streak, 1);
    history.records.addAll(answers(now, 1));
    expect(goals.update(history, now), contains(GoalEvent.dailyGoal));
    expect(goals.update(history, now), isEmpty);
    expect(goals.status(history, now).streak, 2);
    expect(goals.status(history, addDays(now, 1)).streak, 2);
    expect(goals.status(history, addDays(now, 2)).streak, 0);
  });

  test('a harder goal keeps completed days', () {
    final history = ProgressHistory(records: answers(now, 20));
    final goals = PracticeGoals()..update(history, now);
    goals.dailyGoal = 60;
    final restored = PracticeGoals.fromSaved(
      jsonDecode(jsonEncode(goals.toJson())),
      history,
    );
    expect(restored.dailyGoal, 60);
    expect(restored.status(history, now).todayMet, isTrue);
    expect(restored.status(history, now).remainingToday, 40);
  });

  test('damaged goals fall back to defaults', () {
    final goals = PracticeGoals.fromSaved({
      'daily': 7,
      'weekly': 'x',
      'metDays': ['nope', 3, '2026-12-22'],
      'challenges': null,
    }, ProgressHistory());
    expect((goals.dailyGoal, goals.weeklyGoal), (20, 5));
    expect(goals.metDays, {'2026-12-22'});
  });

  test('weekly goal fires on the day that completes it', () {
    final history = ProgressHistory(records: answers(now, 20));
    final goals = PracticeGoals(
      weeklyGoal: 3,
      metDays: {'2026-12-20', '2026-12-21', '2026-12-22'},
    );
    expect(goals.update(history, now), contains(GoalEvent.weeklyGoal));
    expect(goals.status(history, now).weekDays, 3);
  });

  test('streaks cross daylight-saving changes and year ends', () {
    for (final start in [
      DateTime(2026, 3, 27),
      DateTime(2026, 10, 23),
      DateTime(2026, 12, 29),
    ]) {
      final goals = PracticeGoals(
        metDays: {for (var i = 0; i < 6; i++) dayKey(addDays(start, i))},
      );
      final status = goals.status(ProgressHistory(), addDays(start, 5));
      expect((status.streak, status.bestStreak), (6, 6), reason: '$start');
    }
  });

  test('challenges rotate without repeating on the next day', () {
    final seen = <String>{};
    for (var i = 0; i < 30; i++) {
      final ids = DailyChallenge.forDay(addDays(now, i))
          .map((c) => c.id)
          .toSet();
      final next = DailyChallenge.forDay(addDays(now, i + 1)).map((c) => c.id);
      expect(ids.length, 3);
      expect(ids.intersection(next.toSet()), isEmpty);
      seen.addAll(ids);
    }
    expect(seen.length, DailyChallenge.pool.length);
  });

  test('every challenge can be completed and pays points once', () {
    final history = ProgressHistory(
      records: [
        for (final letter in 'ABCDEFGHIJKL'.split(''))
          ...answers(now, 1, letter: letter, hinted: false),
        ...answers(now, 10, mode: PracticeMode.type),
        ...answers(now, 8, letter: '7'),
      ],
      masteryRecords: [
        for (var i = 0; i < 5; i++)
          MasteryRecord(
            id: 'm$i',
            at: now.toUtc(),
            mode: PracticeMode.send,
            item: 'MORSE',
            kind: 'word',
            correct: true,
          ),
      ],
    );
    for (var i = 0; i < 7; i++) {
      final day = addDays(now, i);
      final moved = ProgressHistory(
        records: [
          for (final r in history.records)
            PracticeRecord(
              id: r.id,
              at: addDays(r.at.toLocal(), i).add(const Duration(hours: 12)),
              mode: r.mode,
              letter: r.letter,
              correct: r.correct,
              session: r.session,
              hinted: r.hinted,
            ),
        ],
        masteryRecords: [
          for (final r in history.masteryRecords)
            MasteryRecord(
              id: r.id,
              at: day,
              mode: r.mode,
              item: r.item,
              kind: r.kind,
              correct: r.correct,
            ),
        ],
      );
      final goals = PracticeGoals();
      final before = goals.status(moved, day).points;
      expect(goals.update(moved, day), contains(GoalEvent.challenge));
      expect(goals.completedChallenges.length, 3, reason: '$day');
      expect(goals.status(moved, day).points, before + 20 + 30);
    }
  });

  test('levels keep growing', () {
    int level(int points) => GoalStatus(
      today: now,
      dailyGoal: 20,
      weeklyGoal: 5,
      todayCorrect: 0,
      todayMet: false,
      streak: 0,
      bestStreak: 0,
      week: List.filled(7, false),
      challenges: const [],
      points: points,
    ).level;
    expect([0, 49, 50, 149, 150, 2250].map(level), [1, 1, 2, 2, 3, 10]);
  });

  test('strong items fade after quiet days and one answer restores them', () {
    final history = ProgressHistory(records: answers(ago(3), 5));
    expect(history.masteryOf('E', now: ago(3)), 2);
    expect(history.masteryOf('E', now: ago(-1)), 1);
    expect(history.needsRefresh('E', now: ago(-1)), isTrue);
    history.records.addAll(answers(ago(-1), 1));
    expect(history.masteryOf('E', now: ago(-1)), 2);
    expect(history.masteryOf('T', now: now), 0);
  });

  group('app', () {
    const channel = MethodChannel('studio.dit/device');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? stored;
    Map<String, dynamic>? widgetData;
    var launchedFromWidget = false;

    setUpAll(loadSdkFonts);
    setUp(() {
      stored = null;
      widgetData = null;
      launchedFromWidget = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'load':
            return stored;
          case 'save':
            stored = call.arguments as String;
          case 'updateWidget':
            widgetData = jsonDecode(call.arguments as String);
          case 'takePracticeLaunch':
            return launchedFromWidget;
        }
        return null;
      });
    });
    tearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      AppStrings.language = 'EN';
    });

    String save(int today, {String language = 'EN'}) => jsonEncode({
      'language': language,
      'progress': ProgressHistory(
        records: [
          ...answers(addDays(DateTime.now(), -1), 20),
          ...answers(DateTime.now(), today),
        ],
      ).toJson(),
    });

    testWidgets(
      'answers reach the goal, celebrate, save, and feed the widget',
      (tester) async {
        stored = save(19);
        await tester.pumpWidget(const DitApp(initialTarget: 'E'));
        await tester.pumpAndSettle();
        expect(widgetData!['count'], 19);
        expect(widgetData!['streak'], 1);
        await tester.tap(find.text('Practice').last);
        await tester.pumpAndSettle();
        expect(find.text('19/20'), findsOneWidget);
        await keyLetter(tester, '.');
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('20/20'), findsOneWidget);
        expect(
          find.textContaining('Daily goal reached · 2 days in a row'),
          findsOneWidget,
        );
        expect(widgetData!['count'], 20);
        expect(widgetData!['streak'], 2);
        expect(widgetData!['lastMetDay'], dayKey(DateTime.now()));
        expect((jsonDecode(stored!)['goals']['metDays'] as List).length, 2);
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('goal-celebration')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('widget launch opens Practice', (tester) async {
      launchedFromWidget = true;
      await tester.pumpWidget(const DitApp(initialTarget: 'E'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('practice-workspace')), findsOneWidget);
    });

    testWidgets('goals can be changed and challenges open Practice', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      stored = save(12);
      await tester.pumpWidget(const DitApp(initialTarget: 'E'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Learn').last);
      await tester.pumpAndSettle();
      expect(find.text('8 more to go'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('edit-goals')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('10'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Got it'));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(jsonDecode(stored!)['goals']['daily'], 10);
      expect(find.text('Daily goal reached'), findsOneWidget);
      expect(find.text('2 days in a row'), findsOneWidget);
      final challenge = DailyChallenge.forDay(DateTime.now()).last;
      await tester.tap(find.byKey(ValueKey('challenge-${challenge.id}')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('practice-group')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final size in const [
      Size(320, 568),
      Size(844, 390),
      Size(1440, 1000),
    ]) {
      for (final language in AppStrings.languages) {
        testWidgets('Learn fits $size in $language', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          stored = save(12, language: language);
          await tester.pumpWidget(const DitApp(initialTarget: 'E'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Learn').last);
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('edit-goals')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
