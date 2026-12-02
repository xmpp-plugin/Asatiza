import 'package:equatable/equatable.dart';

/// Which notifications a user wants (Settings → Notifications).
class NotificationSettings extends Equatable {
  const NotificationSettings({
    this.connectionRequests = true,
    this.newMessages = true,
    this.comments = true,
    this.likes = false,
    this.newPosts = true,
  });

  final bool connectionRequests;
  final bool newMessages;

  /// Comments on my posts.
  final bool comments;
  final bool likes;

  /// New posts from my connections.
  final bool newPosts;

  NotificationSettings copyWith({
    bool? connectionRequests,
    bool? newMessages,
    bool? comments,
    bool? likes,
    bool? newPosts,
  }) {
    return NotificationSettings(
      connectionRequests: connectionRequests ?? this.connectionRequests,
      newMessages: newMessages ?? this.newMessages,
      comments: comments ?? this.comments,
      likes: likes ?? this.likes,
      newPosts: newPosts ?? this.newPosts,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    connectionRequests,
    newMessages,
    comments,
    likes,
    newPosts,
  ];
}
