import 'package:equatable/equatable.dart';

import '../../../data/models/app_notification.dart';
import '../../../data/models/connection.dart';
import '../../../data/models/enums/connection_status.dart';
import '../../../data/models/profile.dart';

/// 19 Notifications: New (unread) and Earlier (read).
class NotificationsState extends Equatable {
  const NotificationsState({
    this.loading = true,
    this.items = const <AppNotification>[],
    this.people = const <String, Profile>{},
    this.connections = const <String, Connection>{},
    this.query = '',
  });

  final bool loading;

  /// Newest first.
  final List<AppNotification> items;

  /// Actors' profiles, by id.
  final Map<String, Profile> people;

  /// The viewer's pending / accepted connections, by id.
  final Map<String, Connection> connections;

  /// Search text from the app bar (PHASE_014); filters loaded items only.
  final String query;

  /// Items whose actor (if any) is still available.
  List<AppNotification> get _available => items
      .where((n) => n.actorId == null || people.containsKey(n.actorId))
      .toList();

  /// [_available] items matching [query] by person name or text,
  /// case-insensitive; all of them when the query is empty.
  List<AppNotification> get _shown {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      return _available;
    }
    return _available.where((n) {
      final name = n.actorId == null ? '' : people[n.actorId]!.fullName;
      return name.toLowerCase().contains(q) ||
          (n.text ?? '').toLowerCase().contains(q);
    }).toList();
  }

  List<AppNotification> get unread => _shown.where((n) => !n.read).toList();
  List<AppNotification> get earlier => _shown.where((n) => n.read).toList();

  /// Whether [query] is set (empty results show "No results").
  bool get searching => query.trim().isNotEmpty;

  /// True while the request behind [n] still waits for an answer.
  bool isOpenRequest(AppNotification n) {
    final c = n.connectionId == null ? null : connections[n.connectionId];
    return c != null &&
        c.receiverId == n.userId &&
        c.status == ConnectionStatus.pending;
  }

  NotificationsState copyWith({
    bool? loading,
    List<AppNotification>? items,
    Map<String, Profile>? people,
    Map<String, Connection>? connections,
    String? query,
  }) {
    return NotificationsState(
      loading: loading ?? this.loading,
      items: items ?? this.items,
      people: people ?? this.people,
      connections: connections ?? this.connections,
      query: query ?? this.query,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    loading,
    items,
    people,
    connections,
    query,
  ];
}
