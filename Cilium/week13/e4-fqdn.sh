#!/usr/bin/env bash
# LAB-13-E4 (쓰기): rules.dns 유무 비교, toFQDNs 허용과 거부, 학습된 캐시. 선행: e3 통과. 외부 접속 필요
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
ensure_ns "$NS_LAB"
owned_delete -n "$NS_LAB" cnp
owned_delete -n "$NS_LAB" pod fqtest fqtest2
curl_row() {
  local rc=0
  kubectl -n "$NS_LAB" exec "$1" -- curl -sS -I -m5 -o /dev/null -w "$1 $2 code=%{http_code} remote=%{remote_ip}:%{remote_port} err=%{errormsg}\n" "$2" || rc=$?
  echo "$1 $2 curl 종료 코드=$rc"
}

step "변형을 먼저: docs.cilium.io 가 이 노드의 FQDN 캐시에 없어야 한다"
probe_pod fqtest2 fqtest2
if agent_exec "$NS_LAB" fqtest2 cilium-dbg fqdn cache list --source global | grep -F docs.cilium.io.; then
  die "docs.cilium.io 가 캐시에 있다. TTL 이 끝난 뒤 다시 한다"
fi
owned_apply -n "$NS_LAB" -f "$M/blog-fqdn-nodns.yaml"
kubectl -n "$NS_LAB" wait --for=condition=Valid cnp/fqdn-nodns --timeout=60s
sleep 5
kubectl -n "$NS_LAB" exec fqtest2 -- dig docs.cilium.io. | grep -E 'status|ANSWER:'
curl_row fqtest2 https://docs.cilium.io
kubectl -n "$NS_LAB" exec fqtest2 -- dig +short docs.cilium.io A
# [예상 - 미검증, 가설] dig 는 NOERROR, curl 은 연결 단계 timeout(000). DNS 프록시를 안 거쳐 IP 가 학습되지 않는다는 소스 해석. 틀리면: 원인을 이 확인만으로 가르지 않는다

step "책 설정(matchPattern \"*\")과 대조군"
owned_apply -n "$NS_LAB" -f "$M/blog-fqdn-egress.yaml"
probe_pod fqtest fqtest
expect_code 000 "fqtest -> https://example.com (목록 밖)" "$NS_LAB" fqtest https://example.com
expect_code '[1-5][0-9][0-9]' "fqtest -> https://cilium.io" "$NS_LAB" fqtest -I https://cilium.io
expect_code '[1-5][0-9][0-9]' "fqtest -> https://docs.cilium.io (대조군)" "$NS_LAB" fqtest -I https://docs.cilium.io
kubectl -n "$NS_LAB" exec fqtest -- dig does-not-exist.invalid. | grep -E 'status|ANSWER:'
# [예상 - 미검증] 표와 같고 does-not-exist.invalid 는 NXDOMAIN(책 p278). 틀리면: cnp VALID, 에이전트 로그

step "학습된 이름과 IP (fqtest 가 있는 노드)"
agent_exec "$NS_LAB" fqtest cilium-dbg fqdn cache list --source lookup
agent_exec "$NS_LAB" fqtest cilium-dbg fqdn cache list --source global
agent_exec "$NS_LAB" fqtest cilium-dbg ip list | grep -B1 -A1 fqdn || echo "fqdn 라벨 항목 없음"
# [예상 - 미검증] lookup 에 fqtest 의 cilium.io., docs.cilium.io. 가 TTL, IP 와 함께. fqtest2 의 줄은 없다. ip list 에 fqdn: 라벨
owned_delete -n "$NS_LAB" cnp fqdn-nodns fqdn-egress
owned_delete -n "$NS_LAB" pod fqtest fqtest2
verdict
