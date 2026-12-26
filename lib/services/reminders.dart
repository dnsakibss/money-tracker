import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../logic/language.dart';

/// The daily "add today's spending" notification.
class Reminders {
  static const _id = 1;

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _setup;

  Future<void> _ensureReady() => _setup ??= _init();

  Future<void> _init() async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        // Permission is asked for when the user turns the reminder on.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  /// Schedules the reminder for every day at [hour]:[minute].
  /// Returns false when the user didn't allow notifications.
  Future<bool> enable(int hour, int minute) async {
    await _ensureReady();
    if (!await _requestPermission()) return false;

    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
    final now = tz.TZDateTime.now(tz.local);
    var next = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!next.isAfter(now)) {
      next = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + 1,
        hour,
        minute,
      );
    }
    await _plugin.zonedSchedule(
      id: _id,
      title: tr('Did you spend anything today?', 'আজ কি কিছু খরচ করেছেন?'),
      body: tr(
        'Add it now while you remember. It takes a few seconds.',
        'মনে থাকতেই লিখে রাখুন। কয়েক সেকেন্ড লাগবে।',
      ),
      scheduledDate: next,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminder',
          tr('Daily reminder', 'প্রতিদিনের রিমাইন্ডার'),
          channelDescription: 'Reminds you to add the day\'s spending',
        ),
        iOS: DarwinNotificationDetails(),
      ),
      // Inexact needs no special alarm permission. It may arrive a little late.
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
    return true;
  }

  Future<void> disable() async {
    await _ensureReady();
    await _plugin.cancel(id: _id);
  }

  Future<bool> _requestPermission() async {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }
}
