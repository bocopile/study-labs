#!/usr/bin/env bash
# LAB-12-E4. 정책 맵에서 8080과 9113 항목을 읽을 수 있는가?
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
require_setup
require_port_policy

agent cilium-dbg bpf policy get --help
agent cilium-dbg endpoint list | grep -F "$WEB_IP"
# [예상 - 미검증] WEB_IP가 있는 행이 한 줄 나오고 첫 열에 endpoint 번호가 있다. 근거: 공개 근거 없음(추론, 출력 형식은 열람하지 못했다). 틀리면: 열 순서가 다르므로 전체 출력에서 번호를 찾는다
ENDPOINT_ID="${1:-}"
if [[ -z "$ENDPOINT_ID" && -t 0 ]]; then
  read -r -p '위 출력의 webserver endpoint 번호: ' ENDPOINT_ID
fi
[[ "$ENDPOINT_ID" =~ ^[0-9]+$ ]] || die "출력에서 번호를 읽어 인자로 전달한다"
agent cilium-dbg bpf policy get "$ENDPOINT_ID" --numeric
# [예상 - 미검증] ingress 방향에서 TCP 8080에 일치하는 허용 항목이 보이고, Pod 출발 identity에 대해서는 TCP 9113에 일치하는 허용 항목이 없다(포트나 프로토콜이 와일드카드인 항목이 9113을 포함하는지 prefix 관련 열과 함께 읽는다). ingress identity 1(host)의 전체 포트 허용 행과 egress 전체 허용 행이 함께 보일 수 있다(소스 읽기: localhost 허용 규칙 합성과 집행하지 않는 방향의 허용 항목). 8080 행은 특정 번호가 아니라 IDENTITY 0과 집계 11~14의 TCP 8080 허용 행으로 보인다(소스 읽기: 이 정책은 출발지를 지정하지 않았다). `--numeric`이 아니면 IDENTITY 칸 대신 라벨이 나온다. 근거: 키에 방향, 프로토콜, 목적지 포트가 있다(v1.20.5 policymap.go), 8080만 허용한 정책, v1.20.5 `bpf_policy_get.go`의 열 `POLICY`, `DIRECTION`, `IDENTITY`, `PORT/PROTO`, `PROXY PORT`, `AUTH TYPE`, `BYTES`, `PACKETS`, `PREFIX`, `COOKIE`(`COOKIE`는 v1.18.17에 없다). 틀리면: 항목 표시 방식이 키와 달라 읽는 법을 따로 봐야 하거나 정책 적용 전이다(정책이 없으면 항목이 비어 있을 수 있다). 항목 수는 예상하지 않는다
