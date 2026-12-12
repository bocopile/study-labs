#!/usr/bin/env bash
# LAB-15-E7 (쓰기, 책 p318~319): Hubble UI. 선행: common/kind/up.sh week15 (볼 플로우는 e6). 브라우저로 볼 때: UI_HOLD=1 week15/e7-book-ui.sh
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context

step "Relay 와 UI (cilium hubble enable --ui 는 Hubble 을 먼저 꺼야 해서 값을 직접 바꾼다)"
helm_set ui --set hubble.relay.enabled=true --set hubble.ui.enabled=true
kubectl -n kube-system rollout status deploy/hubble-ui --timeout=180s
kubectl -n kube-system get deploy hubble-relay hubble-ui
kubectl -n kube-system port-forward deploy/hubble-ui 8081 >/dev/null 2>&1 &
pf=$!; trap 'kill "$pf" 2>/dev/null || true' EXIT
code=000
for _ in $(seq 20); do code="$(curl -s -o /dev/null -m 3 -w '%{http_code}' http://localhost:8081)" && break; sleep 1; done
echo "UI HTTP $code"
# [예상 - 미검증] 200(책 p318). 틀리면: hubble-ui 파드의 frontend 로그
[[ "$code" == 200 ]] || die "UI 가 응답하지 않는다"
if [[ -n "${UI_HOLD:-}" ]]; then
  echo "Mac 브라우저에서 http://localhost:8081 을 연다(Lima 포트 전달, 미확인). 끝내려면 Ctrl-C"
  wait "$pf"
fi
# HTTP 200 은 화면 확인이 아니다. 서비스 맵과 webshop 필터는 눈으로 보고 기록한다
