import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dit_morse/main.dart';
import 'package:dit_morse/morse_input.dart';

import 'support/practice_setup.dart';
import 'support/sdk_fonts.dart';

void main() {
  setUpAll(loadSdkFonts);
  final bar = find.byKey(const ValueKey('letter-pause'));

  Future<void> open(
    WidgetTester tester, {
    required Size size,
    String? practice,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(DitApp(initialTarget: practice ?? 'E'));
    await tester.pumpAndSettle();
    if (practice != null) {
      await tester.tap(find.text('Practice').last);
      await tester.pumpAndSettle();
    }
  }

  String letter(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const ValueKey('readout-letter'))).data!;
  Color? letterColor(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const ValueKey('readout-letter')))
      .style!
      .color;

  double left(WidgetTester tester) => tester
      .widget<FractionallySizedBox>(
        find.descendant(of: bar, matching: find.byType(FractionallySizedBox)),
      )
      .widthFactor!;

  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(844, 390),
    Size(1440, 1000),
  ]) {
    testWidgets('tree counts the pause down and confirms the letter at $size', (
      tester,
    ) async {
      await open(tester, size: size);
      expect(bar, findsNothing);
      await keySignal(tester, '.');
      expect(find.text('Keep going or pause'), findsOneWidget);
      expect(find.text('Dot'), findsNothing);
      expect(letter(tester), 'E');
      final color = letterColor(tester);
      expect(left(tester), 1);
      await tester.pump(const Duration(milliseconds: 600));
      expect(left(tester), closeTo(.4, .02));
      // Another signal keeps the same letter open and restarts the pause.
      await keySignal(tester, '-');
      expect(left(tester), 1);
      await tester.pump(const Duration(milliseconds: 999));
      expect(find.text('Start the next letter'), findsNothing);
      await tester.pump(const Duration(milliseconds: 1));
      expect(bar, findsNothing);
      expect(find.text('Start the next letter'), findsOneWidget);
      // The keyed letter stays readable outside the key, in the same colour.
      final key = find.byKey(const ValueKey('touch-morse-key'));
      expect(letter(tester), 'A');
      expect(letterColor(tester), color);
      expect(find.descendant(of: key, matching: find.text('A')), findsNothing);
      expect(
        tester.getRect(find.byKey(const ValueKey('signal-readout'))).bottom,
        lessThanOrEqualTo(tester.getRect(key).top),
      );
      // The next letter can start at once.
      await keySignal(tester, '.');
      expect(find.text('Start the next letter'), findsNothing);
      expect(bar, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1000));
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.text('Tap. Hold. Connect.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in const [Size(320, 568), Size(568, 320), Size(390, 844)]) {
    testWidgets('tree and Practice share one input field at $size', (
      tester,
    ) async {
      await open(tester, size: size);
      Set<Type> parts() => find
          .descendant(
            of: find.byType(MorseInput),
            matching: find.byWidgetPredicate((_) => true),
          )
          .evaluate()
          .map((element) => element.widget.runtimeType)
          .toSet();
      final tree = parts();
      await tester.tap(find.text('Practice').last);
      await tester.pumpAndSettle();
      expect(parts(), tree);
      await setUpPractice(tester, signalButtons: true);
      expect(find.text('Dot'), findsOneWidget);
      await tester.tap(find.text('Morse tree').last);
      await tester.pumpAndSettle();
      expect(find.text('Dot'), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const ValueKey('touch-morse-key'))).height,
        greaterThan(30),
      );
      await keyLetter(tester, '.-');
      expect(letter(tester), 'A');
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('practice tells correct, wrong, and unfinished answers apart', (
    tester,
  ) async {
    await open(tester, size: const Size(390, 844), practice: 'E');
    await keyLetter(tester, '-');
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Next one coming up…'), findsNothing);
    await keyLetter(tester, '.');
    expect(find.text('Next one coming up…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pump();
    expect(find.text('Letter finished'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sentences mark the current letter and skip the space', (
    tester,
  ) async {
    await open(tester, size: const Size(390, 844), practice: 'E T');
    Color? color(int index) =>
        ((tester
                            .widget<Text>(
                              find.byKey(const ValueKey('practice-target')),
                            )
                            .textSpan!
                        as TextSpan)
                    .children![index]
                as TextSpan)
            .style!
            .color;
    final current = color(0);
    expect(color(2), isNot(current));
    await keyLetter(tester, '.');
    expect(tester.takeException(), isNull);
    expect(find.text('Start the next letter'), findsOneWidget);
    expect(color(2), current);
    expect(color(0), isNot(current));
    await keyLetter(tester, '-');
    expect(find.text('Next one coming up…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
