import 'package:asatiza/data/models/enums/notification_type.dart';
import 'package:asatiza/data/models/notification_settings.dart';
import 'package:asatiza/data/repositories/supabase/supabase_notification_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // No network: only row mapping is used.
  test('database types map to NotificationType', () {
    expect(
      SupabaseNotificationRepository.typeFromDb('connection_request'),
      NotificationType.connectionRequest,
    );
    expect(
      SupabaseNotificationRepository.typeFromDb('request_accepted'),
      NotificationType.requestAccepted,
    );
    expect(
      SupabaseNotificationRepository.typeFromDb('reply'),
      NotificationType.reply,
    );
    expect(
      SupabaseNotificationRepository.typeFromDb('teacher_needs_changes'),
      NotificationType.teacherNeedsChanges,
    );
    expect(
      SupabaseNotificationRepository.typeFromDb('new_post'),
      NotificationType.newPost,
    );
    expect(SupabaseNotificationRepository.typeFromDb('something_new'), isNull);
  });

  test('a notifications row maps to an AppNotification', () {
    final n =
        SupabaseNotificationRepository.notificationFromRow(<String, dynamic>{
          'id': 'n-1',
          'user_id': 'a',
          'type': 'likes',
          'actor_id': 'b',
          'post_id': 'p-1',
          'comment_id': null,
          'connection_id': null,
          'text': null,
          'others_count': 4,
          'seen_at': '2026-12-02T10:00:00Z',
          'read_at': null,
          'created_at': '2026-12-02T09:00:00Z',
        })!;
    expect(n.type, NotificationType.likes);
    expect(n.actorId, 'b');
    expect(n.postId, 'p-1');
    expect(n.othersCount, 4);
    expect(n.seen, isTrue);
    expect(n.read, isFalse);

    final reply =
        SupabaseNotificationRepository.notificationFromRow(<String, dynamic>{
          'id': 'n-2',
          'user_id': 'a',
          'type': 'reply',
          'actor_id': 'b',
          'post_id': 'p-1',
          'comment_id': 'c-1',
          'text': 'Wa iyyakum',
          'others_count': 0,
          'seen_at': null,
          'read_at': null,
          'created_at': '2026-12-02T09:00:00Z',
        })!;
    expect(reply.commentId, 'c-1');
    expect(reply.text, 'Wa iyyakum');
    expect(reply.seen, isFalse);

    expect(
      SupabaseNotificationRepository.notificationFromRow(<String, dynamic>{
        'id': 'n-3',
        'user_id': 'a',
        'type': 'something_new',
        'created_at': '2026-12-02T09:00:00Z',
      }),
      isNull,
    );
  });

  test('settings: no row means the defaults', () {
    expect(
      SupabaseNotificationRepository.settingsFromRow(null),
      const NotificationSettings(),
    );
    expect(
      SupabaseNotificationRepository.settingsFromRow(<String, dynamic>{
        'connection_requests': false,
        'new_messages': true,
        'comments': false,
        'likes': true,
        'new_posts': false,
      }),
      const NotificationSettings(
        connectionRequests: false,
        comments: false,
        likes: true,
        newPosts: false,
      ),
    );
  });
}
