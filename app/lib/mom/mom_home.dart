import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/app/app_cubit.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/theme.dart';
import 'package:mam/core/time.dart';
import 'package:mam/mom/add_page.dart';
import 'package:mam/mom/games_page.dart';
import 'package:mam/mom/mom_cubit.dart';
import 'package:mam/mom/mom_widgets.dart';
import 'package:mam/mom/photos_page.dart';
import 'package:mam/mom/today_page.dart';
import 'package:material_ui/material_ui.dart';

class MomHome extends StatelessWidget {
  const new({super.key});

  /// 지금 챙길 일정. 두 시간 넘게 지난 것은 다시 권하지 않는다. (약을 겹쳐 먹을 수 있어서)
  static Schedule? nextOf(MomState st) {
    final left = st.today.where((s) => st.doneToday(s.sid) == null && momentOf(s) != Moment.late);
    return left.isEmpty ? null : left.first;
  }

  @override
  Widget build(BuildContext context) => BlocListener<MomCubit, MomState>(
    listenWhen: (a, b) => a.alarm != b.alarm && b.alarm != null,
    listener: (context, st) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => AlarmPage(sid: st.alarm!.split('|').last, alarm: st.alarm!),
      ),
    ),
    child: Scaffold(
      body: SafeArea(
        child: BlocBuilder<MomCubit, MomState>(
          builder: (context, st) {
            if (!st.loaded) return const _Waiting();
            final next = nextOf(st);
            final missed = st.today.any((s) => st.doneToday(s.sid) == null && momentOf(s) == Moment.late);
            return Centered(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  _Calendar(st.momName),
                  const SizedBox(height: 14),
                  if (next != null)
                    ScheduleCard(
                      next,
                      label: momentOf(next) == Moment.now ? '지금 할 일' : '다음에 할 일',
                      onTap: () => unawaited(go(context, DetailPage(next.sid))),
                    )
                  else
                    _Calm(
                      st.today.isEmpty
                          ? '오늘은 정해진 일이 없어요'
                          : missed
                          ? '지난 일은 가족에게 물어보세요'
                          : '오늘 할 일을 다 했어요',
                    ),
                  const SizedBox(height: 14),
                  const _Menu(
                    items: [
                      ('오늘 할 일', Icons.checklist, C.blue, TodayPage()),
                      ('놀이하기', Icons.extension, C.green, GamesPage()),
                      ('사진 보기', Icons.photo_library, C.plum, PhotosPage()),
                      ('일정 넣기', Icons.edit_calendar, C.amber, AddPage()),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (st.flowers > 0) ...[
                    Text(
                      '오늘 핀 꽃 ${st.flowers}송이',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: C.green),
                    ),
                    Flowers(st.flowers, size: 40),
                  ],
                  const _VoiceToggle(),
                ],
              ),
            );
          },
        ),
      ),
    ),
  );
}

class _Waiting extends StatelessWidget {
  const new();
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('불러오고 있어요', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
        const SizedBox(height: 20),
        OutlinedButton(onPressed: () => unawaited(context.read<MomCubit>().refresh()), child: const Text('다시 불러오기')),
      ],
    ),
  );
}

/// 한 장씩 뜯는 일력. 토요일은 파랑, 일요일은 빨강으로 찍는 관습을 따른다.
class _Calendar extends StatelessWidget {
  const new(this.name);
  final String name;

  @override
  Widget build(BuildContext context) {
    final k = nowKst();
    final day = dateKey(k);
    final w = weekdayOf(day);
    final color = switch (w) {
      0 => C.red,
      6 => C.blue,
      _ => C.ink,
    };
    final time = sayTime(timeKey(k));
    return Semantics(
      label: '$name, 안녕하세요. 오늘은 ${k.year}년 ${sayDate(day)}, 지금은 $time.',
      button: true,
      onTap: () => _say(context, day, time),
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        elevation: 2,
        child: InkWell(
          onTap: () => _say(context, day, time),
          child: Column(
            children: [
              Container(
                color: C.red,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$name, 안녕하세요',
                        style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const Icon(Icons.volume_up, color: Colors.white, size: 30),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${k.day}',
                          style: TextStyle(
                            fontSize: 132,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -6,
                            color: color,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${k.year}년 ${k.month}월',
                            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
                          ),
                          Text(
                            '${weekdays[w]}요일',
                            style: TextStyle(fontSize: 40, height: 1.2, fontWeight: FontWeight.w800, color: color),
                          ),
                          FittedBox(
                            child: Text(
                              time,
                              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: C.soft),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _say(BuildContext context, String day, String time) =>
      unawaited(context.read<AppCubit>().speaker.say('오늘은 ${sayDate(day)}이에요. 지금은 $time.', force: true));
}

class _Calm extends StatelessWidget {
  const new(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(color: C.greenSoft, borderRadius: BorderRadius.circular(18)),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 26, height: 1.35, fontWeight: FontWeight.w700),
    ),
  );
}

class _Menu extends StatelessWidget {
  const new({required this.items});
  final List<(String, IconData, Color, Widget)> items;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        for (final (label, icon, color, page) in items)
          SizedBox(
            width: (box.maxWidth - 12) / 2,
            child: Semantics(
              button: true,
              child: Material(
                color: color,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => unawaited(go(context, page)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 6),
                    child: Column(
                      children: [
                        Icon(icon, size: 52, color: Colors.white),
                        const SizedBox(height: 8),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            label,
                            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _VoiceToggle extends StatefulWidget {
  const new();
  @override
  State<_VoiceToggle> createState() => _VoiceToggleState();
}

class _VoiceToggleState extends State<_VoiceToggle> {
  @override
  Widget build(BuildContext context) {
    final speaker = context.read<AppCubit>().speaker;
    return Center(
      child: TextButton.icon(
        style: TextButton.styleFrom(foregroundColor: C.soft, minimumSize: const Size(0, 60)),
        onPressed: () async {
          await speaker.toggle();
          if (mounted) setState(() {});
        },
        icon: Icon(speaker.on ? Icons.volume_up : Icons.volume_off, size: 28),
        label: Text(speaker.on ? '말소리 켜짐' : '말소리 꺼짐', style: const TextStyle(fontSize: 20)),
      ),
    );
  }
}
