import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/app/app_cubit.dart';
import 'package:mam/core/api.dart';
import 'package:mam/core/session.dart';
import 'package:mam/core/theme.dart';
import 'package:mam/mom/mom_widgets.dart';
import 'package:material_ui/material_ui.dart';

class StartPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Centered(
        width: 520,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.local_florist, size: 72, color: C.red),
                const SizedBox(height: 10),
                const Text(
                  '엄마의 하루',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 42, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  '이 기기는 누가 쓰나요?',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 36),
                BigButton(
                  '보호자가 써요',
                  icon: Icons.family_restroom,
                  onTap: () => unawaited(go(context, const AccountPage())),
                ),
                const SizedBox(height: 14),
                BigButton(
                  '엄마가 써요',
                  icon: Icons.local_florist,
                  color: C.green,
                  onTap: () => unawaited(go(context, const PairPage())),
                ),
                const SizedBox(height: 20),
                const Text(
                  '보호자 기기에서 먼저 시작하세요.\n거기서 받은 연결번호로 엄마 기기를 이어요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17, height: 1.6, color: C.soft),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class AccountPage extends StatefulWidget {
  const new({super.key});
  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> {
  final _login = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController(text: '엄마');
  bool _isNew = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _login.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final app = context.read<AppCubit>();
    try {
      final j = await app.api.post(_isNew ? '/api/care/signup' : '/api/care/login', {
        'login': _login.text,
        'password': _password.text,
        if (_isNew) 'momName': _name.text,
      });
      TextInput.finishAutofillContext();
      await app.signIn(Role.care, j['token'] as String);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_isNew ? '보호자 계정 만들기' : '보호자 로그인')),
    body: Centered(
      width: 520,
      child: AutofillGroup(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (_isNew) ...[
              TextField(
                controller: _name,
                maxLength: 20,
                decoration: const InputDecoration(labelText: '어떻게 부를까요?', helperText: '엄마 화면에 "엄마, 안녕하세요"로 나와요'),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _login,
              autocorrect: false,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.username],
              decoration: InputDecoration(labelText: '아이디', helperText: _isNew ? '영문과 숫자로 4자 이상' : null),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _password,
              obscureText: true,
              autofillHints: [if (_isNew) AutofillHints.newPassword else AutofillHints.password],
              decoration: InputDecoration(
                labelText: '비밀번호',
                helperText: _isNew ? '8자 이상. 잊으면 찾을 수 없으니 꼭 적어 두세요' : null,
              ),
              onSubmitted: (_) => unawaited(_submit()),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _error!,
                    style: const TextStyle(fontSize: 17, color: C.red, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _busy ? null : () => unawaited(_submit()), child: Text(_isNew ? '계정 만들기' : '로그인')),
            TextButton(
              onPressed: () => setState(() {
                _isNew = !_isNew;
                _error = null;
              }),
              child: Text(_isNew ? '이미 계정이 있어요' : '처음이에요. 계정 만들기'),
            ),
          ],
        ),
      ),
    ),
  );
}

class PairPage extends StatefulWidget {
  const new({super.key});
  @override
  State<PairPage> createState() => _PairPageState();
}

class _PairPageState extends State<PairPage> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final app = context.read<AppCubit>();
    try {
      final j = await app.api.post('/api/mom/pair', {'code': _code.text});
      await app.signIn(Role.mom, j['token'] as String);
      await app.alarms.askPermission();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('엄마 기기 연결')),
    body: Centered(
      width: 520,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            '보호자 앱의 설정에서 "연결번호 받기"를 누르고, 나온 숫자 6개를 넣어 주세요.',
            style: TextStyle(fontSize: 20, height: 1.5, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _code,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 42, letterSpacing: 10, fontWeight: FontWeight.w800),
            decoration: const InputDecoration(labelText: '연결번호'),
            onChanged: (_) => setState(() {}),
          ),
          if (_error != null)
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: const TextStyle(fontSize: 18, height: 1.4, color: C.red, fontWeight: FontWeight.w700),
              ),
            ),
          const SizedBox(height: 16),
          BigButton('연결하기', color: C.green, onTap: _busy || _code.text.length != 6 ? null : () => unawaited(_submit())),
          const SizedBox(height: 20),
          const Text(
            '연결하면 알림을 켤지 물어봐요. 일정 시간에 소리로 알려 드리려면 꼭 허용해 주세요.',
            style: TextStyle(fontSize: 17, height: 1.5, color: C.soft),
          ),
        ],
      ),
    ),
  );
}
