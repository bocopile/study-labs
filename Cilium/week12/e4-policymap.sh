#!/usr/bin/env bash
# LAB-12-E4. 정책 맵에서 8080과 9113 항목을 읽을 수 있는가? (환경 A, 읽기 전용. 선행: E1, E2 정책)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
require_setup
require_port_policy

agent cilium-dbg bpf policy get --help
agent cilium-dbg endpoint list | grep -F "$WEB_IP"
ENDPOINT_ID="${1:-}"
if [[ -z "$ENDPOINT_ID" && -t 0 ]]; then
  read -r -p '위 출력의 webserver endpoint 번호: ' ENDPOINT_ID
fi
[[ "$ENDPOINT_ID" =~ ^[0-9]+$ ]] || die "출력에서 번호를 읽어 인자로 전달한다"
agent cilium-dbg bpf policy get "$ENDPOINT_ID" --numeric
