#!/usr/bin/env bash
# 웹 버전을 빌드해 server/web에 넣는다. 앱 코드를 바꾼 뒤 실행하고 함께 커밋하면 배포된다.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
out="$root/server/web"
cd "$root/app"
flutter build web --release -t lib/main_production.dart --no-web-resources-cdn --no-wasm-dry-run
rm -rf "$out"
cp -r build/web "$out"
# 기본 그리기 엔진(canvaskit)만 남긴다.
find "$out" -name '*.symbols' -delete
rm -rf "$out"/canvaskit/{skwasm*,wimp*,webparagraph} "$out/flutter.js.map"
du -sh "$out"
