import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/care/care_cubit.dart';
import 'package:mam/core/api.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/theme.dart';
import 'package:mam/core/time.dart';
import 'package:material_ui/material_ui.dart';

class SchedulesTab extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final list = context.watch<CareCubit>().state.info!.schedules;
    void open([Schedule? s]) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ScheduleFormPage(s)));
    return Centered(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          FilledButton.icon(onPressed: open, icon: const Icon(Icons.add), label: const Text('일정 넣기')),
          const SizedBox(height: 14),
          if (list.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                '엄마가 잊지 말아야 할 일을 넣어 주세요.\n약 먹기, 병원 가기부터 시작하면 좋아요.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, height: 1.6),
              ),
            ),
          for (final s in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: Colors.white,
                shape: cardShape,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: Icon(iconOf(s.icon), size: 34, color: C.primary),
                  title: Text(
                    '${sayTime(s.time)}  ${s.title}',
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: C.ink),
                  ),
                  subtitle: Text(
                    '${s.repeatLabel}${s.byMom ? ' · 엄마가 넣음' : ''}',
                    style: const TextStyle(fontSize: 16, color: C.soft),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => open(s),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ScheduleFormPage extends StatefulWidget {
  const new(this.old, {super.key});
  final Schedule? old;
  @override
  State<ScheduleFormPage> createState() => _ScheduleFormPageState();
}

class _ScheduleFormPageState extends State<ScheduleFormPage> {
  late final _title = TextEditingController(text: widget.old?.title ?? '약 먹기');
  late final _note = TextEditingController(text: widget.old?.note);
  late String _icon = widget.old?.icon ?? 'pill';
  late String _time = widget.old?.time ?? '08:00';
  late Repeat _repeat = widget.old?.repeat ?? Repeat.daily;
  late Set<int> _days = {...?widget.old?.days};
  late String _date = widget.old?.repeat == Repeat.once ? widget.old!.date : dateKey(nowKst());
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function(CareCubit) action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await action(context.read<CareCubit>());
      if (!mounted) return;
      if (message != null) toast(context, message);
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  void _save() => unawaited(
    _run((c) async {
      final later = await c.saveSchedule(widget.old?.sid, {
        'title': _title.text,
        'note': _note.text,
        'icon': _icon,
        'time': _time,
        'repeat': _repeat.name,
        'days': _days.toList(),
        'date': _date,
      });
      return later ? '오늘은 시간이 지나서 내일부터 시작해요.' : '저장했어요.';
    }),
  );

  Future<void> _remove() async {
    final ok = await confirm(context, title: '이 일정을 지울까요?', body: '지난 기록은 그대로 남아요.', yes: '지우기', danger: true);
    if (ok && mounted) {
      await _run((c) async {
        await c.removeSchedule(widget.old!.sid);
        return '일정을 지웠어요.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget head(String t) => Padding(padding: const EdgeInsets.only(top: 24, bottom: 8), child: Heading(t, size: 18));
    return Scaffold(
      appBar: AppBar(title: Text(widget.old == null ? '일정 넣기' : '일정 고치기')),
      body: Centered(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            head('그림'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final MapEntry(:key, :value) in scheduleIcons.entries)
                  ChoiceChip(
                    avatar: Icon(value.$1, size: 22, color: C.primary),
                    label: Text(value.$2, style: const TextStyle(fontSize: 16)),
                    selected: _icon == key,
                    showCheckmark: false,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                    onSelected: (_) => setState(() {
                      // 직접 쓴 이름은 건드리지 않고, 비어 있거나 기본 이름일 때만 바꾼다.
                      if (_title.text.isEmpty || scheduleIcons.values.any((v) => v.$2 == _title.text)) {
                        _title.text = key == 'etc' ? '' : value.$2;
                      }
                      _icon = key;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 28),
            TextField(
              controller: _title,
              maxLength: 40,
              style: const TextStyle(fontSize: 19),
              decoration: const InputDecoration(labelText: '할 일', hintText: '예: 혈압약 먹기'),
            ),
            head('몇 시'),
            OutlinedButton.icon(
              onPressed: () async {
                final t = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(hour: int.parse(_time.substring(0, 2)), minute: int.parse(_time.substring(3))),
                );
                if (t != null && mounted) {
                  setState(() => _time = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}');
                }
              },
              icon: const Icon(Icons.schedule),
              label: Text(sayTime(_time)),
            ),
            head('언제'),
            SegmentedButton<Repeat>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: Repeat.daily, label: Text('매일')),
                ButtonSegment(value: Repeat.weekly, label: Text('요일마다')),
                ButtonSegment(value: Repeat.once, label: Text('한 번만')),
              ],
              selected: {_repeat},
              onSelectionChanged: (v) => setState(() => _repeat = v.first),
            ),
            const SizedBox(height: 12),
            if (_repeat == Repeat.weekly)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final (i, d) in weekdays.indexed)
                    FilterChip(
                      label: Text(d, style: const TextStyle(fontSize: 17)),
                      tooltip: '$d요일',
                      showCheckmark: false,
                      selected: _days.contains(i),
                      padding: const EdgeInsets.all(8),
                      onSelected: (on) => setState(() => _days = on ? {..._days, i} : ({..._days}..remove(i))),
                    ),
                ],
              ),
            if (_repeat == Repeat.once)
              OutlinedButton.icon(
                onPressed: () async {
                  final today = parseDate(dateKey(nowKst()));
                  final d = await showDatePicker(
                    context: context,
                    initialDate: parseDate(_date),
                    firstDate: today,
                    lastDate: today.add(const Duration(days: 730)),
                  );
                  if (d != null && mounted) setState(() => _date = dateKey(d));
                },
                icon: const Icon(Icons.calendar_month),
                label: Text(sayDate(_date)),
              ),
            const SizedBox(height: 28),
            TextField(
              controller: _note,
              maxLength: 200,
              maxLines: 2,
              style: const TextStyle(fontSize: 18),
              decoration: const InputDecoration(
                labelText: '엄마에게 보여 줄 말 (없어도 돼요)',
                floatingLabelBehavior: FloatingLabelBehavior.always,
                hintText: '예: 식탁 위 하얀 약통, 물과 함께 드세요',
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: const TextStyle(fontSize: 17, color: C.danger, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            const SizedBox(height: 20),
            FilledButton(onPressed: _busy ? null : _save, child: const Text('저장')),
            if (widget.old != null)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: C.danger),
                onPressed: _busy ? null : () => unawaited(_remove()),
                child: const Text('일정 지우기'),
              ),
          ],
        ),
      ),
    );
  }
}
