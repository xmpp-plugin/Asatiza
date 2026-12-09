import 'package:equatable/equatable.dart';

import 'message.dart';

/// A one-to-one chat between two connected users, as seen by one viewer:
/// [lastMessage] and [unreadCount] are filled per viewer by the repository.
class Conversation extends Equatable {
  const Conversation({
    required this.id,
    required this.memberIds,
    required this.startedAt,
    this.lastMessage,
    this.unreadCount = 0,
    this.canSend = true,
    this.blockedByMe = false,
  });

  final String id;

  /// The two members.
  final List<String> memberIds;

  /// When the connection was accepted ("Connected 3 days ago").
  final DateTime startedAt;
  final Message? lastMessage;
  final int unreadCount;

  /// The two are still connected and not blocked (server-computed). False
  /// after the connection was removed: the history stays, read-only.
  final bool canSend;

  /// The viewer blocked the other member: the history stays readable for
  /// the viewer only, nothing can be sent (PHASE_013, server-computed).
  final bool blockedByMe;

  /// The other member, seen from [userId].
  String otherId(String userId) =>
      memberIds.firstWhere((id) => id != userId, orElse: () => userId);

  @override
  List<Object?> get props => <Object?>[
    id,
    memberIds,
    startedAt,
    lastMessage,
    unreadCount,
    canSend,
    blockedByMe,
  ];
}
