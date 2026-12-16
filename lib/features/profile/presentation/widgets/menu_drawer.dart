import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_cubit.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/app_switch.dart';
import '../../../../core/widgets/settings_tile.dart';
import '../../../../data/models/enums/learner_age_group.dart';
import '../../../../data/models/profile.dart';
import '../../../../data/repositories/connection_repository.dart';
import '../../../../data/repositories/profile_repository.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../settings/presentation/delete_account_sheet.dart';
import '../../../settings/presentation/log_out_sheet.dart';
import '../../../settings/presentation/policy_screen.dart';
import '../../../settings/presentation/settings_screen.dart';
import '../../bloc/my_profile_cubit.dart';
import '../../bloc/my_profile_state.dart';
import '../../logic/certificate_status_rules.dart';
import 'certificate_status_card.dart';

/// Menu drawer of the 4 main tabs (PHASE_014, artboards 25a student / 25b
/// teacher): header with View profile, My activity, Learning (student) or
/// Verification (teacher), Settings, Privacy & safety, and a fixed footer
/// with Log out, Delete account and the app version.
///
/// Uses the existing [MyProfileCubit] (created when the drawer opens, closed
/// with it). Every row closes the drawer, then opens its screen.
class MenuDrawer extends StatelessWidget {
  const MenuDrawer({super.key});

  static const double width = 312;

  @override
  Widget build(BuildContext context) {
    final user = context.select<SessionCubit, Profile?>((c) => c.state.user);
    if (user == null) {
      return const SizedBox.shrink();
    }
    final colors = Theme.of(context).extension<AppColors>()!;
    return Drawer(
      width: width,
      backgroundColor: colors.surface100,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadiusDirectional.horizontal(
          end: Radius.circular(AppRadius.xl),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: BlocProvider<MyProfileCubit>(
        create: (context) => MyProfileCubit(
          context.read<ProfileRepository>(),
          context.read<ConnectionRepository>(),
          viewerId: user.id,
        ),
        child: BlocBuilder<MyProfileCubit, MyProfileState>(
          builder: (context, state) =>
              _MenuContent(profile: state.profile ?? user, state: state),
        ),
      ),
    );
  }
}

class _MenuContent extends StatelessWidget {
  const _MenuContent({required this.profile, required this.state});

  final Profile profile;
  final MyProfileState state;

  static const CertificateStatusRules _rules = CertificateStatusRules();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    final p = profile;
    final router = GoRouter.of(context);

    /// Closes the drawer, then opens [location].
    void open(String location) {
      Scaffold.maybeOf(context)?.closeDrawer();
      router.push(location);
    }

    Future<void> logOut() async {
      final session = context.read<SessionCubit>();
      if (await LogOutSheet.show(context)) {
        await session.logOut();
      }
    }

    Future<void> deleteAccount() async {
      final session = context.read<SessionCubit>();
      if (await DeleteAccountSheet.show(context, userId: p.id)) {
        await session.logOut();
      }
    }

    final t = p.teacherDetails;
    final certificates = t?.certificatePaths ?? const <String>[];
    final average = t?.ratingAverage;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Header(
          profile: p,
          onClose: () => Scaffold.maybeOf(context)?.closeDrawer(),
          onViewProfile: () => open(AppRoutes.myProfile),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.space3,
              AppSpacing.gap14,
              AppSpacing.space3,
              AppSpacing.gap14,
            ),
            children: <Widget>[
              _Section(
                title: l10n.myActivityLabel,
                children: <Widget>[
                  _ActivityRow(
                    icon: AppIcon(
                      AppIcon.document,
                      size: 22,
                      color: colors.brand700,
                    ),
                    label: l10n.myPostsLabel,
                    onTap: () => open(AppRoutes.myPosts),
                  ),
                  _ActivityRow(
                    icon: AppIcon(
                      AppIcon.people,
                      size: 22,
                      color: colors.brand700,
                    ),
                    label: l10n.statConnections,
                    trailing: Text(
                      '${state.connectionCount}',
                      style: AppTextStyles.helper.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                    onTap: () => open(AppRoutes.connections),
                    last: !p.isTeacher,
                  ),
                  if (p.isTeacher)
                    _ActivityRow(
                      icon: Text(
                        '☆',
                        style: TextStyle(
                          fontSize: 22,
                          height: 1,
                          color: colors.brand700,
                        ),
                      ),
                      label: l10n.reviewsTitle,
                      trailing: Text(
                        average == null
                            ? l10n.noReviewsTitle
                            : l10n.ratingShortLabel(
                                average.toStringAsFixed(1),
                                t!.ratingCount,
                              ),
                        style: AppTextStyles.helper.copyWith(
                          color: average == null ? colors.inkMuted : colors.ink,
                        ),
                      ),
                      onTap: () => open(AppRoutes.teacherReviews(p.id)),
                      last: true,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.gap14),
              if (p.isTeacher)
                _Section(
                  title: l10n.verificationLabel,
                  card: false,
                  children: <Widget>[
                    CertificateStatusCard(
                      status: _rules.statusOf(
                        isVerified: p.isVerified,
                        certificateCount: certificates.length,
                      ),
                      onUpload: () => open(AppRoutes.editProfile),
                      onOpenCertificate: certificates.isEmpty
                          ? null
                          : () =>
                                open(AppRoutes.certificate(certificates.first)),
                    ),
                  ],
                )
              else
                _Section(
                  title: l10n.learningLabel,
                  children: <Widget>[
                    _LookingRow(
                      value: p.studentDetails?.lookingForTeacher ?? false,
                      onChanged: context.read<MyProfileCubit>().lookingChanged,
                    ),
                  ],
                ),
              const SizedBox(height: AppSpacing.gap14),
              _Section(
                children: <Widget>[
                  SettingsTile(
                    icon: AppIcon.settings,
                    label: l10n.settingsTitle,
                    onTap: () => open(AppRoutes.settings),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.gap14),
              _Section(
                title: l10n.settingsPrivacySafety,
                children: <Widget>[
                  SettingsTile(
                    icon: AppIcon.ban,
                    label: l10n.blockedUsersTitle,
                    onTap: () => open(AppRoutes.blockedUsers),
                  ),
                  SettingsTile(
                    icon: AppIcon.shield,
                    label: l10n.contentPolicyTitle,
                    onTap: () =>
                        open(AppRoutes.policy(PolicyPage.content.name)),
                  ),
                  SettingsTile(
                    icon: AppIcon.document,
                    label: l10n.privacyPolicyTitle,
                    onTap: () =>
                        open(AppRoutes.policy(PolicyPage.privacy.name)),
                  ),
                  SettingsTile(
                    icon: AppIcon.document,
                    label: l10n.termsTitle,
                    onTap: () => open(AppRoutes.policy(PolicyPage.terms.name)),
                  ),
                ],
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: colors.line)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSpacing.space3,
                AppSpacing.space2,
                AppSpacing.space3,
                AppSpacing.space3,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  _FooterAction(
                    icon: AppIcon.logOut,
                    label: l10n.logOutAction,
                    onTap: logOut,
                  ),
                  // Kept apart from Log out so it is not tapped by mistake;
                  // the sheet still asks to confirm.
                  const SizedBox(height: AppSpacing.space1),
                  _FooterAction(
                    icon: AppIcon.trash,
                    label: l10n.deleteAccountAction,
                    onTap: deleteAccount,
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSpacing.gap14,
                    ),
                    child: Text(
                      l10n.appVersionLabel(SettingsScreen.appVersion),
                      style: AppTextStyles.caption.copyWith(
                        fontWeight: FontWeight.w400,
                        color: colors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 48 px red footer row (Log out, Delete account).
class _FooterAction extends StatelessWidget {
  const _FooterAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.optionCard),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.gap14,
            ),
            child: Row(
              children: <Widget>[
                AppIcon(icon, size: 22, color: colors.danger),
                const SizedBox(width: AppSpacing.gap14),
                Text(
                  label,
                  style: AppTextStyles.bodyMd.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colors.danger,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Brand-tinted header: 56 px avatar, name, role line, ✕, View profile ›.
class _Header extends StatelessWidget {
  const _Header({
    required this.profile,
    required this.onClose,
    required this.onViewProfile,
  });

  final Profile profile;
  final VoidCallback onClose;
  final VoidCallback onViewProfile;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    final p = profile;
    final s = p.studentDetails;
    final role = p.isTeacher
        ? (p.headline ?? l10n.roleTeacher)
        : <String>[
            l10n.roleStudent,
            if (s?.ageGroup != null)
              l10n.learnerLabel(s!.ageGroup!.label(l10n)),
            ?p.city,
          ].join(' · ');

    return ColoredBox(
      color: colors.brand100,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.space4,
            AppSpacing.space5,
            AppSpacing.space1,
            AppSpacing.gap14,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: colors.surface000, width: 3),
                    ),
                    child: AppAvatar(profile: p, size: 56),
                  ),
                  const SizedBox(width: AppSpacing.space3),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.space1),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Semantics(
                            header: true,
                            child: Text(
                              p.fullName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.displayMd.copyWith(
                                fontSize: 20,
                                height: 26 / 20,
                                color: colors.ink,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.gap2),
                          Text(
                            role,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.helper.copyWith(
                              color: colors.brand700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.closeMenuLabel,
                    onPressed: onClose,
                    icon: AppIcon(
                      AppIcon.close,
                      size: 22,
                      color: colors.brand700,
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 68),
                child: InkWell(
                  onTap: onViewProfile,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 32),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          l10n.viewProfileAction,
                          style: AppTextStyles.label.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.brand700,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.space1),
                        AppIcon(
                          AppIcon.chevronRight,
                          size: 16,
                          strokeWidth: 2.2,
                          color: colors.brand700,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Optional uppercase label above a white card (Settings card style), or
/// above bare [children] when [card] is false.
class _Section extends StatelessWidget {
  const _Section({required this.children, this.title, this.card = true});

  final String? title;
  final List<Widget> children;
  final bool card;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (title != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpacing.gap6,
              0,
              AppSpacing.gap6,
              AppSpacing.gap6,
            ),
            child: Semantics(
              header: true,
              child: Text(
                title!.toUpperCase(),
                style: AppTextStyles.caption.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.48,
                  color: colors.inkMuted,
                ),
              ),
            ),
          ),
        if (card)
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surface000,
                border: Border.all(color: colors.line),
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Column(children: children),
              ),
            ),
          )
        else
          ...children,
      ],
    );
  }
}

/// 48 px activity row: 22 px icon (brand colour, given by the caller),
/// label and an optional trailing value.
class _ActivityRow extends StatelessWidget {
  const _ActivityRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.trailing,
    this.last = false,
  });

  final Widget icon;
  final String label;
  final Widget? trailing;
  final VoidCallback onTap;

  /// The last row has no divider under it.
  final bool last;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return InkWell(
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.gap14),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: colors.line)),
        ),
        child: Row(
          children: <Widget>[
            SizedBox(width: 22, child: Center(child: icon)),
            const SizedBox(width: AppSpacing.gap14),
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.bodyMd.copyWith(
                  fontWeight: FontWeight.w500,
                  color: colors.ink,
                ),
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// "Looking for a teacher" switch row; saves straight away.
class _LookingRow extends StatelessWidget {
  const _LookingRow({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.gap14,
        vertical: AppSpacing.space3,
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  l10n.lookingForTeacherLabel,
                  style: AppTextStyles.bodyMd.copyWith(
                    fontWeight: FontWeight.w500,
                    color: colors.ink,
                  ),
                ),
                Text(
                  l10n.lookingSwitchHint,
                  style: AppTextStyles.helper.copyWith(color: colors.inkMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.space3),
          AppSwitch(
            value: value,
            onChanged: onChanged,
            semanticLabel: l10n.lookingForTeacherLabel,
          ),
        ],
      ),
    );
  }
}
