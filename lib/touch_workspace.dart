import 'package:flutter/material.dart';

import 'morse.dart';
import 'morse_tree.dart';
import 'app_palette.dart';
import 'app_strings.dart';

/// The tree and key share a bounded viewport, even on short phones or landscape.
class TouchWorkspace extends StatelessWidget {
  final bool dark, numbers;

  /// The shared input field.
  final Widget input;
  final GlobalKey? walkthroughTreeKey;
  final String path, message;
  final VoidCallback onNumbers, onHelp, onSpace, onDelete, onClear;
  final ValueChanged<MorseNode> onSelect;
  const TouchWorkspace({
    super.key,
    this.walkthroughTreeKey,
    required this.dark,
    required this.numbers,
    required this.path,
    required this.message,
    required this.input,
    required this.onNumbers,
    required this.onHelp,
    required this.onSelect,
    required this.onSpace,
    required this.onDelete,
    required this.onClear,
  });

  Color get accent => morseAccentFor(dark);
  Color get ink => dark ? const Color(0xFFF1F5FA) : const Color(0xFF172235);
  Color get muted => dark ? const Color(0xFFB6C3D4) : const Color(0xFF56657B);
  Color get line => dark ? const Color(0xFF35465C) : const Color(0xFFDDE5EF);
  Color get surface => dark ? const Color(0xFF131D2D) : Colors.white;
  Color get soft => morseAccentSoftFor(dark);
  Text label(
    String text, {
    double size = 12,
    Color? color,
    FontWeight weight = FontWeight.w400,
    double? spacing,
  }) => Text(
    tr(text),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: size,
      color: color ?? ink,
      fontWeight: weight,
      letterSpacing: spacing,
    ),
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
    child: LayoutBuilder(
      builder: (context, c) {
        final landscape = c.maxWidth > c.maxHeight * 1.15;
        final tree = Container(
          key: walkthroughTreeKey,
          decoration: BoxDecoration(
            color: surface,
            border: Border.all(color: line),
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
          child: Column(
            children: [
              SizedBox(
                height: 38,
                child: Row(
                  children: [
                    Expanded(
                      child: label(
                        'The Morse tree',
                        size: 17,
                        weight: FontWeight.w600,
                      ),
                    ),
                    Tooltip(
                      message: numbers ? 'Hide numbers' : 'Show numbers',
                      child: TextButton(
                        onPressed: onNumbers,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: label(
                          '0–9',
                          size: 12,
                          color: numbers ? accent : muted,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: tr('How it works'),
                      onPressed: onHelp,
                      visualDensity: VisualDensity.compact,
                      icon: Icon(Icons.info_outline, size: 18, color: muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, bounds) => MorseTree(
                    numbers: numbers,
                    path: path,
                    dark: dark,
                    height: bounds.maxHeight,
                    onSelect: onSelect,
                  ),
                ),
              ),
            ],
          ),
        );
        final controls = Column(
          children: [
            messageBar(),
            const SizedBox(height: 4),
            Expanded(child: input),
          ],
        );
        if (landscape) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(flex: 3, child: tree),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: controls),
            ],
          );
        }
        return Column(
          children: [
            Expanded(flex: 5, child: tree),
            const SizedBox(height: 10),
            Expanded(flex: 4, child: controls),
          ],
        );
      },
    ),
  );

  Widget messageBar() => Container(
    height: 46,
    padding: const EdgeInsets.only(left: 12, right: 2),
    decoration: BoxDecoration(
      color: surface,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: line),
    ),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            liveRegion: true,
            label: '${tr('Your message')}: $message',
            child: Text(
              message.isEmpty ? tr('Your message…') : message,
              key: const ValueKey('compact-message'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.left,
              style: TextStyle(
                fontSize: message.isEmpty ? 12 : 20,
                color: message.isEmpty ? muted : ink,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: tr('Add space'),
          onPressed: onSpace,
          icon: Icon(Icons.space_bar, size: 18, color: muted),
        ),
        IconButton(
          tooltip: tr('Delete last signal or character'),
          onPressed: onDelete,
          icon: Icon(Icons.backspace_outlined, size: 17, color: muted),
        ),
        IconButton(
          tooltip: tr('Clear message'),
          onPressed: onClear,
          icon: Icon(Icons.delete_outline, size: 18, color: muted),
        ),
      ],
    ),
  );
}
