import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/care/care_cubit.dart';
import 'package:mam/care/day_view.dart';
import 'package:mam/care/photos_tab.dart';
import 'package:mam/care/schedules_tab.dart';
import 'package:mam/care/settings_tab.dart';
import 'package:mam/core/theme.dart';
import 'package:mam/core/time.dart';
import 'package:material_ui/material_ui.dart';

class CareHome extends StatefulWidget {
  const new({super.key});
  @override
  State<CareHome> createState() => _CareHomeState();
}

class _CareHomeState extends State<CareHome> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final st = context.watch<CareCubit>().state;
    final info = st.info;
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (_tab) {
          0 => '${info?.momName ?? '엄마'}의 오늘',
          1 => '일정',
          2 => '추억 사진',
          3 => '지난 기록',
          _ => '설정',
        }),
      ),
      body: info == null
          ? Center(
              child: st.error == null
                  ? const CircularProgressIndicator()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(st.error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
                        const SizedBox(height: 16),
                        OutlinedButton(
                          onPressed: () => unawaited(context.read<CareCubit>().refresh()),
                          child: const Text('다시 불러오기'),
                        ),
                      ],
                    ),
            )
          : Column(
              children: [
                if (st.error != null)
                  Container(
                    width: double.infinity,
                    color: C.amberSoft,
                    padding: const EdgeInsets.all(12),
                    child: Text(st.error!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                Expanded(
                  child: switch (_tab) {
                    0 => _TodayTab(info: info, day: st.today!, onSettings: () => setState(() => _tab = 4)),
                    1 => const SchedulesTab(),
                    2 => const PhotosTab(),
                    3 => _HistoryTab(st),
                    _ => const SettingsTab(),
                  },
                ),
              ],
            ),
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: C.line)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.today), label: '오늘', tooltip: ''),
            NavigationDestination(icon: Icon(Icons.event_note), label: '일정', tooltip: ''),
            NavigationDestination(icon: Icon(Icons.photo_library), label: '사진', tooltip: ''),
            NavigationDestination(icon: Icon(Icons.history), label: '기록', tooltip: ''),
            NavigationDestination(icon: Icon(Icons.settings), label: '설정', tooltip: ''),
          ],
        ),
      ),
    );
  }
}

class _TodayTab extends StatelessWidget {
  const new({required this.info, required this.day, required this.onSettings});
  final CareInfo info;
  final DayReport day;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    final sync = info.lastSync;
    final stale = sync != null && clock().millisecondsSinceEpoch - sync > const Duration(hours: 24).inMilliseconds;
    return RefreshIndicator(
      onRefresh: context.read<CareCubit>().refresh,
      child: Centered(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            Text(sayDate(day.date), style: const TextStyle(fontSize: 18, color: C.soft)),
            if (info.devices == 0)
              _Banner(text: '아직 엄마 기기가 연결되지 않았어요.', action: '연결하러 가기', onTap: onSettings)
            else if (sync != null)
              stale
                  ? _Banner(
                      text:
                          '엄마 기기가 ${sayDate(dateKey(kst(fromMs(sync))))}부터 연결되지 않았어요. 기기가 켜져 있는지 확인해 주세요. 새로 넣은 일정은 엄마가 앱을 열어야 전달돼요.',
                    )
                  : Text('엄마 기기와 마지막 연결: ${sayMs(sync)}', style: const TextStyle(fontSize: 16, color: C.soft)),
            const SizedBox(height: 14),
            DayView(day, isToday: true),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const new({required this.text, this.action, this.onTap});
  final String text;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: C.amberSoft, borderRadius: BorderRadius.circular(14)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: const TextStyle(fontSize: 17, height: 1.5, fontWeight: FontWeight.w700)),
        if (action != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: FilledButton(onPressed: onTap, child: Text(action!)),
          ),
      ],
    ),
  );
}

class _HistoryTab extends StatelessWidget {
  const new(this.st);
  final CareState st;

  @override
  Widget build(BuildContext context) => Centered(
    child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        const Text('날짜를 누르면 몇 시에 무엇을 했는지 볼 수 있어요.', style: TextStyle(fontSize: 16, color: C.soft)),
        const SizedBox(height: 12),
        for (final d in st.week.reversed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TapCard(
              side: const BorderSide(color: C.line),
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DayPage(d.date))),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 12,
                            children: [
                              Text(sayDate(d.date), style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                              Text(
                                d.total == 0 ? '일정 없음' : '${d.total}개 중 ${d.done}개 했어요',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: d.total > 0 && d.done == d.total ? C.green : C.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right, color: C.soft),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('앱 사용 ${d.opens}번 · 놀이 ${d.games}번', style: const TextStyle(fontSize: 16, color: C.soft)),
                  ],
                ),
              ),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () async {
            final today = parseDate(dateKey(nowKst()));
            final d = await showDatePicker(
              context: context,
              initialDate: today,
              firstDate: DateTime.utc(2026),
              lastDate: today,
            );
            if (d != null && context.mounted) {
              await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DayPage(dateKey(d))));
            }
          },
          icon: const Icon(Icons.calendar_month),
          label: const Text('더 지난 날짜 보기'),
        ),
        const SizedBox(height: 28),
        const Heading('일정 기억하기 놀이 결과', size: 20),
        const SizedBox(height: 4),
        const WordText(
          '최근 7일 동안 한 번에 맞힌 횟수예요. 위에 있을수록 어려워하신 일정이에요.',
          style: TextStyle(fontSize: 16, height: 1.5, color: C.soft),
        ),
        const SizedBox(height: 10),
        if (st.memory.isEmpty) const Text('아직 놀이 기록이 없어요.', style: TextStyle(fontSize: 17)),
        for (final m in st.memory)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(m.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                ),
                Text('${m.total}번 중 ${m.ok}번', style: const TextStyle(fontSize: 18)),
              ],
            ),
          ),
      ],
    ),
  );
}
