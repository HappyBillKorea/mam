import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/quiz.dart';
import 'package:mam/core/time.dart';

Schedule item(String sid, String title, String time) => Schedule(
  sid: sid,
  title: title,
  icon: 'etc',
  note: '',
  time: time,
  repeat: Repeat.daily,
  days: const [],
  date: '',
  byMom: false,
  validFrom: '2020-01-01',
);

void main() {
  tearDown(() => clock = DateTime.now);

  final today = [
    item('a', '약 먹기', '08:00'),
    item('b', '산책하기', '08:00'),
    item('c', '약 먹기', '20:00'),
    item('d', '전화하기', '15:00'),
  ];

  test('모든 문제는 정답이 하나이고 보기가 겹치지 않는다', () {
    for (var seed = 0; seed < 300; seed++) {
      // 연초·연말·윤일을 포함해 여러 날짜에서 확인한다.
      clock = () => DateTime.utc(2027, 12, 20).add(Duration(hours: seed * 7));
      for (final level in [1, 2, 3]) {
        for (final g in Game.values) {
          final qs = QuizMaker(level, random: Random(seed)).make(g, today: today);
          expect(qs, isNotEmpty);
          for (final q in qs) {
            expect(q.choices.where((c) => c.ok), hasLength(1), reason: q.text);
            expect(q.choices.map((c) => c.label).toSet(), hasLength(q.choices.length), reason: q.text);
            expect(q.choices.length, greaterThan(1), reason: q.text);
          }
        }
      }
    }
  });

  test('계산 답이 그림과 맞는다', () {
    for (var seed = 0; seed < 200; seed++) {
      for (final q in QuizMaker(1, random: Random(seed)).make(Game.math)) {
        expect(q.choices.firstWhere((c) => c.ok).label, '${q.dots[0] + q.dots[1]}');
      }
      for (final q in QuizMaker(3, random: Random(seed)).make(Game.money)) {
        final sum = q.money.fold(0, (a, b) => a + b);
        final right = q.choices.firstWhere((c) => c.ok).label;
        if (q.text == '모두 얼마일까요?') {
          expect(right, won(sum));
        } else {
          final price = RegExp('^([0-9,]+원)짜리').firstMatch(q.text)!.group(1)!;
          final n = int.parse(price.replaceAll(RegExp('[,원]'), ''));
          expect(right, won(sum - n));
        }
      }
    }
  });

  test('같은 시각이거나 이름이 같은 일정을 오답으로 내지 않는다', () {
    for (var seed = 0; seed < 300; seed++) {
      for (final q in QuizMaker(3, random: Random(seed)).schedule(today, const {})) {
        final labels = q.choices.map((c) => c.label).toList();
        if (q.text.startsWith('오전 8시')) {
          expect(labels, isNot(containsAll(['약 먹기', '산책하기'])));
        }
        if (q.text.startsWith('약 먹기')) {
          expect(labels, isNot(containsAll(['오전 8시', '오후 8시'])));
        }
      }
    }
  });

  test('잘 기억하지 못한 일정을 먼저 익힌다', () {
    final focus = QuizMaker.focusOf(today, const {'a': 1, 'b': 1, 'c': 0.2, 'd': 0.5});
    expect(focus.map((s) => s.sid), containsAll(['c', 'd']));
  });

  test('시각과 조사를 자연스럽게 읽는다', () {
    expect(sayTime('00:10'), '밤 12시 10분');
    expect(sayTime('12:00'), '낮 12시');
    expect(sayTime('20:30'), '오후 8시 30분');
    expect(josa('약', '은', '는'), '약은');
    expect(josa('두부', '을', '를'), '두부를');
    expect(dateKey(kst(DateTime.utc(2026, 12, 31, 15))), '2027-01-01');
  });
}
