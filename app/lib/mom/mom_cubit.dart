import 'dart:async';
import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/app/app_cubit.dart';
import 'package:mam/core/alarms.dart';
import 'package:mam/core/api.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/time.dart';
import 'package:uuid/uuid.dart';

class MomState extends Equatable {
  const new({
    this.loaded = false,
    this.momName = '',
    this.level = 1,
    this.schedules = const [],
    this.events = const [],
    this.photos = const [],
    this.memory = const {},
    this.minute = '',
    this.alarm,
  });

  final bool loaded;
  final String momName;
  final int level;
  final List<Schedule> schedules;

  /// 서버가 아는 오늘 기록과 아직 못 보낸 기록을 합친 것.
  final List<Event> events;
  final List<Photo> photos;
  final Map<String, double> memory;

  /// 분이 바뀌면 화면을 다시 그리기 위한 값.
  final String minute;

  /// 지금 화면에 띄울 알림. 날짜|sid
  final String? alarm;

  List<Schedule> get today => schedulesOn(schedules, dateKey(nowKst()));
  int? doneToday(String sid) => doneAt(events, sid, dateKey(nowKst()));

  /// 오늘 핀 꽃: 마친 일정과 끝까지 한 놀이마다 한 송이.
  int get flowers {
    final day = dateKey(nowKst());
    return today.where((s) => doneToday(s.sid) != null).length +
        events.where((e) => e.date == day && e.type == 'game' && e.data['finished'] == true).length;
  }

  MomState copyWith({List<Event>? events, String? minute, String? Function()? alarm}) => MomState(
    loaded: loaded,
    momName: momName,
    level: level,
    schedules: schedules,
    events: events ?? this.events,
    photos: photos,
    memory: memory,
    minute: minute ?? this.minute,
    alarm: alarm == null ? this.alarm : alarm(),
  );

  @override
  List<Object?> get props => [loaded, momName, level, schedules, events, photos, memory, minute, alarm];
}

/// 일정 시각과 지금의 관계.
enum Moment { early, now, late }

Moment momentOf(Schedule s) {
  final diff = minutesOf(timeKey(nowKst())) - minutesOf(s.time);
  if (diff < -60) return Moment.early;
  return diff > 120 ? Moment.late : Moment.now;
}

class MomCubit extends Cubit<MomState> with WidgetsBindingObserver {
  new({required this.app}) : super(const MomState());

  final AppCubit app;
  Timer? _timer;
  StreamSubscription<String>? _taps;
  List<Event> _queue = [];
  bool _sending = false;
  int _ticks = 0;
  final Map<String, DateTime> _snoozed = {};
  final Set<String> _answered = {};

  void start() {
    WidgetsBinding.instance.addObserver(this);
    final p = app.store.prefs;
    _queue = [for (final s in p.getStringList('queue') ?? const <String>[]) Event.fromJson(jsonDecode(s) as Json)];
    final saved = p.getString('mom');
    if (saved != null) _apply(jsonDecode(saved) as Json);
    _taps = app.alarms.taps.listen(_openAlarm);
    final launch = app.alarms.takeLaunch();
    // 화면이 알림을 받을 준비가 된 다음에 띄운다.
    if (launch != null) WidgetsBinding.instance.addPostFrameCallback((_) => _openAlarm(launch));
    _opened();
    unawaited(refresh());
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => tick());
  }

  @override
  Future<void> close() async {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    await _taps?.cancel();
    await super.close();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _opened();
      unawaited(refresh());
      tick();
    }
  }

  /// 앱을 연 기록. 잠깐 나갔다 온 것은 한 번으로 본다.
  void _opened() {
    final now = clock().millisecondsSinceEpoch;
    final last = app.store.prefs.getInt('opened') ?? 0;
    if (now - last > 10 * 60 * 1000) {
      unawaited(app.store.prefs.setInt('opened', now));
      log('open');
    }
  }

  void tick() {
    final k = nowKst();
    final day = dateKey(k);
    final minute = '$day ${timeKey(k)}';
    if (minute != state.minute) emit(state.copyWith(minute: minute));
    if (_ticks++ % 6 == 5) unawaited(refresh());

    final current = state.alarm;
    if (current != null) {
      // 날짜가 넘어간 알림에 답하면 다음 날 기록이 되므로 닫는다.
      if (!current.startsWith(day)) emit(state.copyWith(alarm: () => null));
      return;
    }
    for (final s in state.today) {
      final key = '$day|${s.sid}';
      final late = minutesOf(timeKey(k)) - minutesOf(s.time);
      final snooze = _snoozed[key];
      if (late < 0 || late > 60 || _answered.contains(key) || state.doneToday(s.sid) != null) continue;
      if (snooze != null && clock().isBefore(snooze)) continue;
      emit(state.copyWith(alarm: () => key));
      return;
    }
  }

  void _openAlarm(String payload) {
    if (payload.startsWith(dateKey(nowKst()))) emit(state.copyWith(alarm: () => payload));
  }

  void closeAlarm({bool later = false}) {
    final key = state.alarm;
    if (key == null) return;
    if (later) {
      _snoozed[key] = clock().add(const Duration(minutes: 10));
    } else {
      _answered.add(key);
    }
    emit(state.copyWith(alarm: () => null));
  }

  void log(String type, {String? sid, Json data = const {}}) {
    final e = Event(id: const Uuid().v4(), type: type, at: clock().millisecondsSinceEpoch, sid: sid, data: data);
    _queue = [..._queue, e];
    unawaited(_saveQueue());
    emit(state.copyWith(events: [...state.events, e]));
    if (type == 'done' || type == 'undo') _syncAlarms();
    unawaited(_flush());
  }

  Future<void> _saveQueue() => app.store.prefs.setStringList('queue', [for (final e in _queue) jsonEncode(e.toJson())]);

  /// 쌓인 기록을 보낸다. 인터넷이 끊겨 있으면 남겨 두었다가 다음에 보낸다.
  Future<void> _flush() async {
    if (_sending) return;
    _sending = true;
    try {
      while (_queue.isNotEmpty) {
        final batch = _queue.take(100).toList();
        await app.api.post('/api/mom/events', {
          'events': [for (final e in batch) e.toJson()],
        });
        final sent = {for (final e in batch) e.id};
        _queue = _queue.where((e) => !sent.contains(e.id)).toList();
        await _saveQueue();
      }
    } on ApiException catch (e) {
      if (e.signedOut) await app.signOut();
    } finally {
      _sending = false;
    }
  }

  Future<void> refresh() async {
    try {
      await _flush();
      if (isClosed || app.api.token == null) return;
      final j = await app.api.get('/api/mom/state');
      if (isClosed || app.api.token == null) return;
      await app.store.prefs.setString('mom', jsonEncode(j));
      _apply(j);
    } on ApiException catch (e) {
      if (e.signedOut && !isClosed) await app.signOut();
    }
  }

  void _apply(Json j) {
    final server = [for (final e in j['events'] as List) Event.fromJson(e as Json)];
    final known = {for (final e in server) e.id};
    final next = MomState(
      loaded: true,
      momName: j['momName'] as String,
      level: j['level'] as int,
      schedules: [for (final s in j['schedules'] as List) Schedule.fromJson(s as Json)],
      events: [...server, ..._queue.where((e) => !known.contains(e.id))],
      photos: [for (final p in j['photos'] as List) Photo.fromJson(p as Json)],
      memory: {
        for (final MapEntry(:key, :value) in (j['memory'] as Json).entries)
          key: ((value as Json)['ok'] as int) / (value['total'] as int),
      },
      minute: state.minute,
      alarm: state.alarm,
    );
    emit(next);
    _syncAlarms();
  }

  void _syncAlarms() => unawaited(app.alarms.sync(planAlarms(state.schedules, state.events)));

  Future<void> addSchedule(Json body) async {
    await app.api.post('/api/mom/schedules', body);
    await refresh();
  }

  Future<void> removeSchedule(String sid) async {
    await app.api.delete('/api/mom/schedules/$sid');
    await refresh();
  }
}
