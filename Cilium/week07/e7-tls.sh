#!/usr/bin/env bash
# LAB-07-E7 (쓰기, 환경 B): TLS Gateway. 인증서는 실행할 때 만들고 끝나면 파일을 지운다. 선행: e6
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b
require_lab_ns
require_gatewayclass

command -v openssl >/dev/null || blocked "openssl 이 없다"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

step "임시 CA 와 와일드카드 인증서"
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj "/CN=w07-lab-ca" \
  -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign" \
  -keyout "$tmp/ca.key" -out "$tmp/ca.crt" 2>/dev/null
openssl req -newkey rsa:2048 -nodes -subj "/CN=*.cilium.rocks" -keyout "$tmp/tls.key" -out "$tmp/tls.csr" 2>/dev/null
printf 'subjectAltName=DNS:*.cilium.rocks\nextendedKeyUsage=serverAuth\n' > "$tmp/ext"
openssl x509 -req -days 1 -in "$tmp/tls.csr" -CA "$tmp/ca.crt" -CAkey "$tmp/ca.key" -CAcreateserial \
  -extfile "$tmp/ext" -out "$tmp/tls.crt" 2>/dev/null
kubectl -n "$NS" create secret tls demo-cert --key="$tmp/tls.key" --cert="$tmp/tls.crt" \
  --dry-run=client -o yaml | owned_apply -n "$NS" -f -

step "TLS Gateway"
owned_apply -n "$NS" -f "$M/tls-gateway.yaml"
wait_for 90 programmed tls-gateway || { kubectl -n "$NS" describe gateway tls-gateway; die "PROGRAMMED 안 됨"; }
kubectl -n "$NS" get gateway tls-gateway
kubectl -n cilium-secrets get secrets -l secretsync.cilium.io/owning-secret-name=demo-cert

step "호스트 이름이 있는 접속과 IP 직접 접속"
ip="$(gw_ip tls-gateway)"
curl -s --max-time 5 -o /dev/null -w 'host-name: %{http_code}\n' --cacert "$tmp/ca.crt" \
  --resolve "bookinfo.cilium.rocks:443:$ip" https://bookinfo.cilium.rocks/details/1 || echo "exit=$?"
rc=0
curl -s --max-time 5 -o /dev/null -w 'ip-only: %{http_code}\n' --cacert "$tmp/ca.crt" "https://$ip/details/1" || rc=$?
echo "ip-only exit=$rc"
