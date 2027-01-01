import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mam/app/app.dart';
import 'package:mam/core/alarms.dart';
import 'package:mam/core/api.dart';
import 'package:mam/core/models.dart';
import 'package:mam/core/session.dart';
import 'package:mam/core/speaker.dart';
import 'package:mam/core/time.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Json _schedule(String sid, String title, String time) => {
  'sid': sid, 'title': title, 'icon': 'pill', 'note': '식탁 위 하얀 약통에서 꺼내 물과 함께 드세요', //
  'time': time, 'repeat': 'daily', 'days': <int>[], 'date': '', 'createdBy': 'mom', 'validFrom': '2026-01-01',
};

Future<http.Response> _server(http.Request r) async {
  final list = [
    _schedule('a', '아침 혈압약과 당뇨약 먹기', '08:30'),
    _schedule('b', '주간보호센터 가기', '12:50'),
    _schedule('c', '산책', '19:00'),
  ];
  final at = instantOf('2027-01-06', '12:10').millisecondsSinceEpoch;
  final events = [
    {'id': 'e1', 'type': 'done', 'sid': 'a', 'title': '아침 혈압약과 당뇨약 먹기', 'at': at, 'data': <String, Object>{}},
    {
      'id': 'e2', 'type': 'game', 'sid': null, 'title': '', 'at': at, //
      'data': {'game': 'money', 'total': 5, 'correct': 3, 'finished': true, 'items': <Json>[]},
    },
  ];
  final body = switch (r.url.path) {
    '/api/mom/state' => {
      'momName': '우리 엄마 김순자',
      'level': 2,
      'schedules': list,
      'events': events,
      'photos': <Json>[],
      'memory': <String, Json>{}, //
    },
    '/api/care/state' => {
      'login': 'daughter@example.com', 'momName': '우리 엄마 김순자', 'level': 1, 'devices': 1, 'lastSync': at, //
      'schedules': list, 'photos': <Json>[],
    },
    '/api/care/day' => {
      'date': '2027-01-06',
      'items': [
        for (final s in list) {...s, 'doneAt': s['sid'] == 'a' ? at : null, 'seenAt': at, 'seenCount': 12},
      ],
      'events': events,
    },
    '/api/care/week' => {
      'days': [
        for (var i = 0; i < 7; i++)
          {'date': addDays('2026-12-31', i), 'total': 12, 'done': 10, 'opens': 11, 'games': 12},
      ],
      'memory': [
        {'title': '아침 혈압약과 당뇨약 먹기', 'ok': 11, 'total': 14},
      ],
    },
    '/api/care/pair' => {'code': '123456'},
    _ => <String, Object>{},
  };
  return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
}

Future<void> _start(WidgetTester tester, Role? role, Size size, double scale) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  clock = () => instantOf('2027-01-06', '12:20');
  SharedPreferences.setMockInitialValues({'voice': false});
  FlutterSecureStorage.setMockInitialValues({'token': 't'});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    App(
      cubit: AppCubit(
        store: SessionStore(prefs),
        api: Api(client: MockClient(_server), token: 't', baseUrl: 'http://x'),
        speaker: Speaker(prefs),
        alarms: Alarms(),
        role: role,
      ),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 1100));
}

Future<void> _tap(WidgetTester tester, String text) async {
  final f = _text(text);
  if (f.evaluate().isEmpty) await tester.scrollUntilVisible(f, 120, scrollable: find.byType(Scrollable).first);
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await _settle(tester);
}

/// 화면을 끝까지 내려 보이지 않던 부분도 그려 본다.
Future<void> _scroll(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -350), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 200));
  }
  await _settle(tester);
}

String _plain(Widget w) => w is Text ? (w.data ?? '').replaceAll('\u2060', '') : '';
Finder _text(String t) => find.byWidgetPredicate((w) => w is Text && _plain(w) == t, description: t);

void main() {
  setUpAll(() async {
    final loader = FontLoader('Pretendard');
    for (final w in ['Medium', 'Bold', 'ExtraBold']) {
      loader.addFont(File('assets/fonts/Pretendard-$w.otf').readAsBytes().then(ByteData.sublistView));
    }
    await loader.load();
  });
  tearDown(() => clock = DateTime.now);

  // 넘치는 글자나 단추가 있으면 Flutter가 오류를 내어 시험이 실패한다.
  for (final (name, size, scale) in [
    ('작은 휴대폰, 글자 2배', const Size(320, 640), 2.0),
    ('휴대폰, 글자 1.3배', const Size(360, 740), 1.3),
    ('휴대폰', const Size(390, 844), 1.0),
    ('태블릿 가로', const Size(1180, 820), 1.0),
  ]) {
    testWidgets('엄마 화면이 넘치지 않는다: $name', (tester) async {
      await _start(tester, Role.mom, size, scale);
      await _tap(tester, '오늘 할 일');
      await _tap(tester, '주간보호센터 가기');
      await _tap(tester, '처음으로');
      await _tap(tester, '놀이하기');
      await _tap(tester, '일정 기억하기');
      await _tap(tester, '처음으로');
      for (final g in ['돈 계산', '더하기 빼기', '오늘은 며칠?']) {
        await _tap(tester, '놀이하기');
        await _tap(tester, g);
        await _scroll(tester);
        await _tap(tester, '처음으로');
      }
      await _tap(tester, '사진 보기');
      await _tap(tester, '처음으로');
      await _tap(tester, '일정 넣기');
      await _tap(tester, '가족 만나기');
      await _tap(tester, '오후 (낮 12시부터 밤)');
      await _tap(tester, '4시');
      await _tap(tester, '4시 30분');
      await _tap(tester, '내일');
      await _tap(tester, '처음으로');
      clock = () => instantOf('2027-01-06', '12:50');
      await tester.pump(const Duration(seconds: 10));
      await _settle(tester);
      expect(_text('지금 할 시간이에요'), findsOneWidget);
      await _tap(tester, '했어요');
      expect(_text('잘하셨어요!'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('보호자 화면이 넘치지 않는다: $name', (tester) async {
      await _start(tester, Role.care, size, scale);
      await _scroll(tester);
      await _tap(tester, '사진');
      await _tap(tester, '기록');
      await _scroll(tester);
      await _tap(tester, '설정');
      await _tap(tester, '연결번호 받기');
      await _scroll(tester);
      await _tap(tester, '일정');
      await _tap(tester, '일정 넣기');
      await _tap(tester, '요일마다');
      await _scroll(tester);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('시작 화면이 넘치지 않는다: $name', (tester) async {
      await _start(tester, null, size, scale);
      await _tap(tester, '엄마가 써요');
      await tester.tap(find.byType(BackButton));
      await _settle(tester);
      await _tap(tester, '보호자가 써요');
      await _scroll(tester);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('누르는 곳은 충분히 크고 이름이 있으며 글자가 또렷하다', (tester) async {
    final handle = tester.ensureSemantics();
    for (final role in [null, Role.mom, Role.care]) {
      await _start(tester, role, const Size(390, 844), 1);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await tester.pumpWidget(const SizedBox());
    }
    handle.dispose();
  });
}
