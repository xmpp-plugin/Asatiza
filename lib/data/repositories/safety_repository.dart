import '../models/enums/report_reason.dart';

/// Reports of posts, comments, people and teacher reviews (blocks live in
/// `BlockRepository`, PHASE_007). Reporting the same item twice does
/// nothing; a post (PHASE_010) or a review (PHASE_013) reported by 3
/// different people is hidden automatically; people are reviewed by the
/// admin. Throws only `Failure` subtypes.
abstract interface class SafetyRepository {
  /// Files an anonymous report on a post. Throws `NotFoundFailure`.
  Future<void> reportPost({
    required String postId,
    required String reporterId,
    required ReportReason reason,
  });

  /// Files an anonymous report on a comment. Throws `NotFoundFailure`.
  Future<void> reportComment({
    required String commentId,
    required String reporterId,
    required ReportReason reason,
  });

  /// Files an anonymous report on a person (PHASE_013). Throws
  /// `NotFoundFailure` for yourself or a profile hidden from you.
  Future<void> reportUser({
    required String userId,
    required String reporterId,
    required ReportReason reason,
  });

  /// Files an anonymous report on a teacher review (PHASE_013). Throws
  /// `NotFoundFailure` for your own review or one you cannot see.
  Future<void> reportReview({
    required String reviewId,
    required String reporterId,
    required ReportReason reason,
  });
}
