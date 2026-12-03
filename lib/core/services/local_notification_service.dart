/// Notifications the app shows itself while it is open (a push that arrives
/// in the foreground). Implementations never throw; when unavailable every
/// call is a no-op.
abstract interface class LocalNotificationService {
  /// Creates the notification channel and starts listening for taps. Call
  /// once before anything else.
  Future<void> init();

  /// Shows a notification; tapping it emits [payload] on [onTap].
  Future<void> show({
    required int id,
    required String title,
    required String body,
    String? payload,
  });

  /// Payloads of tapped notifications while the app runs.
  Stream<String> get onTap;

  /// The payload of the notification that started the app, if any
  /// (returned once).
  Future<String?> launchPayload();
}
