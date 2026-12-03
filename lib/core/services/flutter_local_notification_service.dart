import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'local_notification_service.dart';

/// [LocalNotificationService] on `flutter_local_notifications`, Android only
/// for now. Uses the channel `asatiza_default` (also Firebase's default
/// channel in `AndroidManifest.xml`) and the `ic_stat_notification` icon.
class FlutterLocalNotificationService implements LocalNotificationService {
  /// Shared with the manifest meta-data, so pushes and banners look alike.
  static const String channelId = 'asatiza_default';
  static const String _channelName = 'Asatiza';
  static const String _channelDescription =
      'Requests, messages, comments and likes';
  static const String _icon = 'ic_stat_notification';
  static const Color _accent = Color(0xFF0F5E4C);

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final StreamController<String> _taps = StreamController<String>.broadcast();
  bool _ready = false;
  String? _launch;

  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> init() async {
    if (!_android) {
      return;
    }
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(_icon),
        ),
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) {
            _taps.add(payload);
          }
        },
      );
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(
            const AndroidNotificationChannel(
              channelId,
              _channelName,
              description: _channelDescription,
              importance: Importance.high,
            ),
          );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        _launch = launch?.notificationResponse?.payload;
      }
      _ready = true;
    } catch (error) {
      debugPrint('Local notifications unavailable: $error');
    }
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_ready) {
      return;
    }
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        payload: payload,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            _channelName,
            channelDescription: _channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            icon: _icon,
            color: _accent,
          ),
        ),
      );
    } catch (_) {
      // A banner that cannot be shown is skipped.
    }
  }

  @override
  Stream<String> get onTap => _taps.stream;

  @override
  Future<String?> launchPayload() async {
    final payload = _launch;
    _launch = null;
    return payload;
  }
}
