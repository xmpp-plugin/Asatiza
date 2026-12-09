import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Five read-only stars (PHASE_013): [rating] rounded to whole stars, filled
/// in gold, the rest in the line colour. Text glyphs, so no icon asset.
class RatingStars extends StatelessWidget {
  const RatingStars({
    required this.rating,
    super.key,
    this.size = 16,
    this.semanticLabel,
  });

  /// 0–5; rounded for display.
  final double rating;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final filled = rating.round().clamp(0, 5);
    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel != null,
      child: Text.rich(
        TextSpan(
          children: <InlineSpan>[
            for (var i = 0; i < 5; i++)
              TextSpan(
                text: '★',
                style: TextStyle(
                  color: i < filled ? colors.gold500 : colors.line,
                ),
              ),
          ],
        ),
        style: TextStyle(fontSize: size, height: 1, letterSpacing: 1),
      ),
    );
  }
}
