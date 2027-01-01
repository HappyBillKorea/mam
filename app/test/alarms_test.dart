import 'package:flutter_test/flutter_test.dart';
import 'package:mam/core/alarms.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/time.dart';

import 'quiz_test.dart' show item;

void main() {
  setUp(() => clock = () => instantOf('2027-01-04', '07:30'));
  tearDown(() => clock = DateTime.now);

  test('오늘 이미 마친 일정은 알리지 않고 다음 날부터 알린다', () {
    final s = item('a', '약 먹기', '08:00');
    final done = Event(id: 'e1', type: 'done', sid: 'a', at: instantOf('2027-01-04', '07:20').millisecondsSinceEpoch);
    expect(planAlarms([s], const []).first.at, instantOf('2027-01-04', '08:00'));
    expect(planAlarms([s], [done]).first.at, instantOf('2027-01-05', '08:00'));
  });

  test('오늘과 내일은 15분 뒤 한 번 더 알린다', () {
    final plan = planAlarms([item('a', '약 먹기', '08:00')], const []);
    expect(plan[1].at, instantOf('2027-01-04', '08:15'));
    expect(plan.where((p) => p.at == instantOf('2027-01-06', '08:15')), isEmpty);
  });

  test('아이폰 한도를 넘지 않고 가까운 것부터 예약한다', () {
    final many = [for (var i = 0; i < 20; i++) item('s$i', '일 $i', '${(i + 1).toString().padLeft(2, '0')}:00')];
    final plan = planAlarms(many, const []);
    expect(plan, hasLength(60));
    for (var i = 1; i < plan.length; i++) {
      expect(plan[i].at.isBefore(plan[i - 1].at), isFalse);
    }
  });
}
