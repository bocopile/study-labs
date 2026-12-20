#!/usr/bin/env bash
# LAB-06-E3 (읽기 전용): Pod IP, EndpointSlice, agent의 service list, 커널 맵(bpf lb list)이 같은 백엔드를 가리키나? 선행: E2
source "$(dirname "$0")/lib-week.sh"
require_lima
record "$0" "$@"
require_env_a
require_setup

step "Pod IP와 EndpointSlice(본문 명령)"
lab_kube -n "$NS" get pods -l app=httpd -o wide
lab_kube -n "$NS" get endpointslices -l kubernetes.io/service-name=httpd -o wide
CIP="$(cip)"
echo "$CIP"

step "agent의 서비스 목록: service list(첫 백엔드는 같은 행, 나머지는 다음 행이라 -A1)"
agent cilium-dbg service list | grep -F -A1 "$CIP" || echo "(ClusterIP가 든 행 없음)"

step "커널 맵 덤프: bpf lb list(슬롯마다 한 행, 행 순서는 정해져 있지 않다)"
agent cilium-dbg bpf lb list | grep -F "$CIP" || echo "(ClusterIP가 든 행 없음)"

step "대조: Pod IP 집합과 service list의 백엔드 집합"
pod_ips() {
  lab_kube -n "$NS" get pods -l app=httpd -o json |
    jq -r '.items[] | select(.metadata.deletionTimestamp == null) | .status.podIP // empty' | sort -u
}
svc_backends() {
  { agent cilium-dbg service list | grep -F -A1 "$CIP" | grep -oE '[0-9]+(\.[0-9]+){3}:80' | cut -d: -f1 |
    grep -vxF "$CIP" | sort -u; } || true
}
PODS="$(pod_ips)"
BACKENDS="$(svc_backends)"
if [[ "$PODS" != "$BACKENDS" ]]; then
  echo "처음 비교에서 다르다. 안정되도록 5초 뒤 한 번 더 읽는다"
  sleep 5
  PODS="$(pod_ips)"
  BACKENDS="$(svc_backends)"
fi
echo "OBSERVED: Pod IP = $(tr '\n' ' ' <<<"$PODS")"
echo "OBSERVED: service list 백엔드 = $(tr '\n' ' ' <<<"$BACKENDS")"
if [[ "$PODS" == "$BACKENDS" ]]; then
  echo "판정: 두 집합이 같다(agent 목록이 현재 Pod IP와 맞는다)"
else
  echo "판정 보류: 계속 다르다. 값을 그대로 둔다. EndpointSlice와 Pod IP를 기준으로 어느 쪽이 stale인지 가른다"
fi
echo "bpf lb list 행 수는 센 값을 비교하지 않는다. 슬롯 0(마스터)과 슬롯 1, 2의 백엔드 주소를 위 Pod IP와 눈으로 맞춘다"
