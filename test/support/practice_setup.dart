import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Opens the setup sheet and picks what the test needs, like a user would.
Future<void> setUpPractice(
  WidgetTester tester, {
  bool? sending,
  bool? choices,
  bool? signalButtons,
  String? group,
}) async {
  Future<void> tap(String key) async {
    final target = find.byKey(ValueKey(key));
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  await tester.tap(find.byKey(const ValueKey('practice-setup')));
  await tester.pumpAndSettle();
  if (sending != null) {
    await tap('practice-direction-${sending ? 'send' : 'listen'}');
  }
  if (choices != null) {
    await tap('practice-answer-${choices ? 'choices' : 'open'}');
  }
  if (signalButtons != null) await tap('signal-buttons');
  if (group != null) {
    await tap('practice-group-option-$group');
  } else {
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
  }
}

/// Taps or holds the key once and lets go.
Future<void> keySignal(WidgetTester tester, String signal) async {
  final press = await tester.startGesture(
    tester.getCenter(find.byKey(const ValueKey('touch-morse-key'))),
  );
  await tester.pump(Duration(milliseconds: signal == '.' ? 60 : 300));
  await press.up();
  await tester.pump();
}

/// Keys [code] by tapping and holding, then waits until the letter finishes.
Future<void> keyLetter(WidgetTester tester, String code) async {
  for (final signal in code.split('')) {
    await keySignal(tester, signal);
  }
  await tester.pump(const Duration(milliseconds: 1000));
}
