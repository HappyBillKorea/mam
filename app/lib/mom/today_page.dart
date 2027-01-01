import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/app/app_cubit.dart';
import 'package:mam/core/api.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/theme.dart';
import 'package:mam/core/time.dart';
import 'package:mam/mom/games_page.dart';
import 'package:mam/mom/mom_cubit.dart';
import 'package:mam/mom/mom_widgets.dart';
import 'package:material_ui/material_ui.dart';

class TodayPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final st = context.watch<MomCubit>().state;
    final list = st.today;
    final day = dateKey(nowKst());
    if (list.isEmpty) {
      return MomPage(
        speak: '오늘은 정해진 일이 없어요. 놀이를 해 볼까요?',
        bottom: BigButton(
          '놀이하러 가기',
          icon: Icons.extension,
          color: C.menuGames,
          onTap: () =>
              Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const GamesPage())),
        ),
        child: const EmptyNote(icon: Icons.event_available, text: '오늘은 정해진 일이 없어요.\n놀이를 해 볼까요?'),
      );
    }
    return MomPage(
      speak: '오늘 할 일이에요. ${list.map((s) => '${sayTime(s.time)}, ${s.title}').join('. ')}.',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Heading('오늘 할 일', size: 36),
          Text(
            sayDate(day),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500, color: C.soft),
          ),
          const SizedBox(height: 14),
          for (final s in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ScheduleCard(s, done: st.doneToday(s.sid), onTap: () => unawaited(go(context, DetailPage(s.sid)))),
            ),
        ],
      ),
    );
  }
}

class DetailPage extends StatefulWidget {
  const new(this.sid, {super.key});
  final String sid;
  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  @override
  void initState() {
    super.initState();
    final cubit = context.read<MomCubit>();
    final s = cubit.state.schedules.where((s) => s.sid == widget.sid).firstOrNull;
    if (s == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => cubit.log('seen', sid: s.sid));
    unawaited(context.read<AppCubit>().speaker.say(_sayOf(s)));
  }

  static String _sayOf(Schedule s) => '${sayTime(s.time)}, ${s.title}. ${s.note}';

  void _done(Schedule s) {
    context.read<MomCubit>().log('done', sid: s.sid);

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PraisePage(title: '잘하셨어요!', message: '${s.title}, 마쳤어요.'),
      ),
    );
  }

  Future<void> _undo(Schedule s) async {
    final ok = await confirm(context, title: '아직 안 하셨어요?', body: '했다는 표시를 지울게요.', yes: '네, 지워요');
    if (ok && mounted) context.read<MomCubit>().log('undo', sid: s.sid);
  }

  Future<void> _remove(Schedule s) async {
    if (!await confirm(context, title: '이 일정을 지울까요?', body: s.title, yes: '지우기', danger: true) || !mounted) return;
    try {
      await context.read<MomCubit>().removeSchedule(s.sid);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final st = context.watch<MomCubit>().state;
    final s = st.schedules.where((s) => s.sid == widget.sid).firstOrNull;
    if (s == null) {
      return const MomPage(
        child: Center(
          child: Text('지워진 일정이에요', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
        ),
      );
    }
    final done = st.doneToday(s.sid);
    final moment = momentOf(s);
    return MomPage(
      speak: _sayOf(s),
      bottom: done != null
          ? TextButton(
              style: TextButton.styleFrom(foregroundColor: C.soft, minimumSize: const Size(0, 60)),
              onPressed: () => unawaited(_undo(s)),
              child: const Text('잘못 눌렀어요', style: TextStyle(fontSize: 22)),
            )
          : switch (moment) {
              Moment.early => _Notice('아직 시간이 아니에요.\n${sayTime(s.time)}에 해요.', C.warnSoft),
              Moment.now => BigButton('했어요', icon: Icons.check, color: C.done, onTap: () => _done(s)),
              Moment.late => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _Notice('시간이 많이 지났어요.\n하기 전에 가족에게 물어보세요.', C.warnSoft),
                  const SizedBox(height: 10),
                  BigButton('아까 했어요', icon: Icons.check, outlined: true, onTap: () => _done(s)),
                ],
              ),
            },
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              ScheduleFace(s, done: done),
              if (s.byMom && done == null)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: C.soft, minimumSize: const Size(0, 60)),
                  onPressed: () => unawaited(_remove(s)),
                  child: const Text('이 일정 지우기', style: TextStyle(fontSize: 21)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ScheduleFace extends StatelessWidget {
  const new(this.s, {this.done, super.key});
  final Schedule s;
  final int? done;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Container(
        width: 150,
        height: 150,
        decoration: BoxDecoration(color: done != null ? C.doneSoft : Colors.white, shape: BoxShape.circle),
        child: Icon(
          done != null ? Icons.check_circle : iconOf(s.icon),
          size: 96,
          color: done != null ? C.done : C.accent,
        ),
      ),
      const SizedBox(height: 18),
      Text(
        sayTime(s.time),
        style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: C.soft),
      ),
      WordText(
        s.title,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 44, height: 1.25, fontWeight: FontWeight.w800),
      ),
      if (s.note.isNotEmpty) ...[
        const SizedBox(height: 10),
        WordText(
          s.note,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 26, height: 1.45, fontWeight: FontWeight.w500),
        ),
      ],
      if (done != null) ...[const SizedBox(height: 18), _Notice('${sayMs(done!)}에 이미 했어요.\n또 하지 않아도 돼요.', C.doneSoft)],
    ],
  );
}

class _Notice extends StatelessWidget {
  const new(this.text, this.color);
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 26, height: 1.4, fontWeight: FontWeight.w700),
    ),
  );
}

/// 시간이 되면 화면 전체로 알린다.
class AlarmPage extends StatefulWidget {
  const new({required this.sid, required this.alarm, super.key});
  final String sid;
  final String alarm;
  @override
  State<AlarmPage> createState() => _AlarmPageState();
}

class _AlarmPageState extends State<AlarmPage> {
  Timer? _repeat;
  int _said = 0;

  @override
  void initState() {
    super.initState();
    _say();
    _repeat = Timer.periodic(const Duration(seconds: 40), (t) {
      if (++_said >= 5) t.cancel();
      _say();
    });
  }

  void _say() {
    final s = context.read<MomCubit>().state.schedules.where((s) => s.sid == widget.sid).firstOrNull;
    if (s != null) unawaited(context.read<AppCubit>().speaker.say('${s.title} 할 시간이에요. ${s.note}'));
  }

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  void _answer(Schedule s, {required bool done}) {
    final cubit = context.read<MomCubit>()..log('seen', sid: s.sid);
    if (done) cubit.log('done', sid: s.sid);
    cubit.closeAlarm(later: !done);
    if (!done) return;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PraisePage(title: '잘하셨어요!', message: '${s.title}, 마쳤어요.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => BlocConsumer<MomCubit, MomState>(
    listenWhen: (a, b) => a.alarm == widget.alarm && b.alarm != widget.alarm,
    listener: (context, _) {
      final route = ModalRoute.of(context);
      if (route != null) Navigator.of(context).removeRoute(route);
    },
    builder: (context, st) {
      final s = st.schedules.where((s) => s.sid == widget.sid).firstOrNull;
      final done = s == null ? null : st.doneToday(s.sid);
      return PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: done == null ? C.accentSoft : C.doneSoft,
          body: SafeArea(
            child: Centered(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Text(
                      s == null
                          ? '지워진 일정이에요'
                          : done == null
                          ? '지금 할 시간이에요'
                          : '이미 마쳤어요',
                      style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800),
                    ),
                    Expanded(
                      child: Center(
                        child: s == null ? null : SingleChildScrollView(child: ScheduleFace(s, done: done)),
                      ),
                    ),
                    if (s == null || done != null)
                      BigButton('알겠어요', onTap: () => context.read<MomCubit>().closeAlarm())
                    else if (momentOf(s) == Moment.late) ...[
                      const _Notice('시간이 많이 지났어요.\n하기 전에 가족에게 물어보세요.', C.warnSoft),
                      const SizedBox(height: 12),
                      BigButton(
                        '알겠어요',
                        onTap: () {
                          context.read<MomCubit>()
                            ..log('seen', sid: s.sid)
                            ..closeAlarm();
                        },
                      ),
                    ] else ...[
                      BigButton('했어요', icon: Icons.check, color: C.done, onTap: () => _answer(s, done: true)),
                      const SizedBox(height: 12),
                      BigButton('조금 이따 할게요', outlined: true, onTap: () => _answer(s, done: false)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
