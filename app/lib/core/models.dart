import 'package:equatable/equatable.dart';
import 'package:mam/core/time.dart';

typedef Json = Map<String, dynamic>;

enum Repeat { daily, weekly, once }

class Schedule extends Equatable {
  const new({
    required this.sid,
    required this.title,
    required this.icon,
    required this.note,
    required this.time,
    required this.repeat,
    required this.days,
    required this.date,
    required this.byMom,
    required this.validFrom,
  });

  factory fromJson(Json j) => Schedule(
    sid: j['sid'] as String,
    title: j['title'] as String,
    icon: j['icon'] as String,
    note: j['note'] as String,
    time: j['time'] as String,
    repeat: Repeat.values.byName(j['repeat'] as String),
    days: (j['days'] as List).cast<int>(),
    date: j['date'] as String,
    byMom: j['createdBy'] == 'mom',
    validFrom: j['validFrom'] as String,
  );

  final String sid;
  final String title;
  final String icon;
  final String note;
  final String time;
  final Repeat repeat;
  final List<int> days;
  final String date;
  final bool byMom;
  final String validFrom;

  bool occursOn(String day) {
    if (day.compareTo(validFrom) < 0) return false;
    return switch (repeat) {
      Repeat.daily => true,
      Repeat.weekly => days.contains(weekdayOf(day)),
      Repeat.once => date == day,
    };
  }

  String get repeatLabel => switch (repeat) {
    Repeat.daily => '매일',
    Repeat.weekly => '매주 ${days.map((d) => weekdays[d]).join('·')}',
    Repeat.once => sayDate(date),
  };

  @override
  List<Object?> get props => [
    sid, title, icon, note, time, repeat, days, date, byMom, validFrom, //
  ];
}

List<Schedule> schedulesOn(List<Schedule> all, String day) =>
    all.where((s) => s.occursOn(day)).toList()..sort((a, b) => a.time.compareTo(b.time));

class Photo extends Equatable {
  const new({required this.id, required this.caption, required this.year});

  factory fromJson(Json j) => Photo(id: j['id'] as String, caption: j['caption'] as String, year: j['year'] as String);

  final String id;
  final String caption;
  final String year;

  @override
  List<Object?> get props => [id, caption, year];
}

class Event extends Equatable {
  const new({required this.id, required this.type, required this.at, this.sid, this.title = '', this.data = const {}});

  factory fromJson(Json j) => Event(
    id: j['id'] as String,
    type: j['type'] as String,
    at: j['at'] as int,
    sid: j['sid'] as String?,
    title: j['title'] as String? ?? '',
    data: (j['data'] as Map?)?.cast<String, dynamic>() ?? const {},
  );

  final String id;

  /// open, seen, done, undo, game, photo
  final String type;
  final int at;
  final String? sid;
  final String title;
  final Json data;

  String get date => dateKey(kst(fromMs(at)));

  Json toJson() => {'id': id, 'type': type, 'at': at, 'sid': sid, 'title': title, 'data': data};

  @override
  List<Object?> get props => [id];
}

/// 그날 마친 시각. 마치지 않았거나 취소했으면 null.
int? doneAt(Iterable<Event> events, String sid, String day) {
  final mine = events.where((e) => e.sid == sid && e.date == day && (e.type == 'done' || e.type == 'undo')).toList()
    ..sort((a, b) => a.at.compareTo(b.at));
  return mine.isNotEmpty && mine.last.type == 'done' ? mine.last.at : null;
}
