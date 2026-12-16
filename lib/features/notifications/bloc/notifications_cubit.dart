import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/failures.dart';
import '../../../data/models/app_notification.dart';
import '../../../data/models/connection.dart';
import '../../../data/models/profile.dart';
import '../../../data/repositories/connection_repository.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../../data/repositories/profile_repository.dart';
import '../../../data/repositories/block_repository.dart';
import 'notifications_state.dart';

/// Notifications with Accept / Decline on requests and Mark all read.
class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit(
    this._notifications,
    this._connections,
    this._profiles,
    this._blocks, {
    required this.viewerId,
  }) : super(const NotificationsState()) {
    _itemsSub = _notifications
        .watchNotifications(viewerId)
        .listen(_onItems, onError: (Object _) {});
    _connectionsSub = _connections
        .watchConnections(viewerId)
        .listen(
          (list) => _emit(
            state.copyWith(
              connections: <String, Connection>{for (final c in list) c.id: c},
            ),
          ),
          onError: (Object _) {},
        );
    _blockedSub = _blocks.watchBlockedIds(viewerId).listen((ids) {
      _blocked = ids;
      unawaited(_onItems(_latest));
    }, onError: (Object _) {});
  }

  final NotificationRepository _notifications;
  final ConnectionRepository _connections;
  final ProfileRepository _profiles;
  final BlockRepository _blocks;
  final String viewerId;

  StreamSubscription<List<AppNotification>>? _itemsSub;
  StreamSubscription<List<Connection>>? _connectionsSub;
  StreamSubscription<Set<String>>? _blockedSub;
  List<AppNotification> _latest = const <AppNotification>[];
  Set<String> _blocked = const <String>{};

  void _emit(NotificationsState next) {
    if (!isClosed) {
      emit(next);
    }
  }

  /// Loads missing actors, then shows the LATEST list (a slower, older call
  /// never overwrites a newer one) merged into the current people.
  Future<void> _onItems(List<AppNotification> list) async {
    _latest = list;
    final actors = list.map((n) => n.actorId).whereType<String>().toSet();
    final missing = actors
        .where((id) => !state.people.containsKey(id) && !_blocked.contains(id))
        .toSet();
    var loaded = const <Profile>[];
    if (missing.isNotEmpty) {
      try {
        loaded = await _profiles.getProfiles(missing);
      } on Failure {
        // Shown without those actors; the next change retries.
      }
    }
    if (!identical(list, _latest)) {
      return;
    }
    final people = <String, Profile>{
      for (final e in state.people.entries)
        if (!_blocked.contains(e.key)) e.key: e.value,
      for (final p in loaded)
        if (!_blocked.contains(p.id)) p.id: p,
    };
    _emit(state.copyWith(loading: false, items: _latest, people: people));
  }

  /// App bar search (PHASE_014): filters the loaded notifications.
  void queryChanged(String query) => _emit(state.copyWith(query: query));

  Future<void> markAllRead() async {
    try {
      await _notifications.markAllRead(viewerId);
    } on Failure {
      // Offline: the list stays as it is.
    }
  }

  Future<void> open(AppNotification n) async {
    try {
      await _notifications.markRead(notificationId: n.id, userId: viewerId);
    } on Failure {
      // Removed meanwhile; the stream shows the current list.
    }
  }

  /// Accepts or declines the request behind [n]; true when it was accepted.
  Future<bool> respond(AppNotification n, {required bool accept}) async {
    final id = n.connectionId;
    if (id == null) {
      return false;
    }
    try {
      await _connections.respond(
        connectionId: id,
        userId: viewerId,
        accept: accept,
      );
      await open(n);
      return accept;
    } on Failure {
      return false;
    }
  }

  @override
  Future<void> close() async {
    await _itemsSub?.cancel();
    await _connectionsSub?.cancel();
    await _blockedSub?.cancel();
    return super.close();
  }
}
