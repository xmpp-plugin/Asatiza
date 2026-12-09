/// Kinds of in-app notification (plan section 9).
enum NotificationType {
  /// Someone wants to connect (Accept / Decline).
  connectionRequest,

  /// Your request was accepted ("Say salam!").
  requestAccepted,

  /// Someone commented on your post.
  comment,

  /// Someone replied to your comment.
  reply,

  /// People liked your post (grouped: "… and 11 others").
  likes,

  /// A connection shared a new post.
  newPost,

  /// Your teacher profile was approved.
  teacherApproved,

  /// Your teacher profile needs changes before approval.
  teacherNeedsChanges,

  /// A student reviewed you (teachers only, PHASE_013).
  newReview,
}
