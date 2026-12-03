import 'push_message.dart';

/// Push messages from the server (Firebase Cloud Messaging). Implementations
/// never throw: when push is unavailable (no Firebase setup, not Android)
/// every call is a no-op, streams stay empty and [getToken] returns null.
abstract interface class PushMessagingService {
  /// Starts the push SDK. Call once before anything else.
  Future<void> init();

  /// Asks the user to allow notifications (Android 13+). True when allowed.
  Future<bool> requestPermission();

  /// This phone's push address, or null.
  Future<String?> getToken();

  /// A new push address for this phone.
  Stream<String> get onTokenRefresh;

  /// A push that arrived while the app is open (Android does not show it).
  Stream<PushMessage> get onForegroundMessage;

  /// The user tapped a push while the app was in the background.
  Stream<PushMessage> get onMessageOpened;

  /// The push the user tapped to start the app, if any (returned once).
  Future<PushMessage?> initialMessage();

  /// Invalidates this phone's push address (log-out).
  Future<void> deleteToken();
}
