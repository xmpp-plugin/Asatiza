import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../l10n/app_localizations.dart';

/// Five tappable stars for writing a review (PHASE_013).
class StarRatingInput extends StatelessWidget {
  const StarRatingInput({
    required this.value,
    required this.onChanged,
    super.key,
  });

  /// 0 (none chosen) to 5.
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        for (var star = 1; star <= 5; star++)
          Semantics(
            button: true,
            selected: star <= value,
            label: l10n.starsLabel(star),
            child: InkResponse(
              onTap: () => onChanged(star),
              radius: 26,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  '★',
                  style: TextStyle(
                    fontSize: 36,
                    height: 1,
                    color: star <= value ? colors.gold500 : colors.line,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
