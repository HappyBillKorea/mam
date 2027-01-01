import 'dart:convert';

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

/// 서버 흉내. [online]을 끄면 인터넷이 끊긴 것처럼 군다.
class FakeServer {
  new(this.times);
  final Map<String, String> times;
  final events = <Json>[];
  bool online = true;

  Future<http.Response> handle(http.Request r) async {
    if (!online) throw http.ClientException('offline');
    if (r.url.path == '/api/mom/events') {
      events.addAll(((jsonDecode(r.body) as Json)['events'] as List).cast<Json>());
    }
    return http.Response.bytes(
      utf8.encode(
        jsonEncode({
          'momName': '엄마',
          'level': 1,
          'schedules': [
            for (final MapEntry(:key, :value) in times.entries)
              {
                'sid': key, 'title': key, 'icon': 'pill', 'note': '', 'time': value, 'repeat': 'daily', //
                'days': <int>[], 'date': '', 'createdBy': 'care', 'validFrom': '2026-01-01',
              },
          ],
          'events': events,
          'photos': <Json>[],
          'memory': <String, Json>{},
        }),
      ),
      200,
    );
  }

  Iterable<String> types() => events.map((e) => e['type'] as String);
}

Future<void> start(WidgetTester tester, FakeServer server) async {
  tester.view
    ..physicalSize = const Size(1080, 2340)
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'role': 'mom', 'voice': false});
  FlutterSecureStorage.setMockInitialValues({'token': 't'});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    App(
      cubit: AppCubit(
        store: SessionStore(prefs),
        api: Api(client: MockClient(server.handle), token: 't', baseUrl: 'http://x'),
        speaker: Speaker(prefs),
        alarms: Alarms(),
        role: Role.mom,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Future<void> tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(_text(text).first);
  await tester.tap(_text(text).first);
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// 주기 타이머를 정리한다.
Future<void> finish(WidgetTester tester) => tester.pumpWidget(const SizedBox());

String _plain(Widget w) => w is Text ? (w.data ?? '').replaceAll('\u2060', '') : '';
Finder _text(String t) => find.byWidgetPredicate((w) => w is Text && _plain(w) == t, description: t);
Finder _containing(String t) => find.byWidgetPredicate((w) => _plain(w).contains(t), description: t);

void main() {
  tearDown(() => clock = DateTime.now);

  testWidgets('시간이 된 일정을 누르고 했어요를 누르면 기록이 간다', (tester) async {
    clock = () => instantOf('2027-01-04', '07:40');
    final server = FakeServer({'아침약': '08:00'});
    await start(tester, server);
    await tap(tester, '아침약');
    await tap(tester, '했어요');
    expect(_text('잘하셨어요!'), findsOneWidget);
    expect(server.types(), containsAllInOrder(['open', 'seen', 'done']));
    await tap(tester, '좋아요');
    expect(_text('오늘 할 일을 다 했어요'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('이른 일정은 미리 마칠 수 없고, 많이 지난 일정은 다시 권하지 않는다', (tester) async {
    clock = () => instantOf('2027-01-04', '12:00');
    final server = FakeServer({'아침약': '08:00', '저녁약': '20:00'});
    await start(tester, server);
    expect(_text('아침약'), findsNothing);
    await tap(tester, '저녁약');
    expect(_text('했어요'), findsNothing);
    expect(_containing('아직 시간이 아니에요'), findsOneWidget);
    await tap(tester, '처음으로');
    await tap(tester, '오늘 할 일');
    await tap(tester, '아침약');
    expect(_containing('가족에게 물어보세요'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('인터넷이 끊겨도 누른 것이 남았다가 나중에 전해진다', (tester) async {
    clock = () => instantOf('2027-01-04', '07:40');
    final server = FakeServer({'아침약': '08:00'});
    await start(tester, server);
    server.online = false;
    await tap(tester, '아침약');
    await tap(tester, '했어요');
    expect(server.types(), isNot(contains('done')));
    server.online = true;
    await tester.pump(const Duration(seconds: 61));
    await tester.pump(const Duration(seconds: 1));
    expect(server.types().where((t) => t == 'done'), hasLength(1));
    await finish(tester);
  });

  testWidgets('앱이 켜져 있을 때 시간이 되면 화면 전체로 알리고, 이따 누르면 10분 뒤 다시 알린다', (tester) async {
    var now = instantOf('2027-01-04', '07:59');
    clock = () => now;
    final server = FakeServer({'아침약': '08:00'});
    await start(tester, server);
    expect(_text('지금 할 시간이에요'), findsNothing);
    Future<void> tick(String t) async {
      now = instantOf('2027-01-04', t);
      await tester.pump(const Duration(seconds: 10));
      await tester.pump(const Duration(seconds: 1));
    }

    await tick('08:00');
    expect(_text('지금 할 시간이에요'), findsOneWidget);
    await tap(tester, '조금 이따 할게요');
    await tick('08:05');
    expect(_text('지금 할 시간이에요'), findsNothing);
    await tick('08:10');
    expect(_text('지금 할 시간이에요'), findsOneWidget);
    await tap(tester, '했어요');
    expect(_text('잘하셨어요!'), findsOneWidget);
    await tap(tester, '좋아요');
    await tick('08:25');
    expect(_text('지금 할 시간이에요'), findsNothing);
    expect(server.types().where((t) => t == 'seen'), hasLength(2));
    await finish(tester);
  });

  testWidgets('틀려도 이어 가고, 놀이를 마치면 결과가 기록된다', (tester) async {
    clock = () => instantOf('2027-01-04', '06:00');
    final server = FakeServer({'아침약': '08:00', '산책': '15:00'});
    await start(tester, server);
    await tap(tester, '놀이하기');
    await tap(tester, '일정 기억하기');
    await tap(tester, '기억했어요');
    await tap(tester, '기억했어요');
    for (var i = 0; i < 4; i++) {
      final right = switch (i) {
        0 => '아침약',
        1 => '산책',
        2 => '오전 8시',
        _ => '오후 3시',
      };
      await tap(tester, right);
      await tap(tester, '다음');
    }
    expect(_text('참 잘하셨어요!'), findsOneWidget);
    final game = server.events.firstWhere((e) => e['type'] == 'game')['data'] as Json;
    expect(game['correct'], 4);
    expect(game['finished'], true);
    expect(game['items'], hasLength(4));
    await finish(tester);
  });
}
