import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/failures.dart';
import '../../../data/models/enums/report_reason.dart';
import '../../../data/repositories/block_repository.dart';
import '../../../data/repositories/safety_repository.dart';
import 'report_state.dart';

/// Report a post, a comment, a review or a person (anonymous), optionally
/// blocking [authorId]. With neither [postId], [commentId] nor [reviewId]
/// the person [authorId] is reported (PHASE_013).
class ReportCubit extends Cubit<ReportState> {
  ReportCubit(
    this._safety,
    this._blocks, {
    required this.authorId,
    required this.reporterId,
    this.postId,
    this.commentId,
    this.reviewId,
  }) : super(const ReportState());

  final SafetyRepository _safety;
  final BlockRepository _blocks;
  final String? postId;

  /// The post's or comment's author, the review's author or the person.
  final String authorId;
  final String reporterId;

  /// Set when a comment (not the post) is reported (PHASE_010).
  final String? commentId;

  /// Set when a teacher review is reported (PHASE_013).
  final String? reviewId;

  void reasonSelected(ReportReason reason) =>
      emit(state.copyWith(reason: reason));
  void alsoBlockChanged(bool value) => emit(state.copyWith(alsoBlock: value));

  Future<void> submit() async {
    final reason = state.reason;
    if (reason == null || !state.canSend) {
      return;
    }
    emit(state.copyWith(status: ReportStatus.sending));
    try {
      final comment = commentId;
      final review = reviewId;
      final post = postId;
      if (review != null) {
        await _safety.reportReview(
          reviewId: review,
          reporterId: reporterId,
          reason: reason,
        );
      } else if (comment != null) {
        await _safety.reportComment(
          commentId: comment,
          reporterId: reporterId,
          reason: reason,
        );
      } else if (post != null) {
        await _safety.reportPost(
          postId: post,
          reporterId: reporterId,
          reason: reason,
        );
      } else {
        await _safety.reportUser(
          userId: authorId,
          reporterId: reporterId,
          reason: reason,
        );
      }
      if (state.alsoBlock) {
        await _blocks.blockUser(blockerId: reporterId, blockedId: authorId);
      }
      emit(state.copyWith(status: ReportStatus.sent));
    } on Failure {
      emit(state.copyWith(status: ReportStatus.choosing));
    }
  }
}
