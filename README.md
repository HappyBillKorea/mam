# 엄마의 기억

기억이 어려운 엄마가 그날의 일정을 놀이처럼 익히고, 가족이 함께 챙기는 안드로이드·아이폰 앱.

- `app/` Flutter 앱. 처음 켤 때 **엄마용**과 **보호자용** 중 하나를 고른다.
- `server/` Node.js 서버. 외부 패키지 없이 SQLite 파일 하나에 모든 자료를 저장한다.

## 기능

| 엄마 | 보호자 |
| --- | --- |
| 일력 모양 첫 화면, 지금 할 일 하나 | 오늘 일정별로 확인한 시각·횟수와 마친 시각 |
| 시간이 되면 알림(앱이 꺼져 있어도), 15분 뒤 한 번 더 | 시간별 기록, 지난 7일 요약, 지난 날짜 보기 |
| 일정 기억하기·날짜·돈 계산·더하기 빼기 놀이 | 일정 넣기·고치기·지우기, 놀이 난이도 |
| 추억 사진 보기, 일정 직접 넣기, 읽어 주기 | 사진과 설명 올리기, 어려워하는 일정 보기 |

약을 겹쳐 먹는 일을 막으려고 정한 규칙:

- 이미 마친 일정은 "이미 했어요. 또 하지 않아도 돼요"로 보인다.
- 한 시간보다 이른 일정은 마쳤다고 누를 수 없다.
- 두 시간 넘게 지난 일정은 권하지 않고 가족에게 물어보라고 안내한다.

## 개발

```bash
cd server && npm test && npm start          # http://localhost:8787 (Node 22.13 이상)
cd app && flutter run --flavor development -t lib/main_development.dart --dart-define=API_URL=http://10.0.2.2:8787
cd app && flutter analyze && very_good test
```

`10.0.2.2`는 안드로이드 에뮬레이터에서 본 내 컴퓨터다. 아이폰 시뮬레이터는 `http://localhost:8787`.

## 서버 환경 변수

| 이름 | 뜻 |
| --- | --- |
| `PORT` | 포트. 기본 8787 |
| `DATA_DIR` | SQLite를 둘 폴더. **반드시 지워지지 않는 디스크(볼륨)** 로 지정하고 백업한다 |
| `TRUST_PROXY` | 프록시가 `X-Real-IP`를 직접 채워 주는 곳에서만 `1` |
| `CONTACT_EMAIL` | 개인정보 처리방침에 나오는 문의 이메일. 출시 전에 꼭 설정 |
| `CORS_ORIGIN` | 웹 빌드로 시험할 때만 |

## 운영 서버

Railway 프로젝트 "엄마의 하루"(예전 이름)의 `mam-server` (싱가포르). 자료는 `/data` 볼륨에 있다.
주소는 `https://mam-server-production-3bc3b3b9.up.railway.app`이고, 연결된 브랜치의 `server/`가 바뀌면 자동으로 배포된다.

## 웹 버전

서버 주소를 브라우저로 열면 같은 앱이 뜬다. 파일은 `server/web`에 있으며, 앱 코드를 바꾸면 `scripts/build-web.sh`를 실행하고 함께 커밋한다.
웹에서는 창이 열려 있을 때만 알림이 나온다. 브라우저 하나에는 엄마용과 보호자용 중 하나만 연결된다.

## 출시 빌드

앱 ID는 `com.happybillkorea.mam`이다. **스토어에 한 번 올리면 바꿀 수 없다.**

```bash
# 안드로이드: app/android/key.properties 에 storeFile, storePassword, keyAlias, keyPassword
flutter build appbundle --flavor production -t lib/main_production.dart --dart-define=API_URL=https://mam-server-production-3bc3b3b9.up.railway.app
# 아이폰: 맥과 Xcode, Apple Developer 계정 필요
flutter build ipa --flavor production -t lib/main_production.dart --dart-define=API_URL=https://mam-server-production-3bc3b3b9.up.railway.app
```

스토어에 적을 주소: 개인정보 처리방침 `https://mam-server-production-3bc3b3b9.up.railway.app/privacy`, 계정 삭제 `https://mam-server-production-3bc3b3b9.up.railway.app/delete-account`

## 알아 둘 점

- 보호자가 넣은 일정은 엄마 기기에서 앱이 한 번 열려야 알림으로 예약된다. 보호자 화면의 "마지막 연결"로 전달 여부를 알 수 있다.
- 알림은 가까운 것부터 60개까지 예약한다(아이폰 한도 64개). 앱을 오래 열지 않으면 알림이 끊긴다.
- 치료나 진단을 하는 앱이 아니다. 스토어 설명에도 치료 효과를 적지 않는다.
