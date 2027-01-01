import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/app/app_cubit.dart';
import 'package:mam/core/api.dart';
import 'package:mam/core/theme.dart';
import 'package:mam/core/time.dart';
import 'package:mam/mom/mom_cubit.dart';
import 'package:mam/mom/mom_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// 한 화면에 하나씩만 묻는다: 무엇을 → 몇 시에 → 언제 → 확인.
class AddPage extends StatefulWidget {
  const new({super.key});
  @override
  State<AddPage> createState() => _AddPageState();
}

enum _Step { what, write, half, hour, minute, day, check }

class _AddPageState extends State<AddPage> {
  final _text = TextEditingController();
  final _history = <_Step>[];
  _Step _step = _Step.what;
  String _icon = 'etc';
  String _title = '';
  bool _pm = false;
  int _hour = 9;
  int _min = 0;
  String _repeat = 'once';
  String _date = '';
  bool _saving = false;

  String get _time {
    final h = _hour % 12 + (_pm ? 12 : 0);
    return '${h.toString().padLeft(2, '0')}:${_min.toString().padLeft(2, '0')}';
  }

  String get _when => _repeat == 'daily' ? '매일' : sayDate(_date);

  String get _question => switch (_step) {
    _Step.what => '무슨 일인가요?',
    _Step.write => '무슨 일인지 써 주세요',
    _Step.half => '오전인가요, 오후인가요?',
    _Step.hour => '${_pm ? '오후' : '오전'} 몇 시인가요?',
    _Step.minute => '몇 분인가요?',
    _Step.day => '언제 하나요?',
    _Step.check => '이렇게 넣을까요?',
  };

  @override
  void initState() {
    super.initState();
    _say();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _say() => unawaited(
    context.read<AppCubit>().speaker.say(
      _step == _Step.check ? '$_when ${sayTime(_time)}, $_title. $_question' : _question,
    ),
  );

  void _to(_Step s) {
    setState(() {
      _history.add(_step);
      _step = s;
    });
    _say();
  }

  void _back() {
    FocusScope.of(context).unfocus();
    setState(() => _step = _history.removeLast());
  }

  Future<void> _pickDate() async {
    final today = parseDate(dateKey(nowKst()));
    final d = await showDatePicker(
      context: context,
      initialDate: today.add(const Duration(days: 2)),
      firstDate: today,
      lastDate: today.add(const Duration(days: 730)),
    );
    if (d == null || !mounted) return;
    _date = dateKey(d);
    _repeat = 'once';
    _to(_Step.check);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<MomCubit>().addSchedule({
        'title': _title,
        'icon': _icon,
        'note': '',
        'time': _time,
        'repeat': _repeat,
        'date': _date,
      });
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => PraisePage(title: '일정을 넣었어요', message: '$_when ${sayTime(_time)}\n$_title'),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _history.isEmpty,
    onPopInvokedWithResult: (popped, _) {
      if (!popped && _history.isNotEmpty) _back();
    },
    child: MomPage(
      speak: _question,
      bottom: _history.isEmpty ? null : BigButton('이전으로', icon: Icons.arrow_back, outlined: true, onTap: _back),
      child: ListView(
        key: ValueKey(_step),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          Text(_question, style: const TextStyle(fontSize: 34, height: 1.3, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          ..._body(),
        ],
      ),
    ),
  );

  List<Widget> _body() {
    Widget button(String label, VoidCallback onTap, {IconData? icon}) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: BigButton(label, icon: icon, outlined: true, onTap: onTap),
    );
    switch (_step) {
      case _Step.what:
        return [
          _Grid([
            for (final MapEntry(:key, :value) in scheduleIcons.entries)
              _Tile(
                value.$2,
                icon: value.$1,
                onTap: () {
                  _icon = key;
                  if (key == 'etc') return _to(_Step.write);
                  _title = value.$2;
                  _to(_Step.half);
                },
              ),
          ]),
        ];
      case _Step.write:
        return [
          TextField(
            controller: _text,
            autofocus: true,
            maxLength: 40,
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(labelText: '할 일'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          BigButton(
            '다음',
            onTap: _text.text.trim().isEmpty
                ? null
                : () {
                    FocusScope.of(context).unfocus();
                    _title = _text.text.trim();
                    _to(_Step.half);
                  },
          ),
        ];
      case _Step.half:
        return [
          for (final pm in [false, true])
            button(pm ? '오후 (낮 12시부터 밤)' : '오전 (아침)', () {
              _pm = pm;
              _to(_Step.hour);
            }, icon: pm ? Icons.nights_stay : Icons.wb_sunny),
        ];
      case _Step.hour:
        final hours = _pm ? [12, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11] : [5, 6, 7, 8, 9, 10, 11, 12, 1, 2, 3, 4];
        return [
          _Grid(columns: 3, [
            for (final h in hours)
              _Tile(
                !_pm && h == 12 ? '밤 12시' : '$h시',
                onTap: () {
                  _hour = h;
                  _to(_Step.minute);
                },
              ),
          ]),
        ];
      case _Step.minute:
        return [
          _Grid([
            for (final m in [0, 10, 20, 30, 40, 50])
              _Tile(
                m == 0 ? '$_hour시 정각' : '$_hour시 $m분',
                onTap: () {
                  _min = m;
                  _to(_Step.day);
                },
              ),
          ]),
        ];
      case _Step.day:
        final k = nowKst();
        final today = dateKey(k);
        void once(String d) {
          _repeat = 'once';
          _date = d;
          _to(_Step.check);
        }
        return [
          if (_time.compareTo(timeKey(k)) >= 0) button('오늘', () => once(today)),
          button('내일', () => once(addDays(today, 1))),
          button('매일', () {
            _repeat = 'daily';
            _to(_Step.check);
          }),
          button('다른 날', () => unawaited(_pickDate()), icon: Icons.calendar_month),
        ];
      case _Step.check:
        return [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: C.line),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: [
                Icon(iconOf(_icon), size: 84, color: C.accent),
                const SizedBox(height: 10),
                Text(
                  _title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800),
                ),
                Text(
                  '$_when\n${sayTime(_time)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 30, height: 1.4, fontWeight: FontWeight.w700, color: C.soft),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          BigButton(
            _saving ? '넣고 있어요' : '네, 넣을게요',
            icon: Icons.check,
            color: C.green,
            onTap: _saving ? null : () => unawaited(_save()),
          ),
        ];
    }
  }
}

class _Grid extends StatelessWidget {
  const new(this.children, {this.columns = 2});
  final List<Widget> children;
  final int columns;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) => Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [for (final c in children) SizedBox(width: (box.maxWidth - 10 * (columns - 1)) / columns, child: c)],
    ),
  );
}

class _Tile extends StatelessWidget {
  const new(this.label, {required this.onTap, this.icon});
  final String label;
  final IconData? icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 16),
      minimumSize: const Size(0, 84),
    ),
    onPressed: onTap,
    child: Column(
      children: [
        if (icon != null) Icon(icon, size: 46, color: C.accent),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
        ),
      ],
    ),
  );
}
