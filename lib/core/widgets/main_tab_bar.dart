import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/profile.dart';
import '../../l10n/app_localizations.dart';
import '../session/session_cubit.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'app_avatar.dart';
import 'app_icon.dart';
import 'count_badge.dart';
import 'search_field.dart';

/// The one app bar of the 4 main tabs (PHASE_014, artboards 08 / 11 / 12 /
/// 17 / 19): 56 px, the user's 40 px avatar (opens the menu drawer of the
/// shell `Scaffold`), a 44 px search pill and an optional round 44 px
/// action, with a 1 px line under the bar.
///
/// The pill either filters as the user types ([onSearchChanged], with an
/// optional [searchController]) or opens a search screen ([onSearchTap]).
/// Without [actionIcon] there is no action and the pill takes the width
/// (Notifications). A null [onAction] shows the action disabled.
class MainTabBar extends StatefulWidget {
  const MainTabBar({
    required this.placeholder,
    super.key,
    this.actionIcon,
    this.actionLabel,
    this.onAction,
    this.searchLabel,
    this.searchController,
    this.onSearchChanged,
    this.onSearchTap,
    this.actionBadge = 0,
  }) : assert(
         (onSearchChanged == null) != (onSearchTap == null),
         'Give exactly one of onSearchChanged or onSearchTap.',
       ),
       assert(
         (actionIcon == null) == (actionLabel == null),
         'Give both actionIcon and actionLabel, or neither.',
       );

  final String placeholder;

  /// Screen-reader label of the pill; defaults to [placeholder].
  final String? searchLabel;
  final TextEditingController? searchController;
  final ValueChanged<String>? onSearchChanged;
  final VoidCallback? onSearchTap;

  /// Design icon name (see [AppIcon]); null hides the action.
  final String? actionIcon;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// Gold count on the action (active filters); hidden when 0.
  final int actionBadge;

  @override
  State<MainTabBar> createState() => _MainTabBarState();
}

class _MainTabBarState extends State<MainTabBar> {
  TextEditingController? _ownController;

  TextEditingController get _controller =>
      widget.searchController ?? (_ownController ??= TextEditingController());

  @override
  void dispose() {
    _ownController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    final user = context.select<SessionCubit, Profile?>((c) => c.state.user);
    final enabled = widget.onAction != null;

    return Container(
      height: 56,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.space4,
      ),
      decoration: BoxDecoration(
        color: colors.surface100,
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Row(
        children: <Widget>[
          if (user != null) ...<Widget>[
            Semantics(
              button: true,
              label: l10n.openMenuLabel,
              excludeSemantics: true,
              child: InkResponse(
                onTap: () => Scaffold.maybeOf(context)?.openDrawer(),
                radius: 24,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(child: AppAvatar(profile: user, size: 40)),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.space2),
          ],
          Expanded(
            child: widget.onSearchTap != null
                ? _SearchButton(
                    placeholder: widget.placeholder,
                    label: widget.searchLabel ?? widget.placeholder,
                    onTap: widget.onSearchTap!,
                  )
                : SearchField(
                    controller: _controller,
                    placeholder: widget.placeholder,
                    semanticLabel: widget.searchLabel ?? widget.placeholder,
                    onChanged: widget.onSearchChanged!,
                    bar: true,
                  ),
          ),
          if (widget.actionIcon != null) ...<Widget>[
            const SizedBox(width: AppSpacing.space3),
            Semantics(
              button: true,
              enabled: enabled,
              label: widget.actionLabel,
              excludeSemantics: true,
              child: Tooltip(
                message: widget.actionLabel,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Material(
                      color: colors.surface000,
                      shape: CircleBorder(side: BorderSide(color: colors.line)),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: widget.onAction,
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Center(
                            child: AppIcon(
                              widget.actionIcon!,
                              size: 22,
                              color: enabled ? colors.ink : colors.line,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (widget.actionBadge > 0)
                      PositionedDirectional(
                        top: -4,
                        end: -4,
                        child: CountBadge(
                          count: widget.actionBadge,
                          gold: true,
                          ringColor: colors.surface100,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Home's pill: looks like the search field, opens the search screen.
class _SearchButton extends StatelessWidget {
  const _SearchButton({
    required this.placeholder,
    required this.label,
    required this.onTap,
  });

  final String placeholder;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: colors.surface000,
        shape: StadiumBorder(side: BorderSide(color: colors.line)),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: AppSpacing.gap14,
              ),
              child: Row(
                children: <Widget>[
                  AppIcon(AppIcon.search, size: 20, color: colors.inkMuted),
                  const SizedBox(width: AppSpacing.space2),
                  Expanded(
                    child: Text(
                      placeholder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyMd.copyWith(
                        height: 20 / 15,
                        color: colors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
