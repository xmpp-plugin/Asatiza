import 'package:equatable/equatable.dart';

import '../../../core/errors/failures.dart';
import '../../../data/models/teacher_review.dart';
import '../logic/review_rules.dart';

enum TeacherReviewsStatus { loading, ready, error }

/// A teacher's reviews screen (PHASE_013).
class TeacherReviewsState extends Equatable {
  const TeacherReviewsState({
    this.status = TeacherReviewsStatus.loading,
    this.reviews = const <TeacherReview>[],
    this.canWrite = false,
    this.error,
  });

  final TeacherReviewsStatus status;

  /// Newest first.
  final List<TeacherReview> reviews;

  /// The viewer (a student) may write a new review now.
  final bool canWrite;

  /// Why the last action failed (shown once); null otherwise.
  final ValidationReason? error;

  /// Visible reviews: average and count.
  ({double? average, int count}) get summary => ReviewRules.summary(reviews);

  TeacherReview? reviewBy(String studentId) {
    for (final r in reviews) {
      if (r.studentId == studentId) {
        return r;
      }
    }
    return null;
  }

  TeacherReviewsState copyWith({
    TeacherReviewsStatus? status,
    List<TeacherReview>? reviews,
    bool? canWrite,
    ValidationReason? Function()? error,
  }) {
    return TeacherReviewsState(
      status: status ?? this.status,
      reviews: reviews ?? this.reviews,
      canWrite: canWrite ?? this.canWrite,
      error: error != null ? error() : this.error,
    );
  }

  @override
  List<Object?> get props => <Object?>[status, reviews, canWrite, error];
}
