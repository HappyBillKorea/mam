import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/app/app_cubit.dart';
import 'package:mam/core/api.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/time.dart';

class DayItem {
  new(Json j)
    : schedule = Schedule.fromJson(j),
      doneAt = j['doneAt'] as int?,
      seenAt = j['seenAt'] as int?,
      seenCount = j['seenCount'] as int;
  final Schedule schedule;
  final int? doneAt;
  final int? seenAt;
  final int seenCount;
}

class DayReport {
  new(Json j)
    : date = j['date'] as String,
      items = [for (final i in j['items'] as List) DayItem(i as Json)],
      events = [for (final e in j['events'] as List) Event.fromJson(e as Json)];
  final String date;
  final List<DayItem> items;
  final List<Event> events;
  int count(String type) => events.where((e) => e.type == type).length;
}

typedef WeekDay = ({String date, int total, int done, int opens, int games});
typedef Memory = ({String title, int ok, int total});

class CareState extends Equatable {
  const new({this.info, this.today, this.week = const [], this.memory = const [], this.error, this.stamp = 0});
  final CareInfo? info;
  final DayReport? today;
  final List<WeekDay> week;
  final List<Memory> memory;
  final String? error;
  final int stamp;
  @override
  List<Object?> get props => [stamp, error];
}

class CareInfo {
  new(Json j)
    : login = j['login'] as String,
      momName = j['momName'] as String,
      level = j['level'] as int,
      devices = j['devices'] as int,
      lastSync = j['lastSync'] as int?,
      schedules = [for (final s in j['schedules'] as List) Schedule.fromJson(s as Json)],
      photos = [for (final p in j['photos'] as List) Photo.fromJson(p as Json)];
  final String login;
  final String momName;
  final int level;
  final int devices;
  final int? lastSync;
  final List<Schedule> schedules;
  final List<Photo> photos;
}

class CareCubit extends Cubit<CareState> with WidgetsBindingObserver {
  new({required this.app}) : super(const CareState());
  final AppCubit app;
  Timer? _timer;
  bool _visible = true;

  void start() {
    WidgetsBinding.instance.addObserver(this);
    unawaited(refresh());
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_visible) unawaited(refresh());
    });
  }

  @override
  Future<void> close() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    return super.close();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _visible = state == AppLifecycleState.resumed;
    if (_visible) unawaited(refresh());
  }

  Future<void> refresh() async {
    try {
      final [info, day, week] = await Future.wait([
        app.api.get('/api/care/state'),
        app.api.get('/api/care/day?date=${dateKey(nowKst())}'),
        app.api.get('/api/care/week'),
      ]);
      if (isClosed) return;
      emit(
        CareState(
          stamp: state.stamp + 1,
          info: CareInfo(info),
          today: DayReport(day),
          week: [
            for (final d in (week['days'] as List).cast<Json>())
              (
                date: d['date'] as String,
                total: d['total'] as int,
                done: d['done'] as int,
                opens: d['opens'] as int,
                games: d['games'] as int,
              ),
          ],
          memory: [
            for (final m in (week['memory'] as List).cast<Json>())
              (title: m['title'] as String, ok: m['ok'] as int, total: m['total'] as int),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (isClosed) return;
      if (e.signedOut) {
        await app.signOut();
        return;
      }
      emit(
        CareState(
          info: state.info,
          today: state.today,
          week: state.week,
          memory: state.memory,
          error: e.message,
          stamp: state.stamp + 1,
        ),
      );
    }
  }

  Future<DayReport> day(String date) async => DayReport(await app.api.get('/api/care/day?date=$date'));

  /// 반복 일정의 시각이 이미 지나 내일부터 시작하면 true.
  Future<bool> saveSchedule(String? sid, Json body) async {
    final j = sid == null
        ? await app.api.post('/api/care/schedules', body)
        : await app.api.put('/api/care/schedules/$sid', body);
    await refresh();
    return j['startsTomorrow'] == true;
  }

  Future<void> removeSchedule(String sid) => _then(app.api.delete('/api/care/schedules/$sid'));
  Future<void> addPhoto(Uint8List bytes, String caption, String year) =>
      _then(app.api.uploadPhoto(bytes, caption: caption, year: year));
  Future<void> removePhoto(String id) => _then(app.api.delete('/api/care/photos/$id'));
  Future<void> saveSettings(String momName, int level) =>
      _then(app.api.post('/api/care/settings', {'momName': momName, 'level': level}));
  Future<void> disconnect() => _then(app.api.post('/api/care/disconnect'));
  Future<String> pairCode() async => (await app.api.post('/api/care/pair'))['code'] as String;
  Future<void> changePassword(String old, String next) =>
      app.api.post('/api/care/password', {'old': old, 'password': next});
  Future<void> deleteAccount(String password) async {
    await app.api.post('/api/care/delete-account', {'login': state.info!.login, 'password': password});
    await app.signOut();
  }

  Future<void> _then(Future<Object?> f) async {
    await f;
    await refresh();
  }
}
