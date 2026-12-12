#!/usr/bin/env bash
# LAB-15-E3 (쓰기): 거부된 연결이 JSON 의 어느 필드에 남는가. 선행: common/kind/up.sh week15
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
req() { kubectl -n hubble-drop exec client -- curl -s -o /dev/null -m 3 -w '%{http_code}' http://web; }

step "서버와 클라이언트 (kind-worker), 정책 전"
ensure_ns hubble-drop
owned_delete -n hubble-drop cnp
run_pod hubble-drop web nginx:1.29.1 app=web
kubectl -n hubble-drop expose pod web --port=80 --dry-run=client -o json | owned_apply -n hubble-drop -f -
run_pod hubble-drop client curlimages/curl:8.16.0 app=client sleep 3600
kubectl -n hubble-drop wait --for=condition=Ready pod/web pod/client --timeout=180s
code="$(req)" || true; echo "$code"
[[ "$code" == 200 ]] || die "정책 전 요청이 200 이 아니다"

step "deny-all-ingress (책 p310)"
owned_apply -f "$M/deny-all-ingress.yaml"
for _ in $(seq 10); do code="$(req)" && sleep 2 || break; done; echo "${code}"
[[ "$code" == 000 ]] || die "차단되지 않았다"
# [예상 - 미검증] 000 과 시간 초과. 틀리면: cnp VALID

step "드롭 플로우"
agent_exec hubble observe -n hubble-drop -t drop --last 500
json="$(agent_exec hubble observe -n hubble-drop -t drop --last 500 -o json)"; echo "$json"
echo "$json" | jq -r '.flow | [.drop_reason_desc, (.ingress_denied_by // "-" | tostring)] | @tsv' | sort | uniq -c
# [예상 - 미검증] drop_reason_desc=POLICY_DENIED(책 p311). ingress_denied_by 유무는 단정하지 않는다. 틀리면: 필드 경로가 버전에 따라 다르다
echo "$json" | grep -q POLICY_DENIED || die "POLICY_DENIED 플로우가 없다"
owned_delete namespace hubble-drop
