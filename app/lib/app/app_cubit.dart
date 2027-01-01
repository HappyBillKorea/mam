import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:mam/core/alarms.dart';
import 'package:mam/core/api.dart';
import 'package:mam/core/session.dart';
import 'package:mam/core/speaker.dart';

class AppState extends Equatable {
  const new(this.role);
  final Role? role;
  @override
  List<Object?> get props => [role];
}

/// 로그인 상태와 기기 전체에서 함께 쓰는 도구를 들고 있다.
class AppCubit extends Cubit<AppState> {
  new({required this.store, required this.api, required this.speaker, required this.alarms, Role? role})
    : super(AppState(role));

  final SessionStore store;
  final Api api;
  final Speaker speaker;
  final Alarms alarms;

  Future<void> signIn(Role role, String token) async {
    await store.save(role, token);
    api.token = token;
    emit(AppState(role));
  }

  Future<void> signOut({bool tellServer = false}) async {
    if (tellServer) {
      try {
        await api.post('/api/logout');
      } on ApiException {
        // 서버에 닿지 않아도 이 기기에서는 나갈 수 있어야 한다.
      }
    }
    api.token = null;
    await store.clear();
    await alarms.sync(const []);
    emit(const AppState(null));
    try {
      await DefaultCacheManager().emptyCache();
    } on Object {
      // 저장된 사진이 없으면 지울 것도 없다.
    }
  }
}
