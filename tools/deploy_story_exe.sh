#!/usr/bin/env bash
# 스토리판 Windows exe 압축 파일을 올린다 (사용자 요청):
#  1) download 브랜치에 demo-story-windows.zip 추가 (스피드런판 파일은 그대로, 푸시되면 Release "latest" 에도 붙는다)
#  2) GitHub Pages(gh-pages)의 story/download/ — https://sadagu-0932.github.io/New/story/download/demo-story-windows.zip
# 먼저 tools/build_story.sh 로 export/demo-story-windows.zip 을 만든다.
# 주의: main 의 deploy_downloads.sh 는 download 브랜치를 통째로 새로 만들므로, 스피드런판을 올린 뒤에는 이것을 다시 실행한다.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
if [ "$(git rev-parse --abbrev-ref HEAD)" != "story-mode" ]; then
  echo "이 스크립트는 story-mode 브랜치에서만 실행한다" >&2
  exit 1
fi
ZIP="$ROOT/export/demo-story-windows.zip"
[ -f "$ZIP" ] || { echo "먼저 tools/build_story.sh 를 실행한다" >&2; exit 1; }
VER="$(git -C "$ROOT" rev-parse --short HEAD)"
DL="$(mktemp -d)"
TMP="$(mktemp -d)"
# 1) download 브랜치
git fetch -q origin download
git worktree add -q --detach "$DL" origin/download
cp "$ZIP" "$DL/demo-story-windows.zip"
python3 - "$DL" <<'PY'
import sys, pathlib
d = pathlib.Path(sys.argv[1])
row = "| demo-story-windows.zip | 스토리판 Windows: 압축 풀고 demo-story.exe 실행 |"
for name in ("NOTES.md", "README.md"):
    p = d / name
    s = p.read_text()
    if row not in s:
        lines = s.split("\n")
        last = max(i for i, l in enumerate(lines) if l.startswith("| "))
        lines.insert(last + 1, row)
        s = "\n".join(lines)
    if "스토리판 웹" not in s:
        s = s.rstrip("\n") + "\n스토리판 웹 버전: https://sadagu-0932.github.io/New/story/\n"
    p.write_text(s)
w = d / ".github/workflows/release.yml"
if w.exists():
    s = w.read_text()
    add = '          if [ -f demo-story-windows.zip ]; then files="$files demo-story-windows.zip"; fi\n'
    if "demo-story-windows.zip" not in s:
        s = s.replace('          gh release create', add + '          gh release create', 1)
    w.write_text(s)
PY
(
	cd "$DL"
	git add -A
	if git diff --cached --quiet; then
		echo "download 브랜치 변경 없음"
	else
		git commit -qm "스토리판 Windows exe 추가 ($VER)"
		git push -q origin HEAD:download
		echo "스토리판 exe 올림 (download 브랜치)"
	fi
)
git worktree remove --force "$DL"
# 2) gh-pages story/download/
trap 'git -C "$ROOT" worktree remove --force "$TMP" >/dev/null 2>&1 || true' EXIT
git fetch -q origin gh-pages
git worktree add -q --detach "$TMP" origin/gh-pages
mkdir -p "$TMP/story/download"
cp "$ZIP" "$TMP/story/download/demo-story-windows.zip"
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
