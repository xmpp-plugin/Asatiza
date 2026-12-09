import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/rating_stars.dart';
import '../../../../l10n/app_localizations.dart';
import '../../logic/review_rules.dart';

/// "★★★★★ 4.8 · 12 reviews" from 3 visible reviews on; below that "New
/// teacher — not enough reviews yet", or nothing when [compact] (cards and
/// search rows) (PHASE_013).
class RatingSummary extends StatelessWidget {
  const RatingSummary({
    required this.average,
    required this.count,
    super.key,
    this.compact = false,
  });

  final double? average;
  final int count;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    final value = average;
    if (!ReviewRules.showSummary(count) || value == null) {
      return compact
          ? const SizedBox.shrink()
          : Text(
              l10n.notEnoughReviewsLabel,
              style: AppTextStyles.helper.copyWith(color: colors.inkMuted),
            );
    }
    final label = l10n.ratingSummaryLabel(value.toStringAsFixed(1), count);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          RatingStars(rating: value, size: compact ? 13 : 16),
          const SizedBox(width: AppSpacing.gap6),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  (compact ? AppTextStyles.helper : AppTextStyles.helperStrong)
                      .copyWith(color: compact ? colors.inkMuted : colors.ink),
            ),
          ),
        ],
      ),
    );
  }
}
