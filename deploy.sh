#!/usr/bin/env bash
# 윤우의 실험실 웹 배포 스크립트 (GitHub Pages)
# 사용법: bash deploy.sh [저장소이름]
#   저장소이름 기본값: yunumom22.github.io  → https://yunumom22.github.io/
#   다른 이름(예: yunulab)              → https://yunumom22.github.io/yunulab/
set -uo pipefail
OWNER="yunumom22"
REPO="${1:-yunumom22.github.io}"
BRANCH="main"
DIR="$(cd "$(dirname "$0")" && pwd)"

echo "== 1) 저장소 확인: $OWNER/$REPO"
if gh api "repos/$OWNER/$REPO" >/dev/null 2>&1; then
  echo "   이미 있음"
else
  echo "   없음 → 생성 시도"
  if ! gh repo create "$OWNER/$REPO" --public --description "윤우의 실험실·미술놀이"; then
    cat <<'EOT'
   ✗ 저장소를 만들 수 없습니다 (403 Resource not accessible by integration).
     이 GitHub 연결에는 저장소 생성 권한(administration:write / repository_creation:write)이 없습니다.
     → github.com/new 에서 Public 저장소를 직접 하나 만들어 주세요. 그다음 이 스크립트를 다시 실행하면
       파일 업로드와 Pages 설정을 이어서 합니다. (Pickle GitHub 연결이 "All repositories"가 아니면
       그 저장소를 연결에 추가해야 합니다: https://github.com/apps/pickle/installations/new)
EOT
    exit 3
  fi
fi

echo "== 2) 파일 푸시"
cd "$DIR" || exit 1
git remote remove origin 2>/dev/null
git remote add origin "https://github.com/$OWNER/$REPO.git"
if ! git push -u origin "$BRANCH" 2>/tmp/push.err; then
  echo "   ✗ 푸시 실패:"; cat /tmp/push.err
  echo "   → 저장소가 Pickle GitHub 연결에 포함됐는지 확인하세요."
  exit 4
fi
echo "   푸시 완료: $(git rev-parse --short HEAD)"

echo "== 3) Pages 활성화"
if ! gh api -X POST "repos/$OWNER/$REPO/pages" \
      -f 'source[branch]='"$BRANCH" -f 'source[path]=/' >/dev/null 2>/tmp/pages.err; then
  if gh api "repos/$OWNER/$REPO/pages" >/dev/null 2>&1; then
    echo "   이미 활성화되어 있음"
  else
    echo "   ✗ API로 Pages를 켤 수 없습니다:"; cat /tmp/pages.err
    echo "   → GitHub 저장소 Settings → Pages → Source: Deploy from a branch / main / (root) → Save"
    exit 5
  fi
fi

echo "== 4) 빌드 대기"
for i in $(seq 1 30); do
  ST=$(gh api "repos/$OWNER/$REPO/pages" --jq '.status' 2>/dev/null)
  echo "   [$i] status=$ST"
  [ "$ST" = "built" ] && break
  sleep 10
done

echo "== 5) 접속 확인"
BASE="https://$OWNER.github.io"
[ "$REPO" != "$OWNER.github.io" ] && BASE="$BASE/$REPO"
for p in "/" "/index.html" "/images/s1-volcano.jpg" "/apple-touch-icon.png"; do
  printf '   %-28s %s\n' "$p" "$(curl -s -o /dev/null -w '%{http_code} %{content_type}' "$BASE$p")"
done
echo "URL: $BASE/"
