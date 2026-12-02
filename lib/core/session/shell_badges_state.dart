import 'package:equatable/equatable.dart';

/// Unread counts on the bottom bar.
class ShellBadgesState extends Equatable {
  const ShellBadgesState({this.chats = 0, this.alerts = 0});

  /// Unread chat messages.
  final int chats;

  /// Notifications not seen yet (the Alerts tab was not opened since).
  final int alerts;

  @override
  List<Object?> get props => <Object?>[chats, alerts];
}
