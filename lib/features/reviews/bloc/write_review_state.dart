import 'package:equatable/equatable.dart';

import '../../../core/errors/failures.dart';
import '../logic/review_rules.dart';

enum WriteReviewStatus { editing, saving, saved }

/// Write or edit a review sheet (PHASE_013).
class WriteReviewState extends Equatable {
  const WriteReviewState({
    this.rating = 0,
    this.comment = '',
    this.status = WriteReviewStatus.editing,
    this.error,
  });

  /// 0 until a star is chosen.
  final int rating;
  final String comment;
  final WriteReviewStatus status;
  final ValidationReason? error;

  bool get commentTooLong => !ReviewRules.isValidComment(comment);

  bool get canSave =>
      ReviewRules.isValidRating(rating) &&
      !commentTooLong &&
      status == WriteReviewStatus.editing;

  WriteReviewState copyWith({
    int? rating,
    String? comment,
    WriteReviewStatus? status,
    ValidationReason? Function()? error,
  }) {
    return WriteReviewState(
      rating: rating ?? this.rating,
      comment: comment ?? this.comment,
      status: status ?? this.status,
      error: error != null ? error() : this.error,
    );
  }

  @override
  List<Object?> get props => <Object?>[rating, comment, status, error];
}
