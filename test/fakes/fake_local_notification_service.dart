import 'dart:async';

import 'package:asatiza/core/services/local_notification_service.dart';

/// One notification shown by [FakeLocalNotificationService].
typedef ShownNotification = ({String title, String body, String? payload});

/// [LocalNotificationService] for tests: records what was shown and lets
/// tests tap.
class FakeLocalNotificationService implements LocalNotificationService {
  FakeLocalNotificationService({this.launch});

  String? launch;
  final List<ShownNotification> shown = <ShownNotification>[];
  final StreamController<String> taps = StreamController<String>.broadcast();

  @override
  Future<void> init() async {}

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    shown.add((title: title, body: body, payload: payload));
  }

  @override
  Stream<String> get onTap => taps.stream;

  @override
  Future<String?> launchPayload() async {
    final p = launch;
    launch = null;
    return p;
  }
}
