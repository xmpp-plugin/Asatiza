import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/failures.dart';
import '../../../data/models/teacher_review.dart';
import '../../../data/repositories/review_repository.dart';
import 'write_review_state.dart';

/// Writes a new review or edits [existing] (one per student and teacher,
/// PHASE_013).
class WriteReviewCubit extends Cubit<WriteReviewState> {
  WriteReviewCubit(
    this._reviews, {
    required this.teacherId,
    required this.studentId,
    TeacherReview? existing,
  }) : super(
         WriteReviewState(
           rating: existing?.rating ?? 0,
           comment: existing?.comment ?? '',
         ),
       );

  final ReviewRepository _reviews;
  final String teacherId;
  final String studentId;

  void ratingChanged(int rating) =>
      emit(state.copyWith(rating: rating, error: () => null));

  void commentChanged(String comment) =>
      emit(state.copyWith(comment: comment, error: () => null));

  Future<void> submit() async {
    if (!state.canSave) {
      return;
    }
    emit(state.copyWith(status: WriteReviewStatus.saving, error: () => null));
    try {
      await _reviews.saveReview(
        teacherId: teacherId,
        studentId: studentId,
        rating: state.rating,
        comment: state.comment,
      );
      emit(state.copyWith(status: WriteReviewStatus.saved));
    } on Failure catch (f) {
      emit(
        state.copyWith(
          status: WriteReviewStatus.editing,
          error: () => f.displayReason,
        ),
      );
    }
  }
}
