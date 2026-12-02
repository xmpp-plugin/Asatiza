import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/models/app_notification.dart';
import '../errors/failures.dart';
import '../../data/models/conversation.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/notification_repository.dart';
import 'shell_badges_state.dart';

/// Combines unread chat messages and unseen notifications for the bottom
/// bar badges. Opening the Alerts tab ([alertsOpened]) marks everything
/// seen, so its badge clears.
class ShellBadgesCubit extends Cubit<ShellBadgesState> {
  ShellBadgesCubit(
    ChatRepository chats,
    NotificationRepository notifications, {
    required this.viewerId,
  }) : _notifications = notifications,
       super(const ShellBadgesState()) {
    _chatsSub = chats
        .watchConversations(viewerId)
        .listen(
          (list) => emit(
            ShellBadgesState(
              chats: list.fold(0, (sum, c) => sum + c.unreadCount),
              alerts: state.alerts,
            ),
          ),
          onError: (Object _) {},
        );
    _alertsSub = notifications
        .watchNotifications(viewerId)
        .listen(
          (list) => emit(
            ShellBadgesState(
              chats: state.chats,
              alerts: list.where((n) => !n.seen).length,
            ),
          ),
          onError: (Object _) {},
        );
  }

  final NotificationRepository _notifications;
  final String viewerId;
  StreamSubscription<List<Conversation>>? _chatsSub;
  StreamSubscription<List<AppNotification>>? _alertsSub;

  /// The Alerts tab was opened: every notification is seen.
  Future<void> alertsOpened() async {
    if (state.alerts == 0) {
      return;
    }
    try {
      await _notifications.markAllSeen(viewerId);
    } on Failure {
      // Offline: the badge stays until the next time.
    }
  }

  @override
  Future<void> close() async {
    await _chatsSub?.cancel();
    await _alertsSub?.cancel();
    return super.close();
  }
}
