#!/usr/bin/env bash
# LAB-15-E8 (쓰기: Helm 값과 에이전트 재시작, 끝나면 되돌린다, 책 p312, p317): 헤더 가림과 정적 Exporter. 선행: e4
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
token="dummy-$RANDOM$RANDOM"   # 실행 때 만드는 가짜 값
req() { kubectl -n hubble-l7 exec client -- curl -s -o /dev/null -m 5 -H "Authorization: Bearer $1" -w '%{http_code}\n' http://example.com; }
flows() { agent_exec hubble observe -n hubble-l7 --protocol http --last 200 -o json; }
kubectl -n hubble-l7 get pod client >/dev/null || die "e4 를 먼저 실행한다"
[[ "$(kubectl -n kube-system get cm cilium-config -o jsonpath='{.data.hubble-redact-enabled}{.data.hubble-export-file-path}')" =~ ^(false)?$ ]] \
  || die "이미 redact 나 export 설정이 있다"

step "가리기 전"
req "$token"
flows | grep -c -- "$token" || die "가리기 전 플로우에 헤더 값이 없다"
# [예상 - 미검증] Authorization 값이 그대로 보인다(책 p317)

restore() {
  step "복구"
  lab_restore_helm redact
  restart_agents
}
trap restore EXIT
step "redact 와 static export 켜기 (1.20.5 는 export.static.enabled 도 필요하다)"
helm_set redact --set hubble.redact.enabled=true --set 'hubble.redact.http.headers.deny={Authorization}' \
  --set hubble.export.static.enabled=true --set hubble.export.static.filePath=/var/run/cilium/hubble/events.log
restart_agents

step "가린 뒤"
after="after-$RANDOM$RANDOM"
for _ in $(seq 10); do req "$after" && break; sleep 3; done
sleep 3
json="$(flows)"
echo "$json" | grep -o 'HUBBLE_REDACTED' | head -n 3 || true
echo "$json" | grep -q -- "$after" && die "가린 뒤에도 값이 보인다"
echo "$json" | grep -q HUBBLE_REDACTED || die "HUBBLE_REDACTED 가 없다"
# [예상 - 미검증] 값이 HUBBLE_REDACTED(책 p317)

step "Exporter 파일 (kind-worker 에이전트)"
agent_exec sh -c 'ls -l /var/run/cilium/hubble/; wc -l /var/run/cilium/hubble/events.log; tail -n 2 /var/run/cilium/hubble/events.log'
# [예상 - 미검증] JSON 줄이 쌓이고 10MB 에서 회전, 백업 5개(책 p312). 회전은 확인하지 않는다
