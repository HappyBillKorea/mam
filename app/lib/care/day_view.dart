import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/care/care_cubit.dart';
import 'package:mam/core/api.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/quiz.dart';
import 'package:mam/core/theme.dart';
import 'package:mam/core/time.dart';
import 'package:material_ui/material_ui.dart';

class DayPage extends StatefulWidget {
  const new(this.date, {super.key});
  final String date;
  @override
  State<DayPage> createState() => _DayPageState();
}

class _DayPageState extends State<DayPage> {
  late final Future<DayReport> _day = context.read<CareCubit>().day(widget.date);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(sayDate(widget.date))),
    body: FutureBuilder(
      future: _day,
      builder: (context, snap) {
        if (snap.hasError) {
          final e = snap.error;
          return Center(
            child: Text(e is ApiException ? e.message : '불러오지 못했어요.', style: const TextStyle(fontSize: 18)),
          );
        }
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        return Centered(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [DayView(snap.data!, isToday: widget.date == dateKey(nowKst()))],
          ),
        );
      },
    ),
  );
}

/// 하루 동안 무엇을 몇 시에 몇 번 했는지.
class DayView extends StatelessWidget {
  const new(this.day, {required this.isToday, super.key});
  final DayReport day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final done = day.items.where((i) => i.doneAt != null).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: C.accentSoft, borderRadius: BorderRadius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                day.items.isEmpty ? '정해진 일정이 없어요' : '일정 ${day.items.length}개 중 $done개 했어요',
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: C.ink),
              ),
              if (day.items.isNotEmpty && day.items.length <= 20)
                ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 10, bottom: 6),
                    child: Row(
                      children: [
                        for (var i = 0; i < day.items.length; i++)
                          Expanded(
                            child: Container(
                              height: 10,
                              margin: EdgeInsets.only(left: i == 0 ? 0 : 4),
                              decoration: BoxDecoration(
                                color: i < done ? C.done : Colors.white,
                                border: Border.all(color: i < done ? C.done : C.outline),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                '앱 사용 ${day.count('open')}번 · 놀이 ${day.count('game')}번 · 사진 보기 ${day.count('photo')}번',
                style: const TextStyle(fontSize: 17, color: C.soft),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        for (final i in day.items) _Item(i, isToday: isToday),
        const SizedBox(height: 18),
        const Heading('시간별 기록', size: 20),
        const SizedBox(height: 8),
        if (day.events.isEmpty) const Text('아직 기록이 없어요.', style: TextStyle(fontSize: 17, color: C.soft)),
        for (final e in day.events.reversed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 128,
                  child: Text(sayMs(e.at), style: const TextStyle(fontSize: 17, color: C.soft)),
                ),
                Expanded(
                  child: WordText(
                    describe(e),
                    style: const TextStyle(fontSize: 17, height: 1.35, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  static String describe(Event e) {
    switch (e.type) {
      case 'open':
        return '앱을 열었어요';
      case 'seen':
        return '${e.title} 일정을 확인했어요';
      case 'done':
        return '${e.title} 했어요';
      case 'undo':
        return '${e.title} 표시를 취소했어요';
      case 'photo':
        return '사진 ${e.data['count']}장을 봤어요';
      case 'game':
        final name = Game.values.where((g) => g.name == e.data['game']).firstOrNull?.label ?? '놀이';
        final left = e.data['finished'] == true ? '' : ' (중간에 나감)';
        return '$name: ${e.data['total']}문제 중 ${e.data['correct']}문제를 한 번에 맞혔어요$left';
      default:
        return e.type;
    }
  }
}

class _Item extends StatelessWidget {
  const new(this.i, {required this.isToday});
  final DayItem i;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final s = i.schedule;
    final late = !isToday || minutesOf(timeKey(nowKst())) - minutesOf(s.time) > 30;
    final (String label, Color color, IconData mark) = i.doneAt != null
        ? ('${sayMs(i.doneAt!)}에 했어요', C.done, Icons.check_circle)
        : late
        ? ('안 했어요', C.danger, Icons.cancel)
        : ('아직이에요', C.soft, Icons.schedule);
    final seen = i.seenAt == null
        ? '확인 안 함'
        : '${sayMs(i.seenAt!)}에 확인${i.seenCount > 1 ? ', 모두 ${i.seenCount}번' : ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: C.line),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(iconOf(s.icon), size: 34, color: C.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                WordText(
                  '${sayTime(s.time)}  ${s.title}',
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(mark, size: 20, color: color),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        label,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: color),
                      ),
                    ),
                  ],
                ),
                Text(seen, style: const TextStyle(fontSize: 16, color: C.soft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
