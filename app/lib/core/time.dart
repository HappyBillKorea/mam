/// 모든 일정은 한국 시간 기준이다. (UTC+9 고정)
const _kst = Duration(hours: 9);

/// 시험에서 바꿔 끼울 수 있는 현재 시각.
DateTime Function() clock = DateTime.now;

/// 연·월·일·시·분이 한국 시간으로 읽히는 값.
DateTime kst(DateTime t) => t.toUtc().add(_kst);
DateTime nowKst() => kst(clock());
DateTime fromMs(int ms) => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

String _two(int n) => n.toString().padLeft(2, '0');
String dateKey(DateTime k) => '${k.year}-${_two(k.month)}-${_two(k.day)}';
String timeKey(DateTime k) => '${_two(k.hour)}:${_two(k.minute)}';
DateTime parseDate(String date) => DateTime.parse('${date}T00:00:00Z');
String addDays(String date, int n) => dateKey(parseDate(date).add(Duration(days: n)));

/// 0=일요일
int weekdayOf(String date) => parseDate(date).weekday % 7;
const weekdays = ['일', '월', '화', '수', '목', '금', '토'];

/// 한국 날짜와 시각이 가리키는 실제 순간.
DateTime instantOf(String date, String time) => DateTime.parse('${date}T$time:00Z').subtract(_kst);

int minutesOf(String time) => int.parse(time.substring(0, 2)) * 60 + int.parse(time.substring(3));

String sayTime(String time) {
  final h = int.parse(time.substring(0, 2));
  final m = int.parse(time.substring(3));
  final part = switch (h) {
    0 => '밤',
    < 12 => '오전',
    12 => '낮',
    _ => '오후',
  };
  final hour = h % 12 == 0 ? 12 : h % 12;
  return '$part $hour시${m == 0 ? '' : ' $m분'}';
}

String sayDate(String date) {
  final d = parseDate(date);
  return '${d.month}월 ${d.day}일 ${weekdays[d.weekday % 7]}요일';
}

String sayMs(int ms) => sayTime(timeKey(kst(fromMs(ms))));

/// 받침에 맞는 조사를 붙인다. josa('약', '은', '는') → 약은
String josa(String word, String withFinal, String without) {
  final c = word.isEmpty ? 0 : word.codeUnitAt(word.length - 1);
  final has = c >= 0xAC00 && c <= 0xD7A3 && (c - 0xAC00) % 28 != 0;
  return '$word${has ? withFinal : without}';
}
