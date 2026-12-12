#!/usr/bin/env bash
# LAB-13-E3 (쓰기): DNS 규칙만 있을 때의 증상과 점 유무. 선행: common/kind/up.sh week13. 외부 접속 필요
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context

step "선행 확인: 외부 접속"
ensure_ns "$NS_LAB"
owned_delete -n "$NS_LAB" cnp
probe_pod probe probe
expect_code '[1-5][0-9][0-9]' "probe -> https://cilium.io (정책 없음)" "$NS_LAB" probe -I https://cilium.io
[[ $TABLE_FAIL -eq 0 ]] || die "외부 접속이 안 된다. E3, E4 는 BLOCKED"
owned_delete -n "$NS_LAB" pod probe

step "DNS 규칙만 있는 정책"
owned_apply -n "$NS_LAB" -f "$M/blog-dns-only.yaml"
probe_pod dnstest dnstest
status() { kubectl -n "$NS_LAB" exec dnstest -- dig +time=2 +tries=2 "$1" | grep -oE 'status: [A-Z]+' | awk '{print $2}' || true; }
s="$(status cilium.io.)"; echo "cilium.io. -> ${s:-응답 없음}"
# [예상 - 미검증] NOERROR(책 p275). 틀리면: REFUSED 면 규칙 거부, 응답 없음이면 CoreDNS 허용 불일치, SERVFAIL 이면 에이전트 로그
[[ "$s" == NOERROR ]] || die "허용된 이름이 NOERROR 가 아니다"
s="$(status example.com.)"; echo "example.com. -> ${s:-응답 없음}"
[[ "$s" == REFUSED ]] || TABLE_FAIL=$((TABLE_FAIL + 1))
# [예상 - 미검증] REFUSED

step "curl 과 점 유무 (관찰값)"
for url in https://cilium.io. https://example.com https://cilium.io; do
  rc=0; kubectl -n "$NS_LAB" exec dnstest -- curl -sS -I -m5 -o /dev/null -w "$url http=%{http_code} time=%{time_total}\n" "$url" || rc=$?
  echo "$url curl 종료 코드=$rc"
done
kubectl -n "$NS_LAB" exec dnstest -- cat /etc/resolv.conf
# [예상 - 미검증] example.com 은 Could not resolve host. 점 없는 cilium.io 는 search 확장이 거부에 걸려 실패하거나 지연(책 p275, 결과는 책에 없음). 틀리면: 그대로 적는다
owned_delete -n "$NS_LAB" cnp dns-only
owned_delete -n "$NS_LAB" pod dnstest
verdict
