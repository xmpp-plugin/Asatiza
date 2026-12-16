import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../l10n/app_localizations.dart';
import '../../logic/certificate_status.dart';

/// Verification card of the teacher menu drawer (artboard 25c): one of
/// three states. [onUpload] is used by [CertificateStatus.none],
/// [onOpenCertificate] by [CertificateStatus.inReview].
class CertificateStatusCard extends StatelessWidget {
  const CertificateStatusCard({
    required this.status,
    required this.onUpload,
    required this.onOpenCertificate,
    super.key,
  });

  final CertificateStatus status;
  final VoidCallback onUpload;
  final VoidCallback? onOpenCertificate;

  /// Gold card border of the "no certificate" state (artboard value).
  static const Color _goldBorder = Color(0xFFE6D3A3);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    final titleStyle = AppTextStyles.sectionTitle.copyWith(color: colors.ink);

    Widget iconCircle(Widget child, Color background) => Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Center(child: child),
    );

    Widget body({
      required Widget icon,
      required Widget title,
      required String message,
      required Color messageColor,
    }) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        icon,
        const SizedBox(width: AppSpacing.space3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              title,
              const SizedBox(height: AppSpacing.space1),
              Text(
                message,
                style: AppTextStyles.helper.copyWith(color: messageColor),
              ),
            ],
          ),
        ),
      ],
    );

    switch (status) {
      case CertificateStatus.none:
        return Container(
          padding: const EdgeInsets.all(AppSpacing.gap14),
          decoration: BoxDecoration(
            color: colors.gold100,
            border: Border.all(color: _goldBorder),
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              body(
                icon: iconCircle(
                  AppIcon(AppIcon.shield, size: 20, color: colors.gold700),
                  colors.surface000,
                ),
                title: Text(
                  l10n.certificateGetVerifiedTitle,
                  style: titleStyle,
                ),
                message: l10n.certificateGetVerifiedMessage,
                messageColor: colors.ink,
              ),
              const SizedBox(height: AppSpacing.space3),
              Material(
                color: colors.brand600,
                shape: const StadiumBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onUpload,
                  child: SizedBox(
                    height: 40,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        AppIcon(
                          AppIcon.upload,
                          size: 18,
                          color: colors.onBrand,
                        ),
                        const SizedBox(width: AppSpacing.space2),
                        Text(
                          l10n.uploadCertificateAction,
                          style: AppTextStyles.label.copyWith(
                            color: colors.onBrand,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      case CertificateStatus.inReview:
        return Container(
          padding: const EdgeInsets.all(AppSpacing.gap14),
          decoration: BoxDecoration(
            color: colors.surface000,
            border: Border.all(color: colors.line),
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              body(
                icon: iconCircle(
                  AppIcon(AppIcon.clock, size: 20, color: colors.gold700),
                  colors.gold100,
                ),
                title: Wrap(
                  spacing: AppSpacing.space2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(l10n.certificateViewerTitle, style: titleStyle),
                    Container(
                      height: 22,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.space2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.gold100,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        l10n.certificateInReviewChip,
                        style: AppTextStyles.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.gold700,
                        ),
                      ),
                    ),
                  ],
                ),
                message: l10n.certificateInReviewMessage,
                messageColor: colors.inkMuted,
              ),
              if (onOpenCertificate != null)
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: 48,
                    top: AppSpacing.gap6,
                  ),
                  child: InkWell(
                    onTap: onOpenCertificate,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 32),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            l10n.openCertificateAction,
                            style: AppTextStyles.label.copyWith(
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
        );
      case CertificateStatus.approved:
        return Container(
          padding: const EdgeInsets.all(AppSpacing.gap14),
          decoration: BoxDecoration(
            color: colors.brand100,
            borderRadius: BorderRadius.circular(AppRadius.lg),
          ),
          child: body(
            icon: iconCircle(
              AppIcon(
                AppIcon.check,
                size: 20,
                strokeWidth: 3.2,
                color: colors.onGold,
              ),
              colors.gold500,
            ),
            title: Text(l10n.verifiedTeacher, style: titleStyle),
            message: l10n.certificateApprovedMessage,
            messageColor: colors.brand700,
          ),
        );
    }
  }
}
