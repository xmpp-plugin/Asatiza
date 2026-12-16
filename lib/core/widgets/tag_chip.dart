import 'package:flutter/material.dart';

import '../../data/models/enums/post_tag.dart';
import '../../l10n/app_localizations.dart';
import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// 24 px post tag label: brand tint, or gold tint for achievements and
/// class announcements. A `PostTag.custom` tag shows [customTag]
/// (PHASE_015).
class TagChip extends StatelessWidget {
  const TagChip({required this.tag, super.key, this.customTag});

  final PostTag tag;

  /// The post's own tag text, used when [tag] is `PostTag.custom`.
  final String? customTag;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final gold = tag.isGold;
    return Container(
      height: 24,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSpacing.space2,
      ),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: gold ? colors.gold100 : colors.brand100,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Text(
        tag == PostTag.custom && customTag != null
            ? customTag!
            : tag.label(AppLocalizations.of(context)),
        style: AppTextStyles.caption.copyWith(
          fontWeight: FontWeight.w600,
          color: gold ? colors.gold700 : colors.brand700,
        ),
      ),
    );
  }
}
