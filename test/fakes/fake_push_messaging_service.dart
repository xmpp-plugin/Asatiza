import 'dart:async';

import 'package:asatiza/core/services/push_message.dart';
import 'package:asatiza/core/services/push_messaging_service.dart';

/// [PushMessagingService] for tests: hands out [token] and lets tests send
/// foreground / opened pushes.
class FakePushMessagingService implements PushMessagingService {
  FakePushMessagingService({this.token = 'token-1', this.initial});

  String? token;
  PushMessage? initial;
  int permissionRequests = 0;
  int deletedTokens = 0;

  final StreamController<String> refresh = StreamController<String>.broadcast();
  final StreamController<PushMessage> foreground =
      StreamController<PushMessage>.broadcast();
  final StreamController<PushMessage> opened =
      StreamController<PushMessage>.broadcast();

  @override
  Future<void> init() async {}

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return true;
  }

  @override
  Future<String?> getToken() async => token;

  @override
  Stream<String> get onTokenRefresh => refresh.stream;

  @override
  Stream<PushMessage> get onForegroundMessage => foreground.stream;

  @override
  Stream<PushMessage> get onMessageOpened => opened.stream;

  @override
  Future<PushMessage?> initialMessage() async {
    final m = initial;
    initial = null;
    return m;
  }

  @override
  Future<void> deleteToken() async {
    deletedTokens++;
  }
}
