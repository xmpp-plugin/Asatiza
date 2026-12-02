import 'package:equatable/equatable.dart';

import 'enums/notification_type.dart';

/// One in-app notification (a row of the `notifications` table).
class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.type,
    required this.createdAt,
    this.actorId,
    this.postId,
    this.connectionId,
    this.commentId,
    this.text,
    this.othersCount = 0,
    this.seen = false,
    this.read = false,
  });

  final String id;

  /// Who receives it.
  final String userId;
  final NotificationType type;
  final DateTime createdAt;

  /// Who caused it (null for system notifications such as approval).
  final String? actorId;
  final String? postId;
  final String? connectionId;

  /// The comment or reply that caused it.
  final String? commentId;

  /// Request note, comment text or the admin's "needs changes" note.
  final String? text;

  /// For grouped likes: people besides [actorId].
  final int othersCount;

  /// Shown once the Notifications tab was opened (clears the badge).
  final bool seen;

  /// Opened (tapped) or marked read.
  final bool read;

  AppNotification markRead() => AppNotification(
    id: id,
    userId: userId,
    type: type,
    createdAt: createdAt,
    actorId: actorId,
    postId: postId,
    connectionId: connectionId,
    commentId: commentId,
    text: text,
    othersCount: othersCount,
    seen: true,
    read: true,
  );

  AppNotification markSeen() => AppNotification(
    id: id,
    userId: userId,
    type: type,
    createdAt: createdAt,
    actorId: actorId,
    postId: postId,
    connectionId: connectionId,
    commentId: commentId,
    text: text,
    othersCount: othersCount,
    seen: true,
    read: read,
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    userId,
    type,
    createdAt,
    actorId,
    postId,
    connectionId,
    commentId,
    text,
    othersCount,
    seen,
    read,
  ];
}
