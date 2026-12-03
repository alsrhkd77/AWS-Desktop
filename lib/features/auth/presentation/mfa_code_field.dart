import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/locale_keys.g.dart';
import '../../../core/theme/app_palette.dart';
import '../../../core/theme/app_theme.dart';

/// Six digit boxes backed by one text field, so typing, backspace and
/// pasting a whole code all work as in a normal input.
class MfaCodeField extends StatefulWidget {
  const MfaCodeField({
    super.key,
    required this.controller,
    required this.onCompleted,
    this.enabled = true,
    this.autofocus = true,
  });

  static const length = 6;

  final TextEditingController controller;

  /// Called when the sixth digit is entered.
  final ValueChanged<String> onCompleted;
  final bool enabled;
  final bool autofocus;

  @override
  State<MfaCodeField> createState() => _MfaCodeFieldState();
}

class _MfaCodeFieldState extends State<MfaCodeField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    _focus.addListener(_changed);
  }

  @override
  void didUpdateWidget(MfaCodeField old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
    // Back in focus after a failed attempt, ready for the next code.
    if (!old.enabled && widget.enabled) _focus.requestFocus();
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final mono = AppTokens.of(context).mono;
    final code = widget.controller.text;
    final active = _focus.hasFocus ? code.length.clamp(0, 5) : -1;
    return SizedBox(
      width: 44.0 * MfaCodeField.length + 8 * (MfaCodeField.length - 1),
      height: 48,
      child: Stack(
        children: [
          Row(
            children: [
              for (var i = 0; i < MfaCodeField.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Container(
                  width: 44,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(AppTheme.controlRadius),
                    border: Border.all(
                      color: i == active ? scheme.secondary : scheme.outline,
                      width: i == active ? 2 : 1,
                    ),
                  ),
                  child: Text(
                    i < code.length ? code[i] : '',
                    style: mono.copyWith(fontSize: 18),
                  ),
                ),
              ],
            ],
          ),
          // The real input, invisible, covering the boxes.
          Positioned.fill(
            child: Semantics(
              label: LocaleKeys.auth_mfaCode.tr(),
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                enabled: widget.enabled,
                autofocus: widget.autofocus,
                keyboardType: TextInputType.number,
                showCursor: false,
                style: const TextStyle(color: Colors.transparent),
                // Every border spelled out, or the theme's focus ring would
                // be drawn around all six boxes.
                decoration: const InputDecoration(
                  isCollapsed: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(MfaCodeField.length),
                ],
                onChanged: (value) {
                  if (value.length == MfaCodeField.length) {
                    widget.onCompleted(value);
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
