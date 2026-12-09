import 'package:flutter/material.dart';

import '../../../../core/widgets/app_bottom_sheet.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/settings_tile.dart';
import '../../../../l10n/app_localizations.dart';

/// Chat ⋮ menu (PHASE_013): View profile, Block or Unblock, Report. The
/// chosen action runs after the sheet has closed.
class ChatOptionsSheet extends StatelessWidget {
  const ChatOptionsSheet({
    required this.blockedByMe,
    required this.onProfile,
    required this.onBlock,
    required this.onUnblock,
    required this.onReport,
    super.key,
  });

  /// Shows Unblock instead of Block.
  final bool blockedByMe;
  final VoidCallback onProfile;
  final VoidCallback onBlock;
  final VoidCallback onUnblock;
  final VoidCallback onReport;

  static Future<void> show(
    BuildContext context, {
    required bool blockedByMe,
    required VoidCallback onProfile,
    required VoidCallback onBlock,
    required VoidCallback onUnblock,
    required VoidCallback onReport,
  }) async {
    final picked = await AppBottomSheet.show<VoidCallback>(
      context,
      builder: (_) => ChatOptionsSheet(
        blockedByMe: blockedByMe,
        onProfile: onProfile,
        onBlock: onBlock,
        onUnblock: onUnblock,
        onReport: onReport,
      ),
    );
    picked?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void pick(VoidCallback action) => Navigator.of(context).pop(action);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SettingsTile(
          icon: AppIcon.user,
          label: l10n.viewProfileAction,
          chevron: false,
          onTap: () => pick(onProfile),
        ),
        if (blockedByMe)
          SettingsTile(
            icon: AppIcon.ban,
            label: l10n.unblockAction,
            chevron: false,
            onTap: () => pick(onUnblock),
          )
        else
          SettingsTile(
            icon: AppIcon.ban,
            label: l10n.blockAction,
            chevron: false,
            danger: true,
            onTap: () => pick(onBlock),
          ),
        SettingsTile(
          icon: AppIcon.flag,
          label: l10n.reportAction,
          chevron: false,
          danger: true,
          onTap: () => pick(onReport),
        ),
      ],
    );
  }
}
