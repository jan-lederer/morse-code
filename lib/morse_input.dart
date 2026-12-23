import 'package:flutter/material.dart';

import 'app_palette.dart';
import 'app_strings.dart';
import 'morse.dart';
import 'morse_key.dart';

/// The one input field of the app: what was keyed, the key, optional buttons.
/// The tree and every sending practice use it, so they always look the same.
class MorseInput extends StatelessWidget {
  const MorseInput({
    super.key,
    required this.dark,
    required this.code,
    required this.pressed,
    required this.holdDash,
    required this.progress,
    required this.signalButtons,
    required this.onDown,
    required this.onUp,
    required this.onCancel,
    required this.onDot,
    required this.onDash,
    required this.onCommit,
    this.locked = false,
    this.keyboardHint = false,
  });
  final bool dark, pressed, holdDash, signalButtons, locked, keyboardHint;

  /// Signals of the open letter, or of the last finished one.
  final String code;
  final LetterProgress progress;
  final PointerDownEventListener onDown;
  final PointerUpEventListener onUp;
  final PointerCancelEventListener onCancel;
  final VoidCallback onDot, onDash, onCommit;

  Color get _ink => dark ? const Color(0xFFF1F5FA) : const Color(0xFF172235);
  Color get _muted => dark ? const Color(0xFFB6C3D4) : const Color(0xFF56657B);
  Color get _surface => dark ? const Color(0xFF131D2D) : Colors.white;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => Column(
      children: [
        _readout(bounds.maxHeight < 170 ? 34 : 46),
        const SizedBox(height: 4),
        Expanded(
          child: IgnorePointer(
            ignoring: locked,
            child: MorseKey(
              dark: dark,
              pressed: pressed,
              holdDash: holdDash,
              progress: progress,
              keyboardHint: keyboardHint,
              onDown: onDown,
              onUp: onUp,
              onCancel: onCancel,
            ),
          ),
        ),
        if (signalButtons) ...[const SizedBox(height: 8), _buttons()],
      ],
    ),
  );

  /// Stays the same colour throughout; only the signal being held stands out
  /// until it is released.
  Widget _readout(double height) {
    final live = pressed ? (holdDash ? '-' : '.') : '';
    final all = code + live;
    final letter = decode(all);
    final size = height < 40 ? 22.0 : 28.0;
    return SizedBox(
      key: const ValueKey('signal-readout'),
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            SizedBox(
              width: 40,
              child: Text(
                all.isEmpty
                    ? '—'
                    : letter.isEmpty
                    ? '?'
                    : letter,
                key: const ValueKey('readout-letter'),
                maxLines: 1,
                style: TextStyle(
                  fontSize: size,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: all.isEmpty ? _muted : _ink,
                ),
              ),
            ),
            Expanded(
              child: all.isEmpty
                  ? Text(
                      tr('Your next signal'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: _muted),
                    )
                  : Text.rich(
                      TextSpan(
                        text: symbols(code),
                        children: [
                          TextSpan(
                            text: symbols(live),
                            style: TextStyle(color: morseAccentFor(dark)),
                          ),
                        ],
                      ),
                      key: const ValueKey('readout-signals'),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: size,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 4,
                        color: _ink,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buttons() => SizedBox(
    height: 40,
    child: Row(
      children: [
        Expanded(child: _button('Dot', Icons.circle, onDot)),
        const SizedBox(width: 8),
        Expanded(child: _button('Dash', Icons.remove, onDash)),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          tooltip: tr('Finish letter'),
          onPressed: locked ? null : onCommit,
          style: IconButton.styleFrom(backgroundColor: _surface),
          icon: Icon(Icons.check, size: 19, color: _ink),
        ),
      ],
    ),
  );

  Widget _button(String text, IconData icon, VoidCallback onTap) =>
      FilledButton.icon(
        onPressed: locked ? null : onTap,
        icon: Icon(icon, size: 12),
        label: Text(tr(text)),
        style: FilledButton.styleFrom(
          backgroundColor: _surface,
          foregroundColor: _ink,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          textStyle: const TextStyle(
            fontFamily: 'Roboto',
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}
