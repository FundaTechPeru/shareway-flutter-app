import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_typography.dart';

/// 6-digit one-time code field.
///
/// Moves to the next box while typing and back when deleting. Pasting (or the
/// keyboard's one-time-code suggestion) fills every box at once, and
/// [onCompleted] fires as soon as all the digits are present.
class AppOtpField extends StatefulWidget {
  const AppOtpField({
    super.key,
    this.length = 6,
    this.onChanged,
    this.onCompleted,
    this.enabled = true,
    this.autofocus = true,
  });

  final int length;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onCompleted;
  final bool enabled;
  final bool autofocus;

  @override
  State<AppOtpField> createState() => AppOtpFieldState();
}

class AppOtpFieldState extends State<AppOtpField> {
  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;
  late final List<String> _previous;

  String get value => _controllers.map((c) => c.text).join();

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(widget.length, (_) => TextEditingController());
    _focusNodes = List.generate(widget.length, (_) => FocusNode());
    _previous = List.filled(widget.length, '');
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  /// Empties every box and focuses the first one (e.g. after a wrong code).
  void clear() {
    for (var i = 0; i < widget.length; i++) {
      _controllers[i].text = '';
      _previous[i] = '';
    }
    if (widget.enabled) _focusNodes.first.requestFocus();
    widget.onChanged?.call(value);
  }

  void _setBox(int index, String digit) {
    _controllers[index].value = TextEditingValue(
      text: digit,
      selection: TextSelection.collapsed(offset: digit.length),
    );
    _previous[index] = digit;
  }

  void _handleChanged(String text, int index) {
    final controller = _controllers[index];
    if (text.length > 1) {
      final cursor = controller.selection.baseOffset;
      if (text.length == 2 && _previous[index].isNotEmpty) {
        // Typed over a filled box: keep the new digit.
        final inserted = cursor > 0 && cursor <= 2 ? text[cursor - 1] : text[1];
        _setBox(index, inserted);
        _focusNext(index);
      } else {
        // Pasted or autofilled code: spread it over the boxes.
        final start = text.length >= widget.length ? 0 : index;
        for (var i = 0; i < widget.length - start; i++) {
          _setBox(start + i, i < text.length ? text[i] : '');
        }
        final last = (start + text.length - 1).clamp(0, widget.length - 1);
        _focusNodes[last].requestFocus();
      }
    } else {
      _previous[index] = text;
      if (text.isEmpty && index > 0) {
        _focusNodes[index - 1].requestFocus();
      } else if (text.isNotEmpty) {
        _focusNext(index);
      }
    }
    final current = value;
    widget.onChanged?.call(current);
    if (current.length == widget.length) widget.onCompleted?.call(current);
  }

  void _focusNext(int index) {
    if (index < widget.length - 1) _focusNodes[index + 1].requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return AutofillGroup(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(widget.length, (index) {
          return SizedBox(
            width: 46,
            height: 56,
            child: TextField(
              key: ValueKey('otp-$index'),
              controller: _controllers[index],
              focusNode: _focusNodes[index],
              enabled: widget.enabled,
              autofocus: widget.autofocus && index == 0,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              textInputAction: index == widget.length - 1
                  ? TextInputAction.done
                  : TextInputAction.next,
              autofillHints: index == 0
                  ? const [AutofillHints.oneTimeCode]
                  : null,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: AppTypography.highlightedData.copyWith(fontSize: 24),
              onChanged: (text) => _handleChanged(text, index),
              decoration: const InputDecoration(
                counterText: '',
                contentPadding: EdgeInsets.zero,
                hintText: '',
              ),
            ),
          );
        }),
      ),
    );
  }
}
