import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../data/repositories/notification_repository.dart';
import '../services/local_notification_service.dart';
import '../services/push_message.dart';
import '../services/push_messaging_service.dart';
import 'push_target.dart';

/// Push on this phone (PHASE_012).
///
/// - After sign-in ([signedIn]): asks for permission and registers this
///   phone's push address for the user (again when it changes).
/// - A push while the app is open becomes a local notification, except a
///   chat message from the chat that is open ([locationChanged]).
/// - A tapped push or local notification sets the state to the route to
///   open; the app opens it and calls [opened].
/// - Before log-out ([beforeLogOut], given to `SessionCubit`): this phone
///   stops getting the user's pushes.
///
/// State: the route waiting to be opened, or null.
class PushCubit extends Cubit<String?> {
  PushCubit(this._notifications, this._push, this._local) : super(null) {
    _subs = <StreamSubscription<Object>>[
      _push.onTokenRefresh.listen(
        (token) => unawaited(_register(token)),
        onError: (Object _) {},
      ),
      _push.onForegroundMessage.listen(
        (m) => unawaited(_onForeground(m)),
        onError: (Object _) {},
      ),
      _push.onMessageOpened.listen(
        (m) => _request(PushTarget.route(m.data)),
        onError: (Object _) {},
      ),
      _local.onTap.listen(_request, onError: (Object _) {}),
    ];
  }

  final NotificationRepository _notifications;
  final PushMessagingService _push;
  final LocalNotificationService _local;
  late final List<StreamSubscription<Object>> _subs;

  /// Most time log-out waits for the server before signing out.
  static const Duration unregisterTimeout = Duration(seconds: 3);

  String? _userId;
  String? _token;
  String _location = '';
  bool _launchChecked = false;
  int _nextId = 0;

  /// The signed-in user (null when signed out).
  String? get userId => _userId;

  /// [userId] signed in (repeated calls for the same user do nothing).
  Future<void> signedIn(String userId) async {
    if (_userId == userId) {
      return;
    }
    _userId = userId;
    await _push.requestPermission();
    final token = await _push.getToken();
    if (token != null) {
      await _register(token);
    }
    if (!_launchChecked) {
      _launchChecked = true;
      final initial = await _push.initialMessage();
      if (initial != null) {
        _request(PushTarget.route(initial.data));
      }
      final payload = await _local.launchPayload();
      if (payload != null) {
        _request(payload);
      }
    }
  }

  /// Signed out without [beforeLogOut] (e.g. session expired).
  void signedOut() {
    _userId = null;
    _token = null;
    _emit(null);
  }

  /// Removes this phone from the user's pushes; never throws.
  Future<void> beforeLogOut() async {
    final user = _userId;
    final token = _token;
    _userId = null;
    _token = null;
    if (user != null && token != null) {
      try {
        await _notifications
            .unregisterDevice(userId: user, token: token)
            .timeout(unregisterTimeout);
      } on Object {
        // Offline: the token is also deleted at Firebase below.
      }
    }
    await _push.deleteToken();
    _emit(null);
  }

  /// The route on screen (go_router location).
  void locationChanged(String location) => _location = location;

  /// The app opened the waiting route.
  void opened() => _emit(null);

  Future<void> _register(String token) async {
    _token = token;
    final user = _userId;
    if (user == null) {
      return;
    }
    try {
      await _notifications.registerDevice(userId: user, token: token);
    } on Object {
      // Retried at the next sign-in or token change.
    }
  }

  Future<void> _onForeground(PushMessage m) async {
    if (_userId == null || PushTarget.suppressed(m.data, _location)) {
      return;
    }
    final title = m.title ?? '';
    final body = m.body ?? '';
    if (title.isEmpty && body.isEmpty) {
      return;
    }
    await _local.show(
      id: _nextId++,
      title: title,
      body: body,
      payload: PushTarget.route(m.data),
    );
  }

  void _request(String? route) {
    if (route != null && _userId != null) {
      _emit(route);
    }
  }

  void _emit(String? route) {
    if (!isClosed) {
      emit(route);
    }
  }

  @override
  Future<void> close() async {
    for (final sub in _subs) {
      await sub.cancel();
    }
    return super.close();
  }
}
