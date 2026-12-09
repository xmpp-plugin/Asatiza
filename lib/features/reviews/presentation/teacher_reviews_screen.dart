import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/failures.dart';
import '../../../core/session/session_cubit.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_bottom_sheet.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_icon.dart';
import '../../../core/widgets/back_header.dart';
import '../../../core/widgets/confirm_sheet.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/settings_tile.dart';
import '../../../data/models/enums/user_role.dart';
import '../../../data/models/profile.dart';
import '../../../data/models/teacher_review.dart';
import '../../../data/repositories/review_repository.dart';
import '../../../l10n/app_localizations.dart';
import '../../safety/presentation/report_sheet.dart';
import '../bloc/teacher_reviews_cubit.dart';
import '../bloc/teacher_reviews_state.dart';
import 'reply_sheet.dart';
import 'widgets/rating_summary.dart';
import 'widgets/review_tile.dart';
import 'write_review_sheet.dart';

/// All reviews of one teacher (PHASE_013): the rating summary, "Write a
/// review" / "Edit your review" for an eligible student, and the list.
/// The author edits or deletes; the teacher replies or reports; anyone else
/// reports.
class TeacherReviewsScreen extends StatelessWidget {
  const TeacherReviewsScreen({required this.teacherId, super.key});

  final String teacherId;

  @override
  Widget build(BuildContext context) {
    final viewer = context.select<SessionCubit, Profile?>((c) => c.state.user);
    if (viewer == null) {
      return const SizedBox.shrink();
    }
    return BlocProvider<TeacherReviewsCubit>(
      create: (_) => TeacherReviewsCubit(
        context.read<ReviewRepository>(),
        teacherId: teacherId,
        viewerId: viewer.id,
        viewerIsStudent: viewer.role == UserRole.student,
      ),
      child: _TeacherReviewsView(viewer: viewer, teacherId: teacherId),
    );
  }
}

class _TeacherReviewsView extends StatelessWidget {
  const _TeacherReviewsView({required this.viewer, required this.teacherId});

  final Profile viewer;
  final String teacherId;

  static String _errorText(ValidationReason reason, AppLocalizations l10n) =>
      switch (reason) {
        ValidationReason.replyTooLong => l10n.replyTooLongError,
        ValidationReason.reviewTooLong => l10n.reviewTooLongError,
        ValidationReason.reviewNotAllowed => l10n.reviewNotAllowedError,
        ValidationReason.network => l10n.errorNoConnection,
        _ => l10n.errorSomethingWentWrong,
      };

  Future<void> _options(
    BuildContext context,
    TeacherReviewsCubit cubit,
    TeacherReview review,
  ) async {
    final l10n = AppLocalizations.of(context);
    final mine = review.studentId == viewer.id;
    final isTeacher = teacherId == viewer.id;
    final picked = await AppBottomSheet.show<VoidCallback>(
      context,
      builder: (sheet) {
        void pick(VoidCallback action) => Navigator.of(sheet).pop(action);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (mine) ...<Widget>[
              SettingsTile(
                icon: AppIcon.pencil,
                label: l10n.editReviewAction,
                chevron: false,
                onTap: () => pick(
                  () => WriteReviewSheet.show(
                    context,
                    teacherId: teacherId,
                    studentId: viewer.id,
                    existing: review,
                  ),
                ),
              ),
              SettingsTile(
                icon: AppIcon.trash,
                label: l10n.deleteReviewAction,
                chevron: false,
                danger: true,
                onTap: () => pick(() => _confirmDelete(context, cubit, review)),
              ),
            ],
            if (isTeacher)
              SettingsTile(
                icon: AppIcon.comment,
                label: review.reply == null
                    ? l10n.replyToReviewAction
                    : l10n.editReplyAction,
                chevron: false,
                onTap: () => pick(() => _reply(context, cubit, review)),
              ),
            if (!mine)
              SettingsTile(
                icon: AppIcon.flag,
                label: l10n.reportReviewAction,
                chevron: false,
                danger: true,
                onTap: () => pick(
                  () => ReportSheet.showReview(
                    context,
                    reviewId: review.id,
                    authorId: review.studentId,
                    authorName:
                        review.student?.fullName ?? l10n.reviewStudentFallback,
                    reporterId: viewer.id,
                  ),
                ),
              ),
          ],
        );
      },
    );
    picked?.call();
  }

  Future<void> _confirmDelete(
    BuildContext context,
    TeacherReviewsCubit cubit,
    TeacherReview review,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ConfirmSheet.show(
      context,
      title: l10n.deleteReviewTitle,
      message: l10n.deleteReviewMessage,
      confirmLabel: l10n.deleteAction,
      cancelLabel: l10n.cancelAction,
      icon: AppIcon.trash,
      danger: true,
    );
    if (ok && await cubit.delete(review)) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.reviewDeletedMessage)),
      );
    }
  }

  Future<void> _reply(
    BuildContext context,
    TeacherReviewsCubit cubit,
    TeacherReview review,
  ) async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final text = await ReplySheet.show(context, initial: review.reply);
    if (text != null && await cubit.reply(review, text)) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.replySavedMessage)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: colors.surface100,
      body: SafeArea(
        child: BlocConsumer<TeacherReviewsCubit, TeacherReviewsState>(
          listenWhen: (a, b) => b.error != null && a.error != b.error,
          listener: (context, state) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(_errorText(state.error!, l10n))),
            );
            context.read<TeacherReviewsCubit>().errorShown();
          },
          builder: (context, state) {
            final cubit = context.read<TeacherReviewsCubit>();
            final own = state.reviewBy(viewer.id);
            final summary = state.summary;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                BackHeader(title: l10n.reviewsTitle),
                Expanded(
                  child: switch (state.status) {
                    TeacherReviewsStatus.loading => const Center(
                      child: CircularProgressIndicator(),
                    ),
                    TeacherReviewsStatus.error => EmptyStateView(
                      icon: AppIcon.info,
                      title: l10n.errorSomethingWentWrong,
                      message: l10n.errorNoConnection,
                      actionLabel: l10n.retryAction,
                      onAction: cubit.retry,
                    ),
                    TeacherReviewsStatus.ready => ListView(
                      padding: const EdgeInsets.all(AppSpacing.space4),
                      children: <Widget>[
                        RatingSummary(
                          average: summary.average,
                          count: summary.count,
                        ),
                        if (own != null || state.canWrite) ...<Widget>[
                          const SizedBox(height: AppSpacing.space3),
                          AppButton(
                            label: own == null
                                ? l10n.writeReviewAction
                                : l10n.editReviewAction,
                            variant: own == null
                                ? AppButtonVariant.primary
                                : AppButtonVariant.secondary,
                            onPressed: () => WriteReviewSheet.show(
                              context,
                              teacherId: teacherId,
                              studentId: viewer.id,
                              existing: own,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.space4),
                        if (state.reviews.isEmpty)
                          EmptyStateView(
                            icon: AppIcon.comment,
                            title: l10n.noReviewsTitle,
                            message: l10n.noReviewsMessage,
                          )
                        else
                          for (final review in state.reviews) ...<Widget>[
                            ReviewTile(
                              review: review,
                              onOptions: () => _options(context, cubit, review),
                            ),
                            const SizedBox(height: AppSpacing.space3),
                          ],
                      ],
                    ),
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
