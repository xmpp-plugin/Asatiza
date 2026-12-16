import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import 'app_bottom_sheet.dart';
import 'app_icon.dart';
import 'settings_tile.dart';

/// The post ⋯ menu (PHASE_015), the same on Home, Post detail, Search
/// results and My posts. Own post: Edit post, Delete post (red). Someone
/// else's: View profile, Report post. Then Cancel. The chosen callback runs
/// after the sheet has closed; Cancel or tapping outside runs nothing.
class PostOptionsSheet extends StatelessWidget {
  const PostOptionsSheet({
    required this.isOwn,
    required this.onEdit,
    required this.onDelete,
    required this.onViewProfile,
    required this.onReport,
    super.key,
  });

  final bool isOwn;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onViewProfile;
  final VoidCallback onReport;

  /// Shows the menu and runs the chosen action.
  static Future<void> show(
    BuildContext context, {
    required bool isOwn,
    required VoidCallback onEdit,
    required VoidCallback onDelete,
    required VoidCallback onViewProfile,
    required VoidCallback onReport,
  }) async {
    final action = await AppBottomSheet.show<VoidCallback>(
      context,
      builder: (_) => PostOptionsSheet(
        isOwn: isOwn,
        onEdit: onEdit,
        onDelete: onDelete,
        onViewProfile: onViewProfile,
        onReport: onReport,
      ),
    );
    action?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    void choose(VoidCallback action) => Navigator.of(context).pop(action);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (isOwn) ...<Widget>[
          SettingsTile(
            icon: AppIcon.pencil,
            label: l10n.editPostAction,
            chevron: false,
            onTap: () => choose(onEdit),
          ),
          SettingsTile(
            icon: AppIcon.trash,
            label: l10n.deletePostAction,
            chevron: false,
            danger: true,
            onTap: () => choose(onDelete),
          ),
        ] else ...<Widget>[
          SettingsTile(
            icon: AppIcon.user,
            label: l10n.viewProfileAction,
            chevron: false,
            onTap: () => choose(onViewProfile),
          ),
          SettingsTile(
            icon: AppIcon.flag,
            label: l10n.reportPostAction,
            chevron: false,
            onTap: () => choose(onReport),
          ),
        ],
        SettingsTile(
          icon: AppIcon.close,
          label: l10n.cancelAction,
          chevron: false,
          onTap: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
