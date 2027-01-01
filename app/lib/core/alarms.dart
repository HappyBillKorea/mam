import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/time.dart';
import 'package:timezone/timezone.dart' as tz;

class PlannedAlarm {
  const new(this.at, this.title, this.body, this.payload);
  final DateTime at;
  final String title;
  final String body;

  /// 날짜|sid
  final String payload;
}

/// 앞으로 울릴 알림 목록. 아이폰은 앱당 64개까지만 예약할 수 있어 가까운 것부터 60개를 고른다.
List<PlannedAlarm> planAlarms(List<Schedule> schedules, List<Event> events, {int limit = 60}) {
  final now = clock();
  final today = dateKey(kst(now));
  final out = <PlannedAlarm>[];
  for (var i = 0; i < 30; i++) {
    final day = addDays(today, i);
    for (final s in schedulesOn(schedules, day)) {
      if (i == 0 && doneAt(events, s.sid, day) != null) continue;
      final at = instantOf(day, s.time);
      final payload = '$day|${s.sid}';
      if (at.isAfter(now)) {
        out.add(PlannedAlarm(at, s.title, '${josa(sayTime(s.time), '이에요', '예요')}. 지금 할 시간이에요.', payload));
      }
      // 놓치기 쉬우므로 오늘과 내일 것은 15분 뒤 한 번 더 알린다.
      final again = at.add(const Duration(minutes: 15));
      if (i < 2 && again.isAfter(now)) {
        out.add(PlannedAlarm(again, s.title, '하셨나요? 눌러서 알려 주세요.', payload));
      }
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out.take(limit).toList();
}

class Alarms {
  final _plugin = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<String>.broadcast();
  Future<void> _queue = Future.value();
  bool _ready = false;
  String? _launch;
  String? _synced;

  Stream<String> get taps => _taps.stream;

  /// 알림을 눌러 앱이 켜졌다면 그 알림. 한 번만 돌려준다.
  String? takeLaunch() {
    final l = _launch;
    _launch = null;
    return l;
  }

  Future<void> init() async {
    if (kIsWeb || _ready) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        if (r.payload != null) _taps.add(r.payload!);
      },
    );
    final d = await _plugin.getNotificationAppLaunchDetails();
    if (d?.didNotificationLaunchApp ?? false) _launch = d!.notificationResponse?.payload;
    _ready = true;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  Future<void> askPermission() async {
    if (!_ready) return;
    await _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );
    await _android?.requestNotificationsPermission();
    if (!(await _android?.canScheduleExactNotifications() ?? true)) {
      await _android?.requestExactAlarmsPermission();
    }
  }

  /// 예약을 통째로 새로 맞춘다. 겹쳐 불려도 차례대로 처리한다.
  Future<void> sync(List<PlannedAlarm> plan) => _queue = _queue.then((_) => _sync(plan)).catchError((Object e) {
    debugPrint('alarm sync failed: $e');
  });

  Future<void> _sync(List<PlannedAlarm> plan) async {
    if (!_ready) return;
    final exact = await _android?.canScheduleExactNotifications() ?? true;
    final signature =
        '$exact ${[for (final a in plan) '${a.at.millisecondsSinceEpoch}${a.title}${a.payload}'].join(',')}';
    if (signature == _synced) return;
    _synced = null; // 도중에 실패하면 다음번에 처음부터 다시 맞춘다.
    await _plugin.cancelAllPendingNotifications();
    for (final (i, a) in plan.indexed) {
      await _plugin.zonedSchedule(
        id: i,
        scheduledDate: tz.TZDateTime.from(a.at, tz.UTC),
        title: a.title,
        body: a.body,
        payload: a.payload,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'schedule',
            '일정 알림',
            channelDescription: '할 일 시간이 되면 알려 드려요',
            importance: Importance.max,
            priority: Priority.high,
            category: AndroidNotificationCategory.reminder,
          ),
          iOS: DarwinNotificationDetails(),
        ),
      );
    }
    _synced = signature;
  }
}
