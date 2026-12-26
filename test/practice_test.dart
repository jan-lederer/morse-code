import 'dart:io';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dit_morse/main.dart';
import 'package:dit_morse/template_icons.dart';
import 'package:dit_morse/morse.dart';
import 'package:dit_morse/practice_content.dart';

import 'support/practice_setup.dart';

void main() {
  const capture = bool.fromEnvironment('CAPTURE_PRACTICE_PREVIEWS');
  setUpAll(() async {
    if (!capture) return;
    final root = Platform.environment['FLUTTER_ROOT'] ?? '/opt/flutter';
    for (final family in ['Roboto', 'Ahem', 'MaterialIcons']) {
      final file = File(
        family == 'MaterialIcons'
            ? '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
            : '$root/engine/src/flutter/txt/third_party/fonts/Roboto-Regular.ttf',
      );
      if (file.existsSync()) {
        final loader = FontLoader(family)
          ..addFont(
            Future.value(ByteData.sublistView(await file.readAsBytes())),
          );
        await loader.load();
      }
    }
  });
  Future<void> openPractice(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    int? randomSeed,
    String? initialTarget = 'E',
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      DitApp(randomSeed: randomSeed, initialTarget: initialTarget),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Practice').last);
    await tester.pumpAndSettle();
  }

  Future<void> chooseDarkAppearance(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Open settings'));
    await tester.pump(const Duration(milliseconds: 400));
    final selector = find.byKey(const ValueKey('color-mode-selector'));
    await tester.ensureVisible(selector);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(TemplateIcons.darkAppearance));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<SegmentedButton<ThemeMode>>(selector).selected, {
      ThemeMode.dark,
    });
    await tester.tap(find.byTooltip('Close settings'));
    await tester.pump(const Duration(milliseconds: 400));
  }

  String target(WidgetTester tester) {
    final text = tester.widget<Text>(
      find.byKey(const ValueKey('practice-target')),
    );
    return text.data ?? text.textSpan!.toPlainText();
  }

  String feedback(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const ValueKey('practice-feedback')))
      .data!;
  void allVisible(WidgetTester tester) {
    final screen =
        Offset.zero & (tester.view.physicalSize / tester.view.devicePixelRatio);
    for (final finder in [
      find.byKey(const ValueKey('practice-target')),
      find.byKey(const ValueKey('practice-hint')),
      find.byKey(const ValueKey('touch-morse-key')),
      find.byKey(const ValueKey('practice-setup')),
      find.byKey(const ValueKey('practice-today')),
      find.byTooltip('Listen'),
      find.byTooltip('Skip letter'),
    ]) {
      final bounds = tester.getRect(finder);
      expect(
        screen.contains(bounds.topLeft),
        isTrue,
        reason: '$finder top visible',
      );
      expect(
        screen.contains(bounds.bottomRight),
        isTrue,
        reason: '$finder bottom visible',
      );
      expect(bounds.width, greaterThan(0));
      expect(bounds.height, greaterThan(0));
    }
    expect(
      find.ancestor(
        of: find.byKey(const ValueKey('practice-workspace')),
        matching: find.byType(SingleChildScrollView),
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  }

  const send = keyLetter;

  Future<void> preview(WidgetTester tester, String name) async {
    if (!capture) return;
    final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
      find.byType(RepaintBoundary),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory('artifacts').create(recursive: true);
      await File('artifacts/$name.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(568, 320),
    const Size(844, 390),
    const Size(800, 1024),
    const Size(1440, 900),
  ]) {
    testWidgets('Practice fits without scrolling during touch at $size', (
      tester,
    ) async {
      await openPractice(tester, size: size);
      allVisible(tester);
      final keyBounds = tester.getRect(
        find.byKey(const ValueKey('touch-morse-key')),
      );
      final gesture = await tester.startGesture(keyBounds.center);
      await tester.pump(const Duration(milliseconds: 350));
      allVisible(tester);
      expect(
        tester.getRect(find.byKey(const ValueKey('touch-morse-key'))),
        keyBounds,
      );
      await gesture.cancel();
      await tester.pumpAndSettle();
      if (size.width == 390) await preview(tester, 'practice-phone');
      await chooseDarkAppearance(tester);
      allVisible(tester);
      if (size.width == 390) await preview(tester, 'practice-phone-dark');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets('correct answers advance once; wrong answers stay for retry', (
    tester,
  ) async {
    await openPractice(tester);
    expect(target(tester), 'E');
    await send(tester, '-');
    expect(feedback(tester), contains('Try E again'));
    await tester.pump(const Duration(milliseconds: 1400));
    expect(target(tester), 'E');
    await tester.tap(find.byTooltip('Hide hint'));
    await tester.pump();
    await send(tester, '.');
    expect(feedback(tester), 'Correct! Next letter…');
    expect(target(tester), 'E');
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('practice-today'))).data,
      '1/20',
    );
    await preview(tester, 'practice-correct-feedback');
    await tester.pump(const Duration(milliseconds: 649));
    expect(target(tester), 'E');
    await tester.pump(const Duration(milliseconds: 1));
    final next = target(tester);
    expect(next, isNot('E'));
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('practice-hint'))).data,
      '? ? ?',
    );
    await tester.pump(const Duration(seconds: 2));
    expect(target(tester), next);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('practice-today'))).data,
      '1/20',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('word practice and sending answer choices are available', (
    tester,
  ) async {
    await openPractice(tester);
    expect(find.byType(ChoiceChip), findsNothing);
    await tester.tap(find.byKey(const ValueKey('practice-setup')));
    await tester.pumpAndSettle();
    expect(find.text('Alphabet · A–Z'), findsOneWidget);
    expect(find.text('Numbers · 0–9'), findsOneWidget);
    expect(find.text('Words · 100'), findsOneWidget);
    expect(find.text('Sentences · 100'), findsOneWidget);
    expect(find.text('All symbols · 36'), findsOneWidget);
    expect(find.text('More conversation'), findsNothing);
    expect(find.text('A little more conversation'), findsNothing);
    expect(find.text('First signals'), findsNothing);
    expect(find.text('All letters'), findsNothing);
    expect(find.text('The whole alphabet'), findsNothing);
    expect(find.text('Make it count'), findsNothing);
    await tester.tap(find.text('All symbols · 36'));
    await tester.pumpAndSettle();
    expect(morse.keys, contains(target(tester)));
    await setUpPractice(tester, group: '@words');
    expect(practiceWords, contains(target(tester)));
    await setUpPractice(tester, choices: true);
    expect(find.byKey(const ValueKey('touch-morse-key')), findsNothing);
    expect(find.byType(OutlinedButton), findsNWidgets(4));
    expect(tester.takeException(), isNull);
  });
  testWidgets('sending four choices shuffle the correct signal position', (
    tester,
  ) async {
    final positions = <int>{};
    var capturedRandomizedPreview = false;
    for (var seed = 0; seed < 12; seed++) {
      await openPractice(tester, randomSeed: seed);
      await setUpPractice(tester, choices: true);

      final correctCode = morse[target(tester)]!;
      final choices = find.byWidgetPredicate(
        (widget) =>
            widget is OutlinedButton &&
            widget.key is ValueKey<String> &&
            (widget.key as ValueKey<String>).value.startsWith('send-choice-'),
      );
      final labels = tester
          .widgetList<OutlinedButton>(choices)
          .map((button) => (button.key as ValueKey<String>).value.substring(12))
          .toList();
      expect(labels, contains(correctCode));
      final position = labels.indexOf(correctCode);
      positions.add(position);
      if (capture && !capturedRandomizedPreview && position != 0) {
        await preview(tester, 'send-four-choices-randomized');
        capturedRandomizedPreview = true;
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }
    expect(positions.length, greaterThan(1));
  });
  testWidgets('sending choices fit phone layouts', (tester) async {
    for (final size in [
      const Size(320, 568),
      const Size(390, 844),
      const Size(568, 320),
      const Size(844, 390),
    ]) {
      await openPractice(tester, size: size);
      await setUpPractice(tester, choices: true);

      final choices = find.byWidgetPredicate(
        (widget) =>
            widget is OutlinedButton &&
            widget.key is ValueKey<String> &&
            (widget.key as ValueKey<String>).value.startsWith('send-choice-'),
      );
      expect(choices, findsNWidgets(4), reason: 'layout $size');
      for (var i = 0; i < 4; i++) {
        final button = tester.getRect(choices.at(i));
        expect(
          button.bottom,
          lessThanOrEqualTo(size.height),
          reason: 'layout $size',
        );
      }
      expect(tester.takeException(), isNull, reason: 'layout $size');
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
  testWidgets(
    'pausing after a touch sends the answer and advances automatically',
    (tester) async {
      await openPractice(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('touch-morse-key'))),
      );
      await tester.pump(const Duration(milliseconds: 60));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 1000));
      expect(feedback(tester), 'Correct! Next letter…');
      expect(target(tester), 'E');
      await tester.pump(const Duration(milliseconds: 650));
      expect(target(tester), isNot('E'));
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('practice-today'))).data,
        '1/20',
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('opening settings pauses advance until the dialog closes', (
    tester,
  ) async {
    await openPractice(tester);
    await send(tester, '.');
    await tester.tap(find.byTooltip('Open settings'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    expect(target(tester), 'E');
    await tester.tap(find.byIcon(TemplateIcons.close));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 650));
    expect(target(tester), isNot('E'));
    expect(tester.takeException(), isNull);
  });
  testWidgets('setup pauses Practice and keeps its choices', (tester) async {
    String? stored;
    const channel = MethodChannel('studio.dit/device');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'load') return stored;
      if (call.method == 'save') stored = call.arguments as String;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await openPractice(tester);
    await send(tester, '.');
    await tester.tap(find.byKey(const ValueKey('practice-setup')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(target(tester), 'E');
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 650));
    expect(target(tester), isNot('E'));

    expect(find.text('Dot'), findsNothing);
    await setUpPractice(tester, signalButtons: true);
    expect(find.text('Dot'), findsOneWidget);
    expect(find.byTooltip('Finish letter'), findsOneWidget);
    expect(jsonDecode(stored!)['signalButtons'], isTrue);

    // Changing direction and set in one visit survives the workspace swap.
    await setUpPractice(tester, sending: false, choices: true, group: '@words');
    expect(find.byKey(const ValueKey('recognition-grid')), findsOneWidget);
    expect(find.text('Words'), findsOneWidget);
    expect(find.text('Listening · 4 choices'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const DitApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Practice').last);
    await tester.pumpAndSettle();
    expect(find.text('Dot'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('leaving Practice cancels the pending advance', (tester) async {
    await openPractice(tester);
    await send(tester, '.');
    await tester.tap(find.text('Morse tree').last);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Practice').last);
    await tester.pumpAndSettle();
    expect(target(tester), 'E');
    expect(feedback(tester), isEmpty);
    expect(tester.takeException(), isNull);
  });
  testWidgets('switching group cancels the previous scheduled advance', (
    tester,
  ) async {
    await openPractice(tester);
    await send(tester, '.');
    await setUpPractice(tester, group: '@symbols');
    final next = target(tester);
    expect(morse.keys, contains(next));
    await tester.pump(const Duration(seconds: 1));
    expect(target(tester), next);
    expect(tester.takeException(), isNull);
  });
  testWidgets('background pauses and resume restarts the feedback delay', (
    tester,
  ) async {
    await openPractice(tester);
    await send(tester, '.');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 1));
    expect(target(tester), 'E');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 649));
    expect(target(tester), 'E');
    await tester.pump(const Duration(milliseconds: 1));
    expect(target(tester), isNot('E'));
    expect(tester.takeException(), isNull);
  });
  testWidgets('disposing a correct answer cancels its advance timer', (
    tester,
  ) async {
    await openPractice(tester);
    await send(tester, '.');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'hint preference survives skip, group changes and tab navigation',
    (tester) async {
      await openPractice(tester);
      await tester.tap(find.byTooltip('Hide hint'));
      await tester.pump();
      await tester.tap(find.byTooltip('Skip letter'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('practice-hint'))).data,
        '? ? ?',
      );
      await setUpPractice(tester, group: '@symbols');
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('practice-hint'))).data,
        '? ? ?',
      );
      await tester.tap(find.text('Morse tree').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Practice').last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('practice-hint'))).data,
        '? ? ?',
      );
      await tester.tap(find.byTooltip('Show hint'));
      await tester.pump();
      await tester.tap(find.byTooltip('Skip letter'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('practice-hint'))).data,
        symbols(morse[target(tester)]!),
      );
      expect(find.byTooltip('Hide hint'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('setup sheet clears the system navigation bar like settings', (
    tester,
  ) async {
    const bar = 48.0;
    tester.view.viewPadding = const FakeViewPadding(bottom: bar);
    tester.view.padding = const FakeViewPadding(bottom: bar);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.view.resetPadding);
    await openPractice(tester);
    await tester.tap(find.byKey(const ValueKey('practice-setup')));
    await tester.pumpAndSettle();
    final setup = tester.getRect(
      find.byKey(const ValueKey('practice-setup-card')),
    );
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open settings'));
    await tester.pumpAndSettle();
    final settings = tester.getRect(
      find.byKey(const ValueKey('settings-card')),
    );
    expect(setup.bottom, 844 - bar - 12);
    expect(setup.bottom, settings.bottom);
    expect(setup.left, settings.left);
    expect(tester.takeException(), isNull);
  });

  for (final (name, stored, vibration) in [
    ('a first start', null, true),
    ('a saved choice', {'vibration': false}, false),
  ]) {
    testWidgets('sound, vibration and signal buttons after $name', (
      tester,
    ) async {
      const channel = MethodChannel('studio.dit/device');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        channel,
        (call) async =>
            call.method == 'load' && stored != null ? jsonEncode(stored) : null,
      );
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await openPractice(tester);
      final app = tester.state(find.byType(DitApp)) as dynamic;
      expect(app.sound, isTrue);
      expect(app.vibration, vibration);
      expect(app.signalButtons, isFalse);
    });
  }

  testWidgets('hint preference is saved and restored across app restarts', (
    tester,
  ) async {
    const channel = MethodChannel('studio.dit/device');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    // Old saved preferences without hideHint must still show hints by default.
    String? stored = jsonEncode({'sound': false});
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'load') return stored;
      if (call.method == 'save') stored = call.arguments as String;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await openPractice(tester);
    expect(find.byTooltip('Hide hint'), findsOneWidget);
    await tester.tap(find.byTooltip('Hide hint'));
    await tester.pumpAndSettle();
    expect(jsonDecode(stored!)['hideHint'], isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const DitApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Practice').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('practice-hint'))).data,
      '? ? ?',
    );
    expect(find.byTooltip('Show hint'), findsOneWidget);
    await tester.tap(find.byTooltip('Show hint'));
    await tester.pumpAndSettle();
    expect(jsonDecode(stored!)['hideHint'], isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const DitApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Practice').last);
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('practice-hint'))).data,
      symbols(morse[target(tester)]!),
    );
    expect(find.byTooltip('Hide hint'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('exam can resume, start fresh, and cannot resume when terminal', (
    tester,
  ) async {
    const channel = MethodChannel('studio.dit/device');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    String? stored;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'load') return stored;
      if (call.method == 'save') stored = call.arguments as String;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    Future<void> openExamDialog() async {
      await setUpPractice(tester, group: '@exam');
    }

    await openPractice(tester);
    await openExamDialog();
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('resume-last-exam')))
          .onPressed,
      isNull,
    );
    await tester.tap(find.byKey(const ValueKey('start-new-exam')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('exam-question'))).data,
      '1 / 20',
    );
    final firstExam = jsonDecode(stored!) as Map<String, dynamic>;
    final snapshot = firstExam['savedExam'] as Map<String, dynamic>;
    expect(snapshot['question'], 1);
    expect((snapshot['remainingModes'] as List).length, 19);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const DitApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Practice').last);
    await tester.pumpAndSettle();
    await openExamDialog();
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('resume-last-exam')))
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byKey(const ValueKey('resume-last-exam')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('exam-question'))).data,
      '1 / 20',
    );

    final failed = Map<String, dynamic>.of(snapshot)..['mistakes'] = 3;
    final preferences = jsonDecode(stored!) as Map<String, dynamic>;
    preferences['savedExam'] = failed;
    stored = jsonEncode(preferences);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const DitApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Practice').last);
    await tester.pumpAndSettle();
    await openExamDialog();
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('resume-last-exam')))
          .onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('first practice target is random rather than always E', (
    tester,
  ) async {
    final starts = <String>{};
    for (var seed = 0; seed < 12; seed++) {
      await openPractice(tester, randomSeed: seed, initialTarget: null);
      starts.add(target(tester));
      await tester.pumpWidget(const SizedBox.shrink());
    }
    expect(starts.length, greaterThan(3));
    expect(starts.every(alphabet.contains), isTrue);
    expect(tester.takeException(), isNull);
  });
}
