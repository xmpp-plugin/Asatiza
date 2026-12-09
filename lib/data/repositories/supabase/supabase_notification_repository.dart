import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failures.dart';
import '../../models/app_notification.dart';
import '../../models/enums/notification_type.dart';
import '../../models/notification_settings.dart';
import '../notification_repository.dart';
import 'supabase_failure_mapper.dart';

/// [NotificationRepository] on `public.notifications` /
/// `public.notification_settings`
/// (`supabase/migrations/20261204120000_notifications.sql`).
///
/// Rows are created by database triggers. Reads go through RLS (own rows,
/// hidden across a block); seen / read go through `mark_notifications_seen`,
/// `mark_notification_read`, `mark_all_notifications_read`. The list
/// re-loads on Supabase Realtime events for the user's rows and after
/// changes made through this repository. Every Realtime channel is removed
/// when its stream is cancelled.
class SupabaseNotificationRepository implements NotificationRepository {
  SupabaseNotificationRepository(
    this._client, {
    SupabaseFailureMapper failures = const SupabaseFailureMapper(),
  }) : _failures = failures;

  final SupabaseClient _client;
  final SupabaseFailureMapper _failures;
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _channelCount = 0;

  /// Newest notifications the list loads.
  static const int maxNotifications = 100;

  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } catch (error) {
      throw _failures.map(error);
    }
  }

  /// The database value of a notification type.
  @visibleForTesting
  static NotificationType? typeFromDb(String value) => switch (value) {
    'connection_request' => NotificationType.connectionRequest,
    'request_accepted' => NotificationType.requestAccepted,
    'comment' => NotificationType.comment,
    'reply' => NotificationType.reply,
    'likes' => NotificationType.likes,
    'new_post' => NotificationType.newPost,
    'teacher_approved' => NotificationType.teacherApproved,
    'teacher_needs_changes' => NotificationType.teacherNeedsChanges,
    'new_review' => NotificationType.newReview,
    _ => null,
  };

  /// Maps a `notifications` row, or null for an unknown type (a newer
  /// server).
  @visibleForTesting
  static AppNotification? notificationFromRow(Map<String, dynamic> row) {
    final type = typeFromDb(row['type'] as String);
    if (type == null) {
      return null;
    }
    return AppNotification(
      id: row['id'] as String,
      userId: row['user_id'] as String,
      type: type,
      createdAt: DateTime.parse(row['created_at'] as String),
      actorId: row['actor_id'] as String?,
      postId: row['post_id'] as String?,
      commentId: row['comment_id'] as String?,
      connectionId: row['connection_id'] as String?,
      text: row['text'] as String?,
      othersCount: (row['others_count'] as int?) ?? 0,
      seen: row['seen_at'] != null,
      read: row['read_at'] != null,
    );
  }

  /// Maps a `notification_settings` row (defaults when there is none).
  @visibleForTesting
  static NotificationSettings settingsFromRow(Map<String, dynamic>? row) {
    if (row == null) {
      return const NotificationSettings();
    }
    return NotificationSettings(
      connectionRequests: row['connection_requests'] as bool,
      newMessages: row['new_messages'] as bool,
      comments: row['comments'] as bool,
      likes: row['likes'] as bool,
      // Null before 20261205120000_new_post_notifications.sql.
      newPosts: (row['new_posts'] as bool?) ?? true,
    );
  }

  /// Emits [load] on subscribe, on Realtime events of the user's
  /// notifications (only when [realtime]) and after local changes. Load
  /// errors arrive as `Failure`s; the stream keeps listening.
  Stream<T> _watch<T>(
    String userId,
    Future<T> Function() load, {
    required bool realtime,
  }) {
    late final StreamController<T> controller;
    StreamSubscription<void>? changes;
    RealtimeChannel? channel;
    Future<void> push() async {
      try {
        final value = await load();
        if (!controller.isClosed) {
          controller.add(value);
        }
      } on Failure catch (failure) {
        if (!controller.isClosed) {
          controller.addError(failure);
        }
      }
    }

    controller = StreamController<T>(
      onListen: () {
        unawaited(push());
        changes = _changes.stream.listen((_) => unawaited(push()));
        if (realtime) {
          channel = _client
              .channel('notifications-${_channelCount++}')
              .onPostgresChanges(
                event: PostgresChangeEvent.all,
                schema: 'public',
                table: 'notifications',
                filter: PostgresChangeFilter(
                  type: PostgresChangeFilterType.eq,
                  column: 'user_id',
                  value: userId,
                ),
                callback: (_) => unawaited(push()),
              )
              .subscribe();
        }
      },
      onCancel: () async {
        await changes?.cancel();
        final open = channel;
        if (open != null) {
          await _client.removeChannel(open);
        }
        await controller.close();
      },
    );
    return controller.stream;
  }

  @override
  Stream<List<AppNotification>> watchNotifications(String userId) => _watch(
    userId,
    () => _guard(() async {
      final rows = await _client
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(maxNotifications);
      return <AppNotification>[
        for (final row in rows) ?notificationFromRow(row),
      ];
    }),
    realtime: true,
  );

  Future<void> _rpc(String name, [Map<String, dynamic>? params]) =>
      _guard(() async {
        await _client.rpc<void>(name, params: params);
        _changes.add(null);
      });

  @override
  Future<void> markRead({
    required String notificationId,
    required String userId,
  }) =>
      _rpc('mark_notification_read', <String, dynamic>{'p_id': notificationId});

  @override
  Future<void> markAllRead(String userId) =>
      _rpc('mark_all_notifications_read');

  @override
  Future<void> markAllSeen(String userId) => _rpc('mark_notifications_seen');

  @override
  Future<void> registerDevice({
    required String userId,
    required String token,
  }) => _guard(
    () => _client.rpc<void>(
      'register_device_token',
      params: <String, dynamic>{'p_token': token, 'p_platform': 'android'},
    ),
  );

  @override
  Future<void> unregisterDevice({
    required String userId,
    required String token,
  }) => _guard(
    () => _client.rpc<void>(
      'unregister_device_token',
      params: <String, dynamic>{'p_token': token},
    ),
  );

  @override
  Stream<NotificationSettings> watchSettings(String userId) => _watch(
    userId,
    () => _guard(() async {
      final row = await _client
          .from('notification_settings')
          .select()
          .eq('user_id', userId)
          .maybeSingle();
      return settingsFromRow(row);
    }),
    realtime: false,
  );

  @override
  Future<void> updateSettings(String userId, NotificationSettings settings) =>
      _guard(() async {
        await _client.from('notification_settings').upsert(<String, dynamic>{
          'user_id': userId,
          'connection_requests': settings.connectionRequests,
          'new_messages': settings.newMessages,
          'comments': settings.comments,
          'likes': settings.likes,
          'new_posts': settings.newPosts,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
        _changes.add(null);
      });
}
