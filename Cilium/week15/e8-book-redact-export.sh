#!/usr/bin/env bash
# LAB-15-E8 (쓰기: Helm 값과 에이전트 재시작, 끝나면 되돌린다, 책 p312, p317): 헤더 가림과 정적 Exporter. 선행: e4
# 공유 로그 비식별화: 토큰 값은 이 출력에 찍지 않고 개수만 센다(가짜 값이지만 같은 습관을 쓴다). JSON 은 mask_flows 로 낸다.
# Exporter 파일(events.log)은 에이전트가 도는 kind 노드 안에 원본 플로우(IP 포함)로 남는다. 공유하지 않고 클러스터를 지우면 함께 사라진다.
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b
require_l7_client
token="dummy-$RANDOM$RANDOM"   # 실행 때 만드는 가짜 값. 실제 토큰을 넣지 않는다
req() { kubectl -n hubble-l7 exec client -- curl -s -o /dev/null -m 5 -H "Authorization: Bearer $1" -w '%{http_code}\n' http://example.com; }
flows() { agent_exec hubble observe -n hubble-l7 --protocol http --last 200 -o json; }
[[ "$(kubectl -n kube-system get cm cilium-config -o jsonpath='{.data.hubble-redact-enabled}{.data.hubble-export-file-path}')" =~ ^(false)?$ ]] \
  || die "이미 redact 나 export 설정이 있다"

step "가리기 전"
req "$token"
before="$(flows)"
grep -c -- "$token" <<<"$before" || die "가리기 전 플로우에 헤더 값이 없다"

CHANGED=
restore() {
  [[ -n "$CHANGED" ]] || return 0
  step "복구"
  lab_restore_helm redact || { echo "FAIL: 복구하지 못했다. week15/cleanup.sh 를 실행한다" >&2; return 1; }
  restart_agents
}
add_exit restore
step "redact 와 static export 켜기 (1.20.5 는 export.static.enabled 도 필요하다)"
CHANGED=1
helm_set redact --set hubble.redact.enabled=true --set 'hubble.redact.http.headers.deny={Authorization}' \
  --set hubble.export.static.enabled=true --set hubble.export.static.filePath=/var/run/cilium/hubble/events.log
restart_agents

step "가린 뒤"
after="after-$RANDOM$RANDOM"
for _ in $(seq 10); do req "$after" && break; sleep 3; done
sleep 3
json="$(flows)"
echo "HUBBLE_REDACTED 개수: $(grep -c HUBBLE_REDACTED <<<"$json" || true)"
echo "가린 뒤 토큰 개수: $(grep -c -- "$after" <<<"$json" || true)"
echo "마스킹한 마지막 HTTP 플로우:"
mask_flows <<<"$json" | tail -n 1
grep -q -- "$after" <<<"$json" && die "가린 뒤에도 값이 보인다"
grep -q HUBBLE_REDACTED <<<"$json" || die "HUBBLE_REDACTED 가 없다"

step "Exporter 파일 (kind-worker 에이전트, 줄 수와 개수만. 원본 줄은 내지 않는다)"
agent_exec sh -c 'ls -l /var/run/cilium/hubble/; wc -l /var/run/cilium/hubble/events.log'
echo "파일의 HUBBLE_REDACTED 줄 수: $(agent_exec grep -c HUBBLE_REDACTED /var/run/cilium/hubble/events.log || true)"
echo "파일의 가린 뒤 토큰 줄 수: $(agent_exec grep -c -- "$after" /var/run/cilium/hubble/events.log || true)"
