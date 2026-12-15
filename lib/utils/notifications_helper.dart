import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:permission_handler/permission_handler.dart';

class NotificationHelper {
  static final _notifications = FlutterLocalNotificationsPlugin();

  /// ✅ تهيئة الإشعارات
  static Future<void> init() async {
    tz_data.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _notifications.initialize(initSettings);
  }

  /// 🔔 جدولة إشعارات الصباح والمساء اليومية
  static Future<void> scheduleDailyNotifications() async {
    try {
      tz_data.initializeTimeZones();

      if (Platform.isAndroid) {
        final androidVersion =
            int.tryParse(
              RegExp(
                    r'Android (\d+)',
                  ).firstMatch(Platform.operatingSystemVersion)?.group(1) ??
                  '30',
            ) ??
            30;

        // 🟢 Android 12+
        if (androidVersion >= 31) {
          final status = await Permission.scheduleExactAlarm.status;
          if (!status.isGranted) {
            final result = await Permission.scheduleExactAlarm.request();
            if (!result.isGranted) {
              debugPrint("⚠️ المستخدم رفض إذن الجدولة الدقيقة");
              return;
            }
          }
        }

        // 🔵 Android 13+
        if (androidVersion >= 33) {
          final notifStatus = await Permission.notification.status;
          if (!notifStatus.isGranted) {
            final notifResult = await Permission.notification.request();
            if (!notifResult.isGranted) {
              debugPrint("⚠️ المستخدم رفض إذن الإشعارات");
              return;
            }
          }
        }
      }

      // ☀️ إشعار الصباح
      await _notifications.zonedSchedule(
        1,
        '☀️ أذكار الصباح',
        'ابدأ يومك بذكر الله 🌿',
        _nextInstanceOf(6, 0),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'azkar_morning',
            'أذكار الصباح',
            channelDescription: 'تنبيه يومي لأذكار الصباح',
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );

      // 🌙 إشعار المساء
      await _notifications.zonedSchedule(
        2,
        '🌙 أذكار المساء',
        'اذكر الله قبل مغيب الشمس 🤲',
        _nextInstanceOf(18, 0),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'azkar_evening',
            'أذكار المساء',
            channelDescription: 'تنبيه يومي لأذكار المساء',
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );

      debugPrint("✅ تم جدولة إشعارات الأذكار بنجاح");
    } catch (e) {
      debugPrint("❌ خطأ أثناء جدولة الإشعارات: $e");
    }
  }

  /// 🕓 تحديد وقت الإشعار التالي
  static tz.TZDateTime _nextInstanceOf(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  /// ❌ إلغاء جميع الإشعارات
  static Future<void> cancelAllNotifications() async {
    await _notifications.cancelAll();
    debugPrint("🛑 تم إلغاء جميع الإشعارات");
  }

  /// ⚙️ فتح إعدادات التطبيق
  static Future<void> openNotificationSettings() async {
    if (Platform.isAndroid) await openAppSettings();
  }
}
