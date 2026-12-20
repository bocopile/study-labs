#!/usr/bin/env bash
# LAB-13-E8 (쓰기, 환경 B·D, 책 p281~282): 같은 CDN IP 를 쓰면 toFQDNs 를 우회할 수 있다. 선행: e6. 외부 DNS/CDN 상태에 달려 판정하지 않는다
# test 파드는 E6 이 만든 것(소유 표시 있음)이어야 한다. E7 의 정책 client 는 tls-test 만 고르므로 test 파드를 건드리지 않는다.
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_l7
require_book_test_pod
owned_delete -n "$NS_BOOK" cnp
require_no_foreign_cnp "$NS_BOOK"
owned_apply -n "$NS_BOOK" -f "$M/fqdn-policy.yaml"
kubectl -n "$NS_BOOK" wait --for=condition=Ready pod/test --timeout=60s

step "허용, 직접 접근, 허용 IP 로 돌려서 접근"
kubectl -n "$NS_BOOK" exec test -- sh -c '
  sleep 5
  curl -sS -I -m5 -o /dev/null -w "cilium.io %{http_code}\n" https://cilium.io
  curl -sS -I -m5 -o /dev/null -w "isovalent.com %{http_code}\n" https://isovalent.com; echo "exit=$?"
  ip=$(dig +short cilium.io A | grep -m1 -E "^[0-9.]+$")
  dig +short cilium.io A; dig +short isovalent.com A
  curl -sS -m5 -o /dev/null -w "resolve 우회 %{http_code} %{remote_ip}\n" --resolve "isovalent.com:443:$ip" https://isovalent.com; echo "exit=$?"
'
owned_delete -n "$NS_BOOK" cnp fqdn-egress
