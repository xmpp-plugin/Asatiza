import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_area.dart';
import '../../../l10n/app_localizations.dart';
import '../logic/review_rules.dart';

/// The teacher's one reply to a review (PHASE_013): write, edit, or clear
/// the text to remove it. Completes with the text, or null when cancelled.
class ReplySheet extends StatefulWidget {
  const ReplySheet({super.key, this.initial = ''});

  final String initial;

  static Future<String?> show(BuildContext context, {String? initial}) =>
      AppBottomSheet.show<String>(
        context,
        builder: (_) => ReplySheet(initial: initial ?? ''),
      );

  @override
  State<ReplySheet> createState() => _ReplySheetState();
}

class _ReplySheetState extends State<ReplySheet> {
  late final TextEditingController _text = TextEditingController(
    text: widget.initial,
  );

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    final valid = ReviewRules.isValidReply(_text.text);
    final removing =
        widget.initial.isNotEmpty && ReviewRules.normalise(_text.text) == null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Semantics(
          header: true,
          child: Text(
            widget.initial.isEmpty ? l10n.replyTitle : l10n.editReplyTitle,
            style: AppTextStyles.pageTitle.copyWith(color: colors.ink),
          ),
        ),
        const SizedBox(height: AppSpacing.space2),
        Text(
          l10n.replySubtitle,
          style: AppTextStyles.helper.copyWith(color: colors.inkMuted),
        ),
        const SizedBox(height: AppSpacing.space4),
        AppTextArea(
          controller: _text,
          maxLength: ReviewRules.maxReplyLength,
          height: 120,
          placeholder: l10n.replyPlaceholder,
        ),
        if (!valid) ...<Widget>[
          const SizedBox(height: AppSpacing.space2),
          Text(
            l10n.replyTooLongError,
            style: AppTextStyles.helper.copyWith(color: colors.danger),
          ),
        ],
        const SizedBox(height: AppSpacing.space4),
        AppButton(
          label: removing ? l10n.removeReplyAction : l10n.saveReplyAction,
          variant: removing
              ? AppButtonVariant.danger
              : AppButtonVariant.primary,
          onPressed:
              valid && (removing || ReviewRules.normalise(_text.text) != null)
              ? () => Navigator.of(context).pop(_text.text)
              : null,
        ),
        const SizedBox(height: AppSpacing.space2),
        SizedBox(
          height: 48,
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              foregroundColor: colors.brand700,
              textStyle: AppTextStyles.label,
            ),
            child: Text(l10n.cancelAction),
          ),
        ),
      ],
    );
  }
}
