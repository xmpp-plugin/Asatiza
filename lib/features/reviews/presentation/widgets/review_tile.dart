import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/relative_time_formatter.dart';
import '../../../../core/widgets/app_avatar.dart';
import '../../../../core/widgets/app_icon.dart';
import '../../../../core/widgets/rating_stars.dart';
import '../../../../data/models/teacher_review.dart';
import '../../../../l10n/app_localizations.dart';

/// One review (PHASE_013): the student's photo and name, stars, time,
/// "Edited", the comment and the teacher's reply. [onOptions] opens the ⋮
/// menu (edit / delete / reply / report, chosen by the screen).
class ReviewTile extends StatelessWidget {
  const ReviewTile({required this.review, super.key, this.onOptions});

  final TeacherReview review;
  final VoidCallback? onOptions;

  static const RelativeTimeFormatter _time = RelativeTimeFormatter();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    final meta = AppTextStyles.helper.copyWith(color: colors.inkMuted);
    final student = review.student;
    final comment = review.comment;
    final reply = review.reply;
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (student != null)
                AppAvatar(profile: student, size: 40)
              else
                const SizedBox.square(dimension: 40),
              const SizedBox(width: AppSpacing.space3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      student?.fullName ?? l10n.reviewStudentFallback,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.nameMd.copyWith(color: colors.ink),
                    ),
                    const SizedBox(height: AppSpacing.gap2),
                    Row(
                      children: <Widget>[
                        RatingStars(
                          rating: review.rating.toDouble(),
                          size: 14,
                          semanticLabel: l10n.starsLabel(review.rating),
                        ),
                        const SizedBox(width: AppSpacing.gap6),
                        Flexible(
                          child: Text(
                            review.isEdited
                                ? '${_time.format(review.createdAt, l10n)} · '
                                      '${l10n.reviewEditedLabel}'
                                : _time.format(review.createdAt, l10n),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: meta,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onOptions != null)
                IconButton(
                  onPressed: onOptions,
                  tooltip: l10n.reviewOptionsAction,
                  icon: AppIcon(AppIcon.more, size: 20, color: colors.inkMuted),
                ),
            ],
          ),
          if (review.isHidden) ...<Widget>[
            const SizedBox(height: AppSpacing.space2),
            Text(
              l10n.reviewHiddenLabel,
              style: AppTextStyles.helper.copyWith(color: colors.danger),
            ),
          ],
          if (comment != null) ...<Widget>[
            const SizedBox(height: AppSpacing.space2),
            Text(
              comment,
              style: AppTextStyles.body.copyWith(color: colors.ink),
            ),
          ],
          if (reply != null) ...<Widget>[
            const SizedBox(height: AppSpacing.space3),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.space3),
              decoration: BoxDecoration(
                color: colors.surface100,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    l10n.teacherReplyLabel,
                    style: AppTextStyles.helperStrong.copyWith(
                      color: colors.ink,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.gap2),
                  Text(
                    reply,
                    style: AppTextStyles.body.copyWith(color: colors.ink),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
