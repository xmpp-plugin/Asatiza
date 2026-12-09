import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../l10n/app_localizations.dart';

/// Shown instead of the message box after the viewer blocked [name]
/// (PHASE_013): "You blocked {name}." and Unblock.
class BlockedChatBar extends StatelessWidget {
  const BlockedChatBar({
    required this.name,
    required this.onUnblock,
    super.key,
    this.busy = false,
  });

  final String name;
  final VoidCallback onUnblock;

  /// Unblocking is running (spinner, button disabled).
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.space4,
          vertical: AppSpacing.space3,
        ),
        decoration: BoxDecoration(
          color: colors.surface000,
          border: Border(top: BorderSide(color: colors.line)),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                l10n.chatYouBlockedMessage(name),
                style: AppTextStyles.helper.copyWith(color: colors.inkMuted),
              ),
            ),
            const SizedBox(width: AppSpacing.space3),
            AppButton(
              label: l10n.unblockAction,
              size: AppButtonSize.small,
              variant: AppButtonVariant.secondary,
              expand: false,
              loading: busy,
              onPressed: busy ? null : onUnblock,
            ),
          ],
        ),
      ),
    );
  }
}
