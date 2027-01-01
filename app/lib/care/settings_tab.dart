import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/app/app_cubit.dart';
import 'package:mam/care/care_cubit.dart';
import 'package:mam/core/api.dart';
import 'package:mam/core/theme.dart';
import 'package:material_ui/material_ui.dart';

class SettingsTab extends StatefulWidget {
  const new({super.key});
  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  late final CareCubit _cubit = context.read<CareCubit>();
  late final _name = TextEditingController(text: _cubit.state.info!.momName);
  late int _level = _cubit.state.info!.level;
  String? _code;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _try(Future<void> Function() f, [String? ok]) async {
    try {
      await f();
      if (mounted && ok != null) toast(context, ok);
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message);
    }
  }

  /// 비밀번호 칸들을 묻고 입력값을 돌려준다.
  Future<List<String>?> _ask(
    String title,
    List<String> labels, {
    String? body,
    String yes = '확인',
    bool danger = false,
  }) => showDialog<List<String>>(
    context: context,
    builder: (_) => _AskDialog(title: title, labels: labels, body: body, yes: yes, danger: danger),
  );

  Future<void> _changePassword() async {
    final v = await _ask('비밀번호 바꾸기', ['지금 비밀번호', '새 비밀번호 (8자 이상)'], yes: '바꾸기');
    if (v != null) await _try(() => _cubit.changePassword(v[0], v[1]), '비밀번호를 바꿨어요. 다른 보호자 기기에서는 다시 로그인해 주세요.');
  }

  Future<void> _deleteAccount() async {
    final v = await _ask(
      '계정과 모든 자료를 지울까요?',
      ['비밀번호'],
      body: '일정, 기록, 사진이 모두 지워지고 되돌릴 수 없어요.',
      yes: '모두 지우기',
      danger: true,
    );
    if (v != null) await _try(() => _cubit.deleteAccount(v[0]));
  }

  Future<void> _disconnect() async {
    final ok = await confirm(
      context,
      title: '엄마 기기 연결을 끊을까요?',
      body: '엄마 기기에서 일정과 알림이 사라져요. 기록은 남아요.',
      yes: '연결 끊기',
      danger: true,
    );
    if (ok) await _try(_cubit.disconnect, '연결을 끊었어요.');
  }

  @override
  Widget build(BuildContext context) {
    final info = context.watch<CareCubit>().state.info!;
    return Centered(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          _Section('엄마 기기', [
            Text(
              info.devices == 0 ? '연결된 기기가 없어요.' : '기기 ${info.devices}대가 연결되어 있어요.',
              style: const TextStyle(fontSize: 17),
            ),
            const SizedBox(height: 12),
            if (_code != null) ...[
              Semantics(
                label: '연결번호 ${_code!.split('').join(' ')}',
                excludeSemantics: true,
                child: FittedBox(
                  child: Text(
                    '${_code!.substring(0, 3)} ${_code!.substring(3)}',
                    style: const TextStyle(
                      fontSize: 54,
                      letterSpacing: 4,
                      fontWeight: FontWeight.w800,
                      color: C.accent,
                    ),
                  ),
                ),
              ),
              const Text(
                '엄마 기기에서 "엄마가 써요"를 누르고 이 번호를 넣으세요. 10분 동안 한 번만 쓸 수 있어요.',
                style: TextStyle(fontSize: 16, height: 1.5),
              ),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: () => unawaited(
                _try(() async {
                  final c = await _cubit.pairCode();
                  if (mounted) setState(() => _code = c);
                }),
              ),
              child: Text(_code == null ? '연결번호 받기' : '새 번호 받기'),
            ),
            if (info.devices > 0)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: C.red),
                onPressed: () => unawaited(_disconnect()),
                child: const Text('모든 엄마 기기 연결 끊기'),
              ),
          ]),
          _Section('엄마 화면', [
            TextField(
              controller: _name,
              maxLength: 20,
              decoration: const InputDecoration(labelText: '부르는 이름'),
            ),
            const Text('놀이 난이도', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              showSelectedIcon: false,
              style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, 52))),
              segments: const [
                ButtonSegment(value: 1, label: Text('쉬움')),
                ButtonSegment(value: 2, label: Text('보통')),
                ButtonSegment(value: 3, label: Text('어려움')),
              ],
              selected: {_level},
              onSelectionChanged: (v) => setState(() => _level = v.first),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => unawaited(_try(() => _cubit.saveSettings(_name.text, _level), '저장했어요.')),
              child: const Text('저장'),
            ),
          ]),
          _Section('계정', [
            Text('아이디: ${info.login}', style: const TextStyle(fontSize: 17)),
            const SizedBox(height: 4),
            const Text('다른 가족도 같은 아이디로 로그인하면 함께 볼 수 있어요.', style: TextStyle(fontSize: 16, height: 1.5, color: C.soft)),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: () => unawaited(_changePassword()), child: const Text('비밀번호 바꾸기')),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => unawaited(context.read<AppCubit>().signOut(tellServer: true)),
              child: const Text('로그아웃'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: C.red),
              onPressed: () => unawaited(_deleteAccount()),
              child: const Text('계정과 모든 자료 지우기'),
            ),
          ]),
          TextButton(
            onPressed: () => showLicensePage(context: context, applicationName: '엄마의 하루'),
            child: const Text('오픈소스 라이선스'),
          ),
          SelectableText(
            '개인정보 처리방침: $apiUrl/privacy',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: C.soft),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const new(this.title, this.children);
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: C.line),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );
}

class _AskDialog extends StatefulWidget {
  const new({required this.title, required this.labels, required this.yes, required this.danger, this.body});
  final String title;
  final List<String> labels;
  final String? body;
  final String yes;
  final bool danger;
  @override
  State<_AskDialog> createState() => _AskDialogState();
}

class _AskDialogState extends State<_AskDialog> {
  late final List<TextEditingController> _fields = [for (final _ in widget.labels) TextEditingController()];

  @override
  void dispose() {
    for (final f in _fields) {
      f.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.body != null) Text(widget.body!, style: const TextStyle(fontSize: 17, height: 1.5)),
        for (final (i, l) in widget.labels.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: TextField(
              controller: _fields[i],
              obscureText: true,
              decoration: InputDecoration(labelText: l),
            ),
          ),
      ],
    ),
    actions: [
      OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('취소')),
      FilledButton(
        style: widget.danger ? FilledButton.styleFrom(backgroundColor: C.red) : null,
        onPressed: () => Navigator.pop(context, [for (final f in _fields) f.text]),
        child: Text(widget.yes),
      ),
    ],
  );
}
