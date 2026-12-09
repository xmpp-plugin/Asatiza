import '../models/teacher_review.dart';

/// Teacher reviews and ratings (PHASE_013). Only a student reviews a
/// teacher; the Supabase implementation checks every rule in the database
/// (`supabase/migrations/20261209120200_teacher_reviews.sql`). Throws only
/// `Failure` types.
abstract interface class ReviewRepository {
  /// Reviews of [teacherId], newest first: visible ones, plus hidden ones
  /// the viewer wrote or received (marked `isHidden`). Emits now and again
  /// after every change made through this repository.
  Stream<List<TeacherReview>> watchReviews(String teacherId);

  /// True when [studentId] may write a NEW review of [teacherId]: an active
  /// student and teacher, an accepted connection, both have sent a chat
  /// message, no block either way. False for anyone else (never throws a
  /// rule failure).
  Future<bool> canWriteReview({
    required String teacherId,
    required String studentId,
  });

  /// Writes [studentId]'s review of [teacherId], or edits it (one per
  /// pair). [rating] is 1–5; [comment] is trimmed (empty = none). Throws
  /// `ValidationFailure` with `reviewTooLong` (over 500 characters) or
  /// `reviewNotAllowed` (not eligible, or a block when editing);
  /// `NotFoundFailure` when [teacherId] does not exist.
  Future<TeacherReview> saveReview({
    required String teacherId,
    required String studentId,
    required int rating,
    String? comment,
  });

  /// Deletes [studentId]'s own review (always allowed). Throws
  /// `NotFoundFailure` otherwise.
  Future<void> deleteReview({
    required String reviewId,
    required String studentId,
  });

  /// The teacher's one reply: writes or edits it; an empty [reply] removes
  /// it. Throws `ValidationFailure(replyTooLong)` over 500 characters;
  /// `NotFoundFailure` when [teacherId] is not the reviewed teacher or a
  /// block stands between them.
  Future<TeacherReview> reply({
    required String reviewId,
    required String teacherId,
    String? reply,
  });
}
