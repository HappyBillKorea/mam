import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mam/app/app_cubit.dart';
import 'package:mam/core/api.dart';
import 'package:mam/core/session.dart';
import 'package:mam/core/theme.dart';
import 'package:mam/core/time.dart';
import 'package:mam/mom/mom_widgets.dart';
import 'package:material_ui/material_ui.dart';

class StartPage extends StatelessWidget {
  const StartPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Centered(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: (box.maxHeight - 40).clamp(0, double.infinity)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.end,
                        spacing: 12,
                        children: [
                          Text(
                            '엄마의 하루',
                            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.8),
                          ),
                          Text('함께 챙기는 하루', style: TextStyle(fontSize: 15, color: C.soft)),
                        ],
                      ),
                      SizedBox(height: 16),
                      _Hero(),
                      SizedBox(height: 30),
                      Text(
                        '잊지 않게,',
                        style: TextStyle(fontSize: 34, height: 1.3, fontWeight: FontWeight.w800, letterSpacing: -1),
                      ),
                      Text(
                        '매일 함께해요.',
                        style: TextStyle(
                          fontSize: 34,
                          height: 1.3,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -1,
                          color: C.accent,
                        ),
                      ),
                      SizedBox(height: 14),
                      WordText(
                        '보호자가 먼저 시작하고, 거기서 받은 연결번호로 엄마 기기를 이어 주세요.',
                        style: TextStyle(fontSize: 18, height: 1.6, color: C.soft),
                      ),
                      SizedBox(height: 28),
                    ],
                  ),
                  Column(
                    children: [
                      BigButton('보호자가 써요', onTap: () => unawaited(go(context, const AccountPage()))),
                      const SizedBox(height: 12),
                      BigButton('엄마가 써요', outlined: true, onTap: () => unawaited(go(context, const PairPage()))),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// 오늘 날짜의 일력과 꽃. 이 앱이 하는 일을 한눈에 보여 준다.
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final k = nowKst();
    final w = weekdayOf(dateKey(k));
    return ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            height: 220,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFE9D3B6), Color(0xFFC79B70)],
                    ),
                  ),
                ),
                const Align(
                  alignment: Alignment.bottomCenter,
                  child: ColoredBox(
                    color: Color(0xFF8A5D3B),
                    child: SizedBox(height: 46, width: double.infinity),
                  ),
                ),
                const Positioned(left: 22, bottom: 30, child: Icon(Icons.local_florist, size: 92, color: C.red)),
                const Positioned(right: 22, bottom: 30, child: Icon(Icons.local_cafe, size: 66, color: C.ground)),
                Align(
                  alignment: const Alignment(0.12, 0.2),
                  child: Container(
                    width: 128,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: const [BoxShadow(color: Color(0x4024201C), blurRadius: 16, offset: Offset(0, 6))],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: double.infinity,
                          color: C.ink,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            '${k.month}월',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '${k.day}',
                          style: const TextStyle(
                            fontSize: 72,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -3,
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Text(
                            '${weekdays[w]}요일',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.accent),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
            autofillHints: const [AutofillHints.oneTimeCode],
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
