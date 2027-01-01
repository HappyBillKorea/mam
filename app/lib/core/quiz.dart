import 'dart:math';

import 'package:mam/core/models.dart';
import 'package:mam/core/time.dart';

enum Game {
  schedule('일정 기억하기'),
  date('오늘은 며칠?'),
  money('돈 계산'),
  math('더하기 빼기');

  new(this.label);
  final String label;
}

class Choice {
  const new(this.label, {this.ok = false, this.icon});
  final String label;
  final bool ok;
  final String? icon;
}

class Question {
  const new({
    required this.text,
    required this.choices,
    required this.answer,
    this.sid,
    this.money = const [],
    this.dots = const [],
  });

  final String text;
  final List<Choice> choices;

  /// 맞힌 뒤 보여 주고 읽어 주는 한 문장.
  final String answer;
  final String? sid;

  /// 그림으로 보여 줄 지폐와 동전.
  final List<int> money;

  /// 그림으로 보여 줄 개수. [3, 2]면 세 개와 두 개.
  final List<int> dots;
}

String won(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '$b원';
}

class QuizMaker {
  new(this.level, {Random? random}) : _r = random ?? Random();

  /// 1 쉬움(보기 2개), 2 보통, 3 조금 어려움(보기 3개)
  final int level;
  final Random _r;
  int get _wrong => level == 1 ? 1 : 2;

  int _between(int lo, int hi) => lo + _r.nextInt(hi - lo + 1);
  T _pick<T>(List<T> l) => l[_r.nextInt(l.length)];

  List<Choice> _choices(String right, Iterable<String> wrong, {String? icon}) {
    final w = (wrong.toSet()..remove(right)).toList()..shuffle(_r);
    return [Choice(right, ok: true, icon: icon), ...w.take(_wrong).map(Choice.new)]..shuffle(_r);
  }

  /// 같은 문제가 잇달아 나오지 않게 [n]개를 만든다.
  List<Question> _distinct(int n, Question Function(int) make) {
    final out = <Question>[];
    for (var tries = 0; out.length < n && tries < 200; tries++) {
      final q = make(out.length);
      if (tries > 150 || out.every((o) => _key(o) != _key(q))) out.add(q);
    }
    return out;
  }

  String _key(Question q) => '${q.text}${q.money}${q.dots}';

  List<Question> make(Game game, {List<Schedule> today = const [], Map<String, double> memory = const {}}) =>
      switch (game) {
        Game.schedule => schedule(today, memory),
        Game.math => _distinct(5, (_) => _math()),
        Game.money => _distinct(5, (i) => level > 1 && i.isOdd ? _change() : _count()),
        Game.date => _dates(),
      };

  Question _math() {
    final max = switch (level) {
      1 => 9,
      2 => 20,
      _ => 50,
    };
    final minus = level > 1 && _r.nextBool();
    int a;
    int b;
    if (minus) {
      a = _between(5, max);
      b = _between(1, min(a - 1, level == 2 ? 9 : 20));
    } else {
      a = _between(1, max - 1);
      b = _between(1, min(max - a, level == 1 ? 5 : 20));
    }
    final r = minus ? a - b : a + b;
    final sign = minus ? '빼기' : '더하기';
    return Question(
      text: '$a $sign $b${_numberHasFinal(b) ? '은' : '는'} 얼마일까요?',
      dots: level == 1 ? [a, b] : const [],
      choices: _choices('$r', [r + 1, r - 1, r + 2, if (level > 1) r + 10].where((n) => n > 0).map((n) => '$n')),
      answer: '$a $sign $b, 답은 $r',
    );
  }

  /// 숫자를 한글로 읽을 때 받침이 있는지. (영·일·삼·육·칠·팔, 십)
  static bool _numberHasFinal(int n) => const {0, 1, 3, 6, 7, 8}.contains(n % 10);

  Question _count() {
    final pool = switch (level) {
      1 => [1000, 1000, 1000, 1000, 5000],
      2 => [1000, 1000, 1000, 5000, 10000, 10000],
      _ => [100, 100, 500, 1000, 1000, 5000, 10000],
    }..shuffle(_r);
    final money = pool.take(_between(2, level == 1 ? 3 : 4)).toList()..sort((a, b) => b - a);
    final sum = money.fold(0, (a, b) => a + b);
    final step = level == 3 ? 100 : 1000;
    return Question(
      text: '모두 얼마일까요?',
      money: money,
      choices: _choices(won(sum), [won(sum + step), if (sum > step) won(sum - step), won(sum + step * 5)]),
      answer: '모두 ${won(sum)}이에요',
    );
  }

  Question _change() {
    final paid = level == 2 ? _pick([5000, 10000]) : _pick([5000, 10000, 20000]);
    final step = level == 2 ? 1000 : 500;
    final price = _between(1, paid ~/ step - 1) * step;
    final left = paid - price;
    final item = _pick(['두부', '우유', '사과', '빵', '달걀', '콩나물']);
    return Question(
      text: '${won(price)}짜리 ${josa(item, '을', '를')} 사고 ${won(paid)}을 냈어요. 거스름돈은 얼마일까요?',
      money: [
        if (paid == 20000) ...[10000, 10000] else paid,
      ],
      choices: _choices(won(left), [won(left + step), if (left > step) won(left - step), won(left + step * 2)]),
      answer: '거스름돈은 ${won(left)}이에요',
    );
  }

  List<Question> _dates() {
    final k = nowKst();
    final day = dateKey(k);
    final dow = weekdayOf(day);
    String w(int i) => '${weekdays[(i + 7) % 7]}요일';
    const seasons = ['봄', '여름', '가을', '겨울'];
    final season = seasons[((k.month + 9) % 12) ~/ 3];
    String month(int m) => '${(m - 1) % 12 + 1}월';
    String dom(int d) => '${k.month}월 $d일';
    final last = DateTime.utc(k.year, k.month + 1, 0).day;
    final near = [
      for (final d in [k.day - 1, k.day + 1, k.day - 3, k.day + 5])
        if (d >= 1 && d <= last) dom(d),
    ];
    final base = [
      Question(
        text: '오늘은 무슨 요일일까요?',
        choices: _choices(w(dow), [w(dow + 1), w(dow - 1), w(dow + 3)]),
        answer: '오늘은 ${w(dow)}이에요',
      ),
      Question(
        text: '지금은 몇 월일까요?',
        choices: _choices(month(k.month), [month(k.month + 1), month(k.month + 11), month(k.month + 5)]),
        answer: '지금은 ${month(k.month)}이에요',
      ),
      Question(text: '오늘은 며칠일까요?', choices: _choices(dom(k.day), near), answer: '오늘은 ${dom(k.day)}이에요'),
      Question(text: '지금은 어느 계절일까요?', choices: _choices(season, seasons), answer: '지금은 ${josa(season, '이에요', '예요')}'),
    ]..shuffle(_r);
    final tomorrow = Question(
      text: '내일은 무슨 요일일까요?',
      choices: _choices(w(dow + 1), [w(dow), w(dow + 2), w(dow - 1)]),
      answer: '내일은 ${w(dow + 1)}이에요',
    );
    final year = Question(
      text: '올해는 몇 년일까요?',
      choices: _choices('${k.year}년', ['${k.year - 1}년', '${k.year + 1}년']),
      answer: '올해는 ${k.year}년이에요',
    );
    final half = Question(
      text: '지금은 오전일까요, 오후일까요?',
      choices: [
        Choice('오전', ok: k.hour < 12),
        Choice('오후', ok: k.hour >= 12),
      ],
      answer: k.hour < 12 ? '지금은 오전이에요' : '지금은 오후예요',
    );
    return [...base, if (level == 1) half else tomorrow, if (level == 3) year];
  }

  static const _fillers = [
    ('수영하기', 'exercise'),
    ('빨래하기', 'etc'),
    ('꽃에 물 주기', 'etc'),
    ('편지 쓰기', 'etc'),
    ('은행 가기', 'shopping'),
  ];

  /// 오늘 일정으로 내는 문제. [memory]는 일정별 정답률이며 낮은 일정이 먼저 나온다.
  List<Question> schedule(List<Schedule> today, Map<String, double> memory) {
    if (today.isEmpty) return const [];
    final focus = focusOf(today, memory);
    final titles = today.map((s) => s.title).toList();
    final out = <Question>[];
    for (final s in focus) {
      final sameTime = today.where((o) => o.time == s.time).map((o) => o.title);
      final others = {...today.map((o) => o.title)}..removeAll(sameTime);
      final fill = _fillers.map((f) => f.$1).where((t) => !titles.contains(t)).toList()..shuffle(_r);
      final wrong = [...(others.toList()..shuffle(_r)), ...fill].take(_wrong);
      final iconOf = {for (final f in _fillers) f.$1: f.$2, for (final o in today) o.title: o.icon, s.title: s.icon};
      out.add(
        Question(
          sid: s.sid,
          text: '${sayTime(s.time)}에 할 일은 무엇일까요?',
          choices: [for (final c in _choices(s.title, wrong)) Choice(c.label, ok: c.ok, icon: iconOf[c.label])],
          answer: '${sayTime(s.time)}, ${s.title}',
        ),
      );
    }
    for (final s in focus) {
      // 같은 이름의 일정이 여러 번 있으면 그 시각들은 오답으로 내지 않는다.
      final right = today.where((o) => o.title == s.title).map((o) => o.time).toSet();
      final m = minutesOf(s.time);
      final wrong =
          [
                for (final d in const [-180, 120, 240, -300, 360]) m + d,
              ]
              .where((t) => t >= 360 && t < 1320)
              .map((t) => '${(t ~/ 60).toString().padLeft(2, '0')}:${(t % 60).toString().padLeft(2, '0')}')
              .where((t) => !right.contains(t))
              .map(sayTime);
      out.add(
        Question(
          sid: s.sid,
          text: '${josa(s.title, '은', '는')} 몇 시일까요?',
          choices: _choices(sayTime(s.time), wrong),
          answer: '${josa(s.title, '은', '는')} ${sayTime(s.time)}',
        ),
      );
    }
    return out.take(5).toList();
  }

  /// 한 판에 익힐 일정 최대 3개.
  static List<Schedule> focusOf(List<Schedule> today, Map<String, double> memory) {
    final l = [...today]
      ..sort((a, b) {
        final c = (memory[a.sid] ?? 0).compareTo(memory[b.sid] ?? 0);
        return c != 0 ? c : a.time.compareTo(b.time);
      });
    return l.take(3).toList()..sort((a, b) => a.time.compareTo(b.time));
  }
}
