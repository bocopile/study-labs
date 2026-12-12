#!/usr/bin/env bash
# LAB-13-E8 (쓰기, 책 p281~282): 같은 CDN IP 를 쓰면 toFQDNs 를 우회할 수 있다. 선행: e6. 외부 DNS/CDN 상태에 달려 판정하지 않는다
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
ensure_ns "$NS_BOOK"
owned_delete -n "$NS_BOOK" cnp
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
# [예상 - 미검증] cilium.io 성공, isovalent.com 직접은 28, 우회는 응답. 근거: 책 p282("집필 시점에 동작"). 틀리면: CDN 구성이 바뀌었을 수 있다. 두 dig 결과를 남긴다
owned_delete -n "$NS_BOOK" cnp fqdn-egress
