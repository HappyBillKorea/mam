import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/app/app_cubit.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/quiz.dart';
import 'package:mam/core/theme.dart';
import 'package:mam/core/time.dart';
import 'package:mam/mom/mom_cubit.dart';
import 'package:mam/mom/mom_widgets.dart';
import 'package:mam/mom/today_page.dart';
import 'package:material_ui/material_ui.dart';

class GamesPage extends StatelessWidget {
  const new({super.key});

  static const Map<Game, (IconData, Color)> _look = {
    Game.schedule: (Icons.event_available, C.ink),
    Game.date: (Icons.calendar_today, C.red),
    Game.money: (Icons.payments, C.green),
    Game.math: (Icons.calculate, C.plum),
  };

  @override
  Widget build(BuildContext context) => MomPage(
    speak: '무슨 놀이를 할까요?',
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const Text('무슨 놀이를 할까요?', style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        for (final g in Game.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: BigButton(
              g.label,
              icon: _look[g]!.$1,
              color: _look[g]!.$2,
              onTap: () => unawaited(go(context, PlayPage(g))),
            ),
          ),
      ],
    ),
  );
}

class PlayPage extends StatefulWidget {
  const new(this.game, {super.key});
  final Game game;
  @override
  State<PlayPage> createState() => _PlayPageState();
}

class _PlayPageState extends State<PlayPage> {
  late final MomCubit _cubit = context.read<MomCubit>();
  late final List<Question> _questions;
  late final List<Schedule> _learn;
  final DateTime _started = clock();
  final _items = <Json>[];
  final _out = <int>{};
  int _learned = 0;
  int _i = 0;
  int _correct = 0;
  int _answered = 0;
  bool _solved = false;
  bool _logged = false;

  bool get _learning => _learned < _learn.length;

  @override
  void initState() {
    super.initState();
    final st = _cubit.state;
    _learn = widget.game == Game.schedule ? QuizMaker.focusOf(st.today, st.memory) : const [];
    _questions = QuizMaker(st.level).make(widget.game, today: st.today, memory: st.memory);
    _say();
  }

  String get _speech {
    if (_questions.isEmpty) return '오늘은 정해진 일이 없어요.';
    if (_learning) return '함께 기억해 봐요. ${sayTime(_learn[_learned].time)}, ${_learn[_learned].title}.';
    final q = _questions[_i];
    return _solved ? '맞았어요. ${q.answer}.' : q.text;
  }

  void _say([String? text]) => unawaited(context.read<AppCubit>().speaker.say(text ?? _speech));

  void _choose(int i) {
    final q = _questions[_i];
    if (_solved || _out.contains(i)) return;
    if (!q.choices[i].ok) {
      setState(() => _out.add(i));
      _say('괜찮아요. 다시 골라 보세요.');
      return;
    }
    final first = _out.isEmpty;
    setState(() {
      _solved = true;
      _answered++;
      if (first) _correct++;
      if (q.sid != null) _items.add({'sid': q.sid, 'ok': first});
    });
    _say();
  }

  void _next() {
    if (_i + 1 < _questions.length) {
      setState(() {
        _i++;
        _solved = false;
        _out.clear();
      });
      _say();
      return;
    }
    _log(finished: true);

    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PraisePage(title: '참 잘하셨어요!', message: '${widget.game.label}, 끝까지 했어요.'),
      ),
    );
  }

  void _log({required bool finished}) {
    if (_logged || _answered == 0) return;
    _logged = true;
    _cubit.log(
      'game',
      data: {
        'game': widget.game.name,
        'total': _answered,
        'correct': _correct,
        'seconds': clock().difference(_started).inSeconds,
        'finished': finished,
        'items': _items,
      },
    );
  }

  @override
  void dispose() {
    if (!_logged && _answered > 0) {
      unawaited(Future.microtask(() => _cubit.isClosed ? null : _log(finished: false)));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_questions.isEmpty) {
      return MomPage(
        bottom: BigButton('다른 놀이 하기', onTap: () => Navigator.of(context).pop()),
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Text(
              '오늘은 정해진 일이 없어요',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      );
    }
    if (_learning) {
      return MomPage(
        speak: _speech,
        bottom: BigButton(
          '기억했어요',
          onTap: () {
            setState(() => _learned++);
            _say();
          },
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Text(
                  '함께 기억해 봐요',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: C.accent),
                ),
                const SizedBox(height: 18),
                ScheduleFace(_learn[_learned]),
              ],
            ),
          ),
        ),
      );
    }
    final q = _questions[_i];
    return MomPage(
      speak: _speech,
      bottom: _solved ? BigButton('다음', icon: Icons.arrow_forward, onTap: _next) : null,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          _Progress(_i + (_solved ? 1 : 0), _questions.length),
          const SizedBox(height: 14),
          WordText(q.text, style: const TextStyle(fontSize: 34, height: 1.35, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          if (q.money.isNotEmpty) Money(q.money),
          if (q.dots.isNotEmpty) _Dots(q.dots),
          SizedBox(
            height: 48,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                liveRegion: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _solved
                        ? '맞았어요! ${q.answer}'
                        : _out.isNotEmpty
                        ? '괜찮아요. 다시 골라 보세요.'
                        : '',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: _solved ? C.green : C.amber),
                  ),
                ),
              ),
            ),
          ),
          for (final (i, c) in q.choices.indexed)
            if (!_solved || c.ok)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 250),
                  opacity: _out.contains(i) ? 0.3 : 1,
                  child: BigButton(
                    c.label,
                    icon: _solved
                        ? Icons.check_circle
                        : c.icon == null
                        ? null
                        : iconOf(c.icon),
                    color: C.green,
                    outlined: !_solved,
                    onTap: _solved || _out.contains(i) ? null : () => _choose(i),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const new(this.done, this.total);
  final int done;
  final int total;
  @override
  Widget build(BuildContext context) => Semantics(
    label: '$total문제 가운데 $done문제를 풀었어요',
    child: ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 0; i < total; i++)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(Icons.local_florist, size: 36, color: i < done ? C.red : const Color(0xFFD3CABB)),
            ),
        ],
      ),
    ),
  );
}

class _Dots extends StatelessWidget {
  const new(this.groups);
  final List<int> groups;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, n) in groups.indexed) ...[
          if (i > 0)
            const Padding(padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: Icon(Icons.add, size: 32)),
          Flexible(
            flex: n < 3 ? 3 : n,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: C.line),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var k = 0; k < n; k++)
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: i == 0 ? C.red : const Color(0xFFC98A3C),
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// 색으로 알아보는 지폐와 동전 그림. 실제 도안은 쓰지 않는다.
class Money extends StatelessWidget {
  const new(this.items, {super.key});
  final List<int> items;

  static const _notes = {1000: Color(0xFF3F6FA8), 5000: Color(0xFFB0562F), 10000: Color(0xFF2F7F52)};

  @override
  Widget build(BuildContext context) => Semantics(
    label: items.map(won).join(', '),
    child: ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          final w = ((box.maxWidth - 10) / 2).clamp(0.0, 240.0);
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final n in items)
                if (_notes[n] case final Color color)
                  Container(
                    width: w,
                    height: w * 0.46,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white, width: 4),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      won(n),
                      style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  )
                else
                  Container(
                    width: n == 500 ? 92 : 80,
                    height: n == 500 ? 92 : 80,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD3D9DD),
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFF7A8893), width: 3),
                    ),
                    alignment: Alignment.center,
                    child: Text('$n', style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800)),
                  ),
            ],
          );
        },
      ),
    ),
  );
}
