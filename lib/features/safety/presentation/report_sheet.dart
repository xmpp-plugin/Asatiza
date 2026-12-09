import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_checkbox.dart';
import '../../../data/models/enums/report_reason.dart';
import '../../../data/models/post.dart';
import '../../../data/models/profile.dart';
import '../../../data/repositories/block_repository.dart';
import '../../../data/repositories/safety_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../bloc/report_cubit.dart';
import '../bloc/report_state.dart';

/// 22 Report sheet: five reasons, "Also block" + author, Cancel / Report.
/// Reports a post or comment ([show]), a person ([showPerson]) or a teacher
/// review ([showReview], PHASE_013).
class ReportSheet extends StatelessWidget {
  const ReportSheet({
    required this.authorName,
    required this.title,
    super.key,
    this.allowBlock = true,
  });

  /// Shown in "Also block {name}".
  final String authorName;
  final String title;

  /// Offers "Also block" (not when the person is already blocked).
  final bool allowBlock;

  /// Opens the sheet for a post, or a comment when [commentId] is set;
  /// completes with true when a report was sent. Shows a confirmation
  /// snackbar.
  static Future<bool> show(
    BuildContext context, {
    required Post post,
    required Profile author,
    required String reporterId,
    String? commentId,
  }) {
    final l10n = AppLocalizations.of(context);
    return _open(
      context,
      authorName: author.fullName,
      title: commentId == null ? l10n.reportTitle : l10n.reportCommentTitle,
      sentMessage: commentId == null
          ? l10n.reportSentMessage
          : l10n.reportCommentSentMessage,
      create: (safety, blocks) => ReportCubit(
        safety,
        blocks,
        postId: post.id,
        authorId: author.id,
        reporterId: reporterId,
        commentId: commentId,
      ),
    );
  }

  /// Reports [person] (chat menu, PHASE_013).
  static Future<bool> showPerson(
    BuildContext context, {
    required Profile person,
    required String reporterId,
    bool allowBlock = true,
  }) {
    final l10n = AppLocalizations.of(context);
    return _open(
      context,
      authorName: person.fullName,
      title: l10n.reportPersonTitle(person.fullName),
      sentMessage: l10n.reportPersonSentMessage,
      allowBlock: allowBlock,
      create: (safety, blocks) => ReportCubit(
        safety,
        blocks,
        authorId: person.id,
        reporterId: reporterId,
      ),
    );
  }

  /// Reports the review [reviewId] written by [authorId] (PHASE_013).
  static Future<bool> showReview(
    BuildContext context, {
    required String reviewId,
    required String authorId,
    required String authorName,
    required String reporterId,
  }) {
    final l10n = AppLocalizations.of(context);
    return _open(
      context,
      authorName: authorName,
      title: l10n.reportReviewTitle,
      sentMessage: l10n.reportReviewSentMessage,
      create: (safety, blocks) => ReportCubit(
        safety,
        blocks,
        authorId: authorId,
        reporterId: reporterId,
        reviewId: reviewId,
      ),
    );
  }

  static Future<bool> _open(
    BuildContext context, {
    required String authorName,
    required String title,
    required String sentMessage,
    required ReportCubit Function(SafetyRepository, BlockRepository) create,
    bool allowBlock = true,
  }) async {
    final safety = context.read<SafetyRepository>();
    final blocks = context.read<BlockRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final sent = await AppBottomSheet.show<bool>(
      context,
      builder: (_) => BlocProvider<ReportCubit>(
        create: (_) => create(safety, blocks),
        child: ReportSheet(
          authorName: authorName,
          title: title,
          allowBlock: allowBlock,
        ),
      ),
    );
    if (sent ?? false) {
      messenger.showSnackBar(SnackBar(content: Text(sentMessage)));
    }
    return sent ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<ReportCubit>();

    return BlocConsumer<ReportCubit, ReportState>(
      listenWhen: (a, b) =>
          a.status != b.status && b.status == ReportStatus.sent,
      listener: (context, _) => Navigator.of(context).pop(true),
      builder: (context, state) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text(
              title,
              style: AppTextStyles.titleLg.copyWith(color: colors.ink),
            ),
          ),
          const SizedBox(height: AppSpacing.space2),
          Text(
            l10n.reportSubtitle,
            style: AppTextStyles.body.copyWith(color: colors.inkMuted),
          ),
          const SizedBox(height: AppSpacing.gap14),
          for (final reason in ReportReason.values) ...<Widget>[
            if (reason != ReportReason.values.first)
              const SizedBox(height: AppSpacing.space2),
            _ReasonTile(
              label: reason.label(l10n),
              selected: state.reason == reason,
              onTap: () => cubit.reasonSelected(reason),
            ),
          ],
          if (allowBlock) ...<Widget>[
            const SizedBox(height: AppSpacing.gap14),
            AppCheckbox(
              value: state.alsoBlock,
              onChanged: cubit.alsoBlockChanged,
              label: Text.rich(
                TextSpan(
                  style: AppTextStyles.body.copyWith(color: colors.ink),
                  children: <InlineSpan>[
                    TextSpan(text: l10n.alsoBlockPrefix),
                    TextSpan(
                      text: authorName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(text: l10n.alsoBlockSuffix),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.gap14),
          Row(
            children: <Widget>[
              Expanded(
                child: AppButton(
                  label: l10n.cancelAction,
                  variant: AppButtonVariant.secondary,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: AppSpacing.gap10),
              Expanded(
                child: AppButton(
                  label: l10n.reportAction,
                  variant: AppButtonVariant.danger,
                  loading: state.status == ReportStatus.sending,
                  onPressed: state.canSend ? cubit.submit : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Radio option row: 22 px ring and label.
class _ReasonTile extends StatelessWidget {
  const _ReasonTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Material(
        color: selected ? colors.brand100 : colors.surface000,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(
            color: selected ? colors.brand600 : colors.line,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSpacing.gap14,
              vertical: AppSpacing.space3,
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? colors.brand600 : colors.inkMuted,
                      width: 2,
                    ),
                  ),
                  child: selected
                      ? Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: colors.brand600,
                            shape: BoxShape.circle,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: AppSpacing.space3),
                Expanded(
                  child: Text(
                    label,
                    style: AppTextStyles.nameMd.copyWith(color: colors.ink),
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
