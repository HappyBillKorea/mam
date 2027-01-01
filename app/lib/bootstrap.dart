import 'dart:async';
import 'dart:developer';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:mam/app/app.dart';
import 'package:mam/core/alarms.dart';
import 'package:mam/core/api.dart';
import 'package:mam/core/session.dart';
import 'package:mam/core/speaker.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) => log(details.exceptionAsString(), stackTrace: details.stack);
  if (apiUrl.isEmpty) throw StateError('API_URL 없이 빌드했습니다. README의 출시 빌드 방법을 보세요.');
  // 휴대폰은 손에서 화면이 돌아가면 혼란스러우므로 세로로 두고, 태블릿은 거치대에 맞게 돌아가게 둔다.
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  if (!view.physicalSize.isEmpty && view.physicalSize.shortestSide / view.devicePixelRatio < 600) {
    unawaited(SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]));
  }

  final prefs = await SharedPreferences.getInstance();
  final store = SessionStore(prefs);
  final session = await store.load();
  final alarms = Alarms();
  try {
    await alarms.init();
  } on Object catch (e) {
    log('alarm init failed: $e'); // 알림이 안 되더라도 앱은 열려야 한다.
  }
  runApp(
    App(
      cubit: AppCubit(
        store: store,
        api: Api(token: session?.$2),
        speaker: Speaker(prefs),
        alarms: alarms,
        role: session?.$1,
      ),
    ),
  );
}
