import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/failures.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_area.dart';
import '../../../data/models/teacher_review.dart';
import '../../../data/repositories/review_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../bloc/write_review_cubit.dart';
import '../bloc/write_review_state.dart';
import '../logic/review_rules.dart';
import 'widgets/star_rating_input.dart';

/// Write or edit a review of a teacher (PHASE_013): 1–5 stars and an
/// optional comment up to 500 characters.
class WriteReviewSheet extends StatefulWidget {
  const WriteReviewSheet({
    super.key,
    this.initialComment = '',
    this.editing = false,
  });

  final String initialComment;
  final bool editing;

  /// Opens the sheet; true when the review was saved (shows a snackbar).
  static Future<bool> show(
    BuildContext context, {
    required String teacherId,
    required String studentId,
    TeacherReview? existing,
  }) async {
    final reviews = context.read<ReviewRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    final saved = await AppBottomSheet.show<bool>(
      context,
      builder: (_) => BlocProvider<WriteReviewCubit>(
        create: (_) => WriteReviewCubit(
          reviews,
          teacherId: teacherId,
          studentId: studentId,
          existing: existing,
        ),
        child: WriteReviewSheet(
          initialComment: existing?.comment ?? '',
          editing: existing != null,
        ),
      ),
    );
    if (saved ?? false) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.reviewSavedMessage)));
    }
    return saved ?? false;
  }

  @override
  State<WriteReviewSheet> createState() => _WriteReviewSheetState();
}

class _WriteReviewSheetState extends State<WriteReviewSheet> {
  late final TextEditingController _comment = TextEditingController(
    text: widget.initialComment,
  );

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  static String? _error(ValidationReason? reason, AppLocalizations l10n) =>
      switch (reason) {
        null => null,
        ValidationReason.reviewTooLong => l10n.reviewTooLongError,
        ValidationReason.reviewNotAllowed => l10n.reviewNotAllowedError,
        ValidationReason.network => l10n.errorNoConnection,
        _ => l10n.errorSomethingWentWrong,
      };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    return BlocConsumer<WriteReviewCubit, WriteReviewState>(
      listenWhen: (a, b) => b.status == WriteReviewStatus.saved,
      listener: (context, _) => Navigator.of(context).pop(true),
      builder: (context, state) {
        final cubit = context.read<WriteReviewCubit>();
        final error = state.commentTooLong
            ? l10n.reviewTooLongError
            : _error(state.error, l10n);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                widget.editing ? l10n.editReviewTitle : l10n.writeReviewTitle,
                style: AppTextStyles.pageTitle.copyWith(color: colors.ink),
              ),
            ),
            const SizedBox(height: AppSpacing.space2),
            Text(
              l10n.writeReviewSubtitle,
              style: AppTextStyles.helper.copyWith(color: colors.inkMuted),
            ),
            const SizedBox(height: AppSpacing.space4),
            StarRatingInput(
              value: state.rating,
              onChanged: cubit.ratingChanged,
            ),
            const SizedBox(height: AppSpacing.space4),
            AppTextArea(
              label: l10n.reviewCommentLabel,
              controller: _comment,
              maxLength: ReviewRules.maxCommentLength,
              height: 120,
              placeholder: l10n.reviewCommentPlaceholder,
              onChanged: cubit.commentChanged,
            ),
            if (error != null) ...<Widget>[
              const SizedBox(height: AppSpacing.space2),
              Text(
                error,
                style: AppTextStyles.helper.copyWith(color: colors.danger),
              ),
            ],
            const SizedBox(height: AppSpacing.space4),
            AppButton(
              label: widget.editing
                  ? l10n.saveReviewAction
                  : l10n.postReviewAction,
              loading: state.status == WriteReviewStatus.saving,
              onPressed: state.canSave ? cubit.submit : null,
            ),
            const SizedBox(height: AppSpacing.space2),
            SizedBox(
              height: 48,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                style: TextButton.styleFrom(
                  foregroundColor: colors.brand700,
                  textStyle: AppTextStyles.label,
                ),
                child: Text(l10n.cancelAction),
              ),
            ),
          ],
        );
      },
    );
  }
}
