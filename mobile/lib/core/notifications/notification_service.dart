import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final timerNotificationsProvider = NotifierProvider<TimerNotifications, bool>(
  TimerNotifications.new,
);

class TimerNotifications extends Notifier<bool> {
  static const _storage = FlutterSecureStorage();
  int _revision = 0;
  @override
  bool build() {
    Future.microtask(() async {
      final revision = _revision;
      try {
        final saved = await _storage.read(key: 'timer_alerts_enabled');
        if (ref.mounted && revision == _revision) state = saved != 'false';
      } catch (_) {}
    });
    return true;
  }

  void setEnabled(bool enabled) {
    _revision++;
    state = enabled;
    _storage
        .write(key: 'timer_alerts_enabled', value: enabled.toString())
        .catchError((Object _) {});
  }
}

final timerAlertsProvider = Provider<TimerAlerts>((ref) => TimerAlerts());

/// One OS alarm for the one active category; it does not depend on a Dart ticker.
class TimerAlerts {
  static const _id = 4201;
  static final _plugin = FlutterLocalNotificationsPlugin();
  static Future<void>? _initialization;
  static Future<void> _queue = Future.value();
  Future<void>? _permission;
  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  Future<void> _initialize() => _initialization ??= () async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }();

  Future<void> requestPermission() => _permission ??= () async {
    if (!_supported) return;
    try {
      await _initialize();
      await _android?.requestNotificationsPermission();
    } catch (_) {}
  }();

  Future<void> enablePreciseAlerts() async {
    if (!_supported) return;
    try {
      await _initialize();
      await _android?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  Future<void> cancel() {
    _queue = _queue.then((_) async {
      if (!_supported) return;
      try {
        await _initialize();
        await _plugin.cancel(id: _id);
      } catch (_) {}
    });
    return _queue;
  }

  Future<String?> schedule(
    String categoryName,
    int remainingSeconds,
    String itemId,
  ) async {
    if (!_supported) return null;
    String? message;
    // Capture the deadline before waiting for permissions or previous alarm operations.
    final deadline = DateTime.now().add(Duration(seconds: remainingSeconds));
    _queue = _queue.then((_) async {
      try {
        await _initialize();
        if (_permission != null) await _permission;
        await _plugin.cancel(id: _id);
        if (remainingSeconds <= 0 || !deadline.isAfter(DateTime.now())) return;
        if (await _android?.areNotificationsEnabled() != true) {
          message = 'Notifications are off. Enable them in Android settings to hear when time is up.';
          return;
        }
        final precise =
            await _android?.canScheduleExactNotifications() ?? false;
        const details = NotificationDetails(
          android: AndroidNotificationDetails(
            'timer_channel',
            'Category Timer Alerts',
            channelDescription:
                'Alerts when a category reaches its planned time',
            importance: Importance.high,
            priority: Priority.high,
          ),
        );
        await _plugin.zonedSchedule(
          id: _id,
          title: 'Time is up for $categoryName!',
          body: 'Your category is now in overtime. Continue or take a break.',
          scheduledDate: tz.TZDateTime.from(deadline, tz.UTC),
          notificationDetails: details,
          androidScheduleMode: precise
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
          payload: itemId,
        );
        if (!precise) message = 'Timer alerts may arrive late. Enable precise alerts for better timing.';
      } catch (_) {
        message = 'Could not schedule the timer alert. Check notification permissions.';
      }
    });
    await _queue;
    return message;
  }
}

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  static Future<void> initialize() async {
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    try {
      await _notificationsPlugin.initialize(settings: initSettings);
      _initialized = true;
    } catch (_) {
      // In test environments or unsupported platforms, continue gracefully
    }
  }

  static Future<void> showOvertimeNotification({
    required String categoryName,
  }) async {
    if (!_initialized) await initialize();

    const androidDetails = AndroidNotificationDetails(
      'timer_channel',
      'Category Timer Alerts',
      channelDescription: 'Alerts when a budgeted category timer reaches zero and enters overtime',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    try {
      await _notificationsPlugin.show(
        id: categoryName.hashCode,
        title: 'Time is up for $categoryName!',
        body: 'You have used your budgeted time for this category and entered overtime.',
        notificationDetails: details,
      );
    } catch (_) {
      // Gracefully handle if notifications disabled by user
    }
  }
}
