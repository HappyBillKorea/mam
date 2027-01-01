import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Role { mom, care }

/// 이 기기가 엄마용인지 보호자용인지와 접속 열쇠를 기억한다.
class SessionStore {
  new(this.prefs, {this._secure = const FlutterSecureStorage()});

  final SharedPreferences prefs;
  final FlutterSecureStorage _secure;

  Future<(Role, String)?> load() async {
    final role = prefs.getString('role');
    // 아이폰은 앱을 지워도 키체인이 남는다. role이 없으면 새로 설치한 것으로 본다.
    if (role == null) return null;
    try {
      final token = await _secure.read(key: 'token');
      return token == null ? null : (Role.values.byName(role), token);
    } on Exception {
      return null; // 기기 이전 등으로 열쇠를 못 읽으면 다시 연결한다.
    }
  }

  Future<void> save(Role role, String token) async {
    await _secure.write(key: 'token', value: token);
    await prefs.setString('role', role.name);
  }

  Future<void> clear() async {
    await prefs.clear();
    await _secure.delete(key: 'token');
  }
}
