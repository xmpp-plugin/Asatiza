import '../router/app_routes.dart';

/// Where a push leads, from its data (`type`, `actor_id`, `post_id`,
/// `sender_id`, `teacher_id`, set by the `send-push` Edge Function). Pure.
abstract final class PushTarget {
  /// The route to open on tap, or null when the push leads nowhere.
  static String? route(Map<String, String> data) {
    String? to(String? id, String Function(String) build) =>
        id == null || id.isEmpty ? null : build(id);
    return switch (data['type']) {
      'message' => to(data['sender_id'], AppRoutes.chat),
      'request_accepted' => to(data['actor_id'], AppRoutes.chat),
      'connection_request' => to(data['actor_id'], AppRoutes.profile),
      'comment' ||
      'reply' ||
      'likes' ||
      'new_post' => to(data['post_id'], AppRoutes.post),
      'teacher_approved' || 'teacher_needs_changes' => AppRoutes.alerts,
      'new_review' => to(data['teacher_id'], AppRoutes.teacherReviews),
      _ => null,
    };
  }

  /// True when the push is a chat message from the person whose chat is
  /// open at [location] (no banner then).
  static bool suppressed(Map<String, String> data, String location) {
    final sender = data['sender_id'];
    return data['type'] == 'message' &&
        sender != null &&
        location == AppRoutes.chat(sender);
  }
}
