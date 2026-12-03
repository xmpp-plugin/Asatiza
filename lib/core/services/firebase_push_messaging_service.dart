import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'push_message.dart';
import 'push_messaging_service.dart';

/// [PushMessagingService] on Firebase Cloud Messaging. Android only for now
/// (PHASE_012 decision 4): Firebase starts from
/// `android/app/google-services.json`. Elsewhere, or when Firebase cannot
/// start, push is off and every call is a no-op.
///
/// Uses FCM registration tokens (`getToken` / `onTokenRefresh` /
/// `deleteToken`), which the `send-push` Edge Function sends to with the FCM
/// HTTP v1 API. firebase_messaging 17 marks them deprecated in favour of
/// installation-ID direct send (`register` / `onRegistered`); moving needs
/// a matching server change and is recorded in KNOWN_ISSUES.
class FirebasePushMessagingService implements PushMessagingService {
  bool _ready = false;

  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  static PushMessage _toPush(RemoteMessage m) => PushMessage(
    title: m.notification?.title,
    body: m.notification?.body,
    data: <String, String>{for (final e in m.data.entries) e.key: '${e.value}'},
  );

  @override
  Future<void> init() async {
    if (!_android) {
      return;
    }
    try {
      await Firebase.initializeApp();
      _ready = true;
    } catch (error) {
      // Missing google-services.json or no Play services: no push.
      debugPrint('Push unavailable: $error');
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!_ready) {
      return false;
    }
    try {
      final settings = await _messaging.requestPermission();
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<String?> getToken() async {
    if (!_ready) {
      return null;
    }
    try {
      // ignore: deprecated_member_use
      return await _messaging.getToken();
    } catch (_) {
      return null;
    }
  }

  @override
  Stream<String> get onTokenRefresh => _ready
      // ignore: deprecated_member_use
      ? _messaging.onTokenRefresh
      : const Stream<String>.empty();

  @override
  Stream<PushMessage> get onForegroundMessage => _ready
      ? FirebaseMessaging.onMessage.map(_toPush)
      : const Stream<PushMessage>.empty();

  @override
  Stream<PushMessage> get onMessageOpened => _ready
      ? FirebaseMessaging.onMessageOpenedApp.map(_toPush)
      : const Stream<PushMessage>.empty();

  @override
  Future<PushMessage?> initialMessage() async {
    if (!_ready) {
      return null;
    }
    try {
      final message = await _messaging.getInitialMessage();
      return message == null ? null : _toPush(message);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> deleteToken() async {
    if (!_ready) {
      return;
    }
    try {
      // ignore: deprecated_member_use
      await _messaging.deleteToken();
    } catch (_) {
      // Offline: the server also drops tokens Firebase reports as dead.
    }
  }
}
