import '../../../data/models/teacher_review.dart';

/// Review limits and the rating summary rule (PHASE_013). Pure; the
/// database enforces the same limits.
abstract final class ReviewRules {
  /// Longest review comment and teacher reply, in characters.
  static const int maxCommentLength = 500;
  static const int maxReplyLength = 500;

  /// The average is shown from this many visible reviews on.
  static const int minReviewsForSummary = 3;

  static bool isValidRating(int rating) => rating >= 1 && rating <= 5;

  /// Trimmed text, or null when empty.
  static String? normalise(String? text) {
    final trimmed = text?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  static bool isValidComment(String? text) =>
      (normalise(text)?.length ?? 0) <= maxCommentLength;

  static bool isValidReply(String? text) =>
      (normalise(text)?.length ?? 0) <= maxReplyLength;

  /// True when [count] visible reviews are enough to show the average.
  static bool showSummary(int count) => count >= minReviewsForSummary;

  /// Average (one decimal) and count of the visible [reviews].
  static ({double? average, int count}) summary(List<TeacherReview> reviews) {
    final visible = reviews.where((r) => !r.isHidden).toList();
    if (visible.isEmpty) {
      return (average: null, count: 0);
    }
    final sum = visible.fold<int>(0, (total, r) => total + r.rating);
    final average = (sum / visible.length * 10).round() / 10;
    return (average: average, count: visible.length);
  }
}
