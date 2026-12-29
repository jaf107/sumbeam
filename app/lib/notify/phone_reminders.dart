import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'reminder_list.dart';

/// Hands reminders to the iPhone, Mac or Android phone, which shows them even while Sumbeam is closed. No server
/// takes part. Tests use their own copy of this class.
class PhoneReminders {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _started;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails('reminders', 'Reminders', visibility: NotificationVisibility.private),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
  );

  /// Asking comes later, from the sheet, so nothing pops up at the start.
  Future<void> _start() => _started ??= _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
      macOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    ),
  );

  /// Shows the system's own question. True when the person allowed it.
  Future<bool> ask() async {
    await _start();
    final allowed = await Future.wait([
      ?_plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(
        alert: true,
        sound: true,
      ),
      ?_plugin.resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>()?.requestPermissions(
        alert: true,
        sound: true,
      ),
      ?_plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission(),
    ]);
    return allowed.any((yes) => yes ?? false);
  }

  /// Takes back every planned reminder and plans [reminders] instead. One shown already stays.
  Future<void> plan(List<Reminder> reminders) async {
    await _start();
    await _plugin.cancelAllPendingNotifications();
    for (final (i, reminder) in reminders.indexed) {
      await _plugin.zonedSchedule(
        id: i,
        title: reminder.title,
        body: reminder.text,
        // ponytail: an exact moment in UTC, so a daily one moves by an hour where clocks change for summer.
        // Plan it in the phone's own time zone (the flutter_timezone package) if that matters.
        scheduledDate: tz.TZDateTime.from(reminder.at, tz.UTC),
        notificationDetails: _details,
        // Exact times would need one more permission. A few minutes late is fine for a reminder.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: reminder.everyDay ? DateTimeComponents.time : null,
      );
    }
  }

  /// Shows one at once, such as when a bank goes quiet.
  Future<void> showNow(String title, String text) async {
    await _start();
    // Far above the planned ones, so it never replaces one of them.
    await _plugin.show(id: 100000 + title.hashCode % 100000, title: title, body: text, notificationDetails: _details);
  }
}
