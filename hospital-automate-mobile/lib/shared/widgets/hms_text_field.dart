import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/localization/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Field.jsx + `.hms-input` on a teal surface: a label (with `*` when
/// required), the input in raised teal with white text, and an optional
/// hint or error below. With [obscure] it is a password field with a
/// show/hide button, like the web PasswordInput (idea from Keycloak's login
/// theme, field.ftl; re-implemented here).
class HmsTextField extends StatefulWidget {
  const HmsTextField({
    super.key,
    required this.label,
    required this.controller,
    this.required = false,
    this.hint,
    this.placeholder,
    this.error,
    this.obscure = false,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.autofillHints,
    this.inputFormatters,
    this.onSubmitted,
    this.enabled = true,
    this.autofocus = false,
    this.maxLength,
    this.prefixText,
  });

  final String label;
  final TextEditingController controller;
  final bool required;
  final String? hint;
  final String? placeholder;
  final String? error;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onSubmitted;
  final bool enabled;
  final bool autofocus;
  final int? maxLength;
  final String? prefixText;

  @override
  State<HmsTextField> createState() => _HmsTextFieldState();
}

class _HmsTextFieldState extends State<HmsTextField> {
  bool _revealed = false;

  @override
  Widget build(BuildContext context) {
    final label = widget.label;
    final controller = widget.controller;
    final required = widget.required;
    final hint = widget.hint;
    final placeholder = widget.placeholder;
    final error = widget.error;
    final enabled = widget.enabled;
    final autofocus = widget.autofocus;
    final textInputAction = widget.textInputAction;
    final autofillHints = widget.autofillHints;
    final inputFormatters = widget.inputFormatters;
    final onSubmitted = widget.onSubmitted;
    final maxLength = widget.maxLength;
    final prefixText = widget.prefixText;
    // A password field hides its text until the user asks to see it.
    final isPassword = widget.obscure;
    final obscure = isPassword && !_revealed;
    final keyboardType = isPassword
        ? TextInputType.visiblePassword
        : widget.keyboardType;
    final toggleLabel = _revealed
        ? context.l10n.hidePassword
        : context.l10n.showPassword;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: AppRadii.input,
      borderSide: BorderSide(color: color),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The visible label is excluded from semantics: the field below
        // carries it, so a screen reader announces "Password, text field".
        ExcludeSemantics(
          child: Text(
            required ? '$label *' : label,
            style: AppTypography.small(weight: FontWeight.w500),
          ),
        ),
        const SizedBox(height: AppSpacing.x1_5),
        Semantics(
          label: label,
          textField: true,
          child: TextField(
            controller: controller,
            enabled: enabled,
            autofocus: autofocus,
            obscureText: obscure,
            enableSuggestions: !obscure,
            autocorrect: false,
            keyboardType: keyboardType,
            textInputAction: textInputAction,
            autofillHints: autofillHints,
            inputFormatters: inputFormatters,
            onSubmitted: onSubmitted,
            maxLength: maxLength,
            cursorColor: AppColors.onCard,
            style: AppTypography.body(),
            decoration: InputDecoration(
              hintText: placeholder,
              hintStyle: AppTypography.body(color: AppColors.onCardMuted),
              prefixText: prefixText,
              prefixStyle: AppTypography.body(),
              suffixIcon: isPassword
                  ? IconButton(
                      tooltip: toggleLabel,
                      onPressed: enabled
                          ? () => setState(() => _revealed = !_revealed)
                          : null,
                      icon: Icon(
                        _revealed ? LucideIcons.eyeOff : LucideIcons.eye,
                        size: 18,
                        color: AppColors.onCardMuted,
                      ),
                    )
                  : null,
              counterText: '',
              filled: true,
              fillColor: AppColors.cardRaised,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.x3,
                vertical: 13,
              ),
              border: border(AppColors.onCardLineStrong),
              enabledBorder: border(
                error == null
                    ? AppColors.onCardLineStrong
                    : const Color(0xFFF5BCB6),
              ),
              focusedBorder: border(AppColors.brand300),
              disabledBorder: border(AppColors.onCardLine),
            ),
          ),
        ),
        if (error != null || hint != null) ...[
          const SizedBox(height: AppSpacing.x1),
          Text(
            error ?? hint!,
            style: AppTypography.caption(
              color: error == null ? AppColors.onCard : const Color(0xFFFBDEDB),
            ),
          ),
        ],
      ],
    );
  }
}
