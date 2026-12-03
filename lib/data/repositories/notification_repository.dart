import '../models/app_notification.dart';
import '../models/notification_settings.dart';

/// In-app notifications. Rows are created by the server (database
/// triggers); the app reads them, marks them seen / read and changes the
/// switches. Throws only `Failure` types.
abstract interface class NotificationRepository {
  /// [userId]'s notifications, newest first. Emits again on every change.
  Stream<List<AppNotification>> watchNotifications(String userId);

  Future<void> markRead({
    required String notificationId,
    required String userId,
  });

  Future<void> markAllRead(String userId);

  /// The Notifications tab was opened: every notification of [userId] is
  /// seen, so the tab badge clears. Read state is unchanged.
  Future<void> markAllSeen(String userId);

  /// Which notifications [userId] wants (Settings switches).
  Stream<NotificationSettings> watchSettings(String userId);

  Future<void> updateSettings(String userId, NotificationSettings settings);

  /// This phone's push address [token] now belongs to [userId] (moved from
  /// any earlier user of the phone).
  Future<void> registerDevice({required String userId, required String token});

  /// [userId] no longer gets pushes on the phone with [token].
  Future<void> unregisterDevice({
    required String userId,
    required String token,
  });
}
