import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/failures.dart';
import '../../../data/models/teacher_review.dart';
import '../../../data/repositories/review_repository.dart';
import 'teacher_reviews_state.dart';

/// Loads a teacher's reviews and, for a student viewer, whether a new review
/// may be written. The author deletes their review; the teacher replies
/// (PHASE_013). Reports go through the report sheet.
class TeacherReviewsCubit extends Cubit<TeacherReviewsState> {
  TeacherReviewsCubit(
    this._reviews, {
    required this.teacherId,
    required this.viewerId,
    required this.viewerIsStudent,
  }) : super(const TeacherReviewsState()) {
    _sub = _reviews
        .watchReviews(teacherId)
        .listen(
          _onReviews,
          onError: (Object _) =>
              _emit(state.copyWith(status: TeacherReviewsStatus.error)),
        );
  }

  final ReviewRepository _reviews;
  final String teacherId;
  final String viewerId;
  final bool viewerIsStudent;
  StreamSubscription<List<TeacherReview>>? _sub;

  void _emit(TeacherReviewsState next) {
    if (!isClosed) {
      emit(next);
    }
  }

  Future<void> _onReviews(List<TeacherReview> reviews) async {
    _emit(state.copyWith(status: TeacherReviewsStatus.ready, reviews: reviews));
    await _checkEligibility();
  }

  Future<void> _checkEligibility() async {
    if (!viewerIsStudent || viewerId == teacherId) {
      return;
    }
    try {
      final can = await _reviews.canWriteReview(
        teacherId: teacherId,
        studentId: viewerId,
      );
      _emit(state.copyWith(canWrite: can));
    } on Failure {
      _emit(state.copyWith(canWrite: false));
    }
  }

  /// Reloads after an error.
  Future<void> retry() async {
    await _sub?.cancel();
    _emit(state.copyWith(status: TeacherReviewsStatus.loading));
    _sub = _reviews
        .watchReviews(teacherId)
        .listen(
          _onReviews,
          onError: (Object _) =>
              _emit(state.copyWith(status: TeacherReviewsStatus.error)),
        );
  }

  /// Deletes the viewer's own review; false on failure.
  Future<bool> delete(TeacherReview review) async {
    try {
      await _reviews.deleteReview(reviewId: review.id, studentId: viewerId);
      return true;
    } on Failure catch (f) {
      _emit(state.copyWith(error: () => f.displayReason));
      return false;
    }
  }

  /// The teacher writes, edits or (empty) removes their reply; false on
  /// failure.
  Future<bool> reply(TeacherReview review, String? text) async {
    try {
      await _reviews.reply(
        reviewId: review.id,
        teacherId: viewerId,
        reply: text,
      );
      return true;
    } on Failure catch (f) {
      _emit(state.copyWith(error: () => f.displayReason));
      return false;
    }
  }

  /// Clears the error after it was shown.
  void errorShown() => _emit(state.copyWith(error: () => null));

  @override
  Future<void> close() async {
    await _sub?.cancel();
    return super.close();
  }
}
