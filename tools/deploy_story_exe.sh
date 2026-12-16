#!/usr/bin/env bash
# 스토리판 Windows exe 압축 파일을 GitHub Pages(gh-pages 브랜치)의 story/download/ 에 올린다.
# 주소: https://sadagu-0932.github.io/New/story/download/demo-story-windows.zip
# 먼저 tools/build_story.sh 로 export/demo-story-windows.zip 을 만든다. story/download/ 만 바꾼다.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
if [ "$(git rev-parse --abbrev-ref HEAD)" != "story-mode" ]; then
  echo "이 스크립트는 story-mode 브랜치에서만 실행한다" >&2
  exit 1
fi
ZIP="$ROOT/export/demo-story-windows.zip"
[ -f "$ZIP" ] || { echo "먼저 tools/build_story.sh 를 실행한다" >&2; exit 1; }
TMP="$(mktemp -d)"
trap 'git -C "$ROOT" worktree remove --force "$TMP" >/dev/null 2>&1 || true' EXIT
git fetch -q origin gh-pages
git worktree add -q --detach "$TMP" origin/gh-pages
mkdir -p "$TMP/story/download"
cp "$ZIP" "$TMP/story/download/demo-story-windows.zip"
VER="$(git -C "$ROOT" rev-parse --short HEAD)"
echo "$VER" > "$TMP/story/download/version.txt"
cd "$TMP"
git add -A story/download
if git diff --cached --quiet; then
	echo "스토리판 exe 변경 없음"
	exit 0
fi
git commit -qm "스토리판 Windows exe 갱신 ($VER)"
git push -q origin HEAD:gh-pages
echo "스토리판 exe 올림: https://sadagu-0932.github.io/New/story/download/demo-story-windows.zip"
