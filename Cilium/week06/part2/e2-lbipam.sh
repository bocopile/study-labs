#!/usr/bin/env bash
# LAB-06B-E2 (쓰기, 환경 E): podinfo를 LoadBalancer로 바꿔 <pending>을 본 뒤 CiliumLoadBalancerIPPool을 만들어 주소가 붙는지 본다.
# 클러스터 범위 리소스(풀)를 만든다. 다른 풀이 이미 있으면 그 풀이 주소를 줄 수 있으므로 멈춘다. 복구는 part2/cleanup.sh
# 192.0.2.0/24는 문서용 대역이다. 이 스크립트는 그 주소가 클러스터 밖에서 닿는지는 시험하지 않는다.
# 일회용 VM(cilium-lab-w06)에서 실행하는 것을 권한다. 기본 cilium-lab에서는 LAB06_ALLOW_CLUSTER_CHANGE=yes 가 필요하다.
source "$(dirname "$0")/../lib-week.sh"
LAB_OWNER=cilium-w06b
NS=w6b
require_lima
record "$0" "$@"
require_env_e
M="$(cd "$(dirname "$0")" && pwd)/manifests"
require_ready_ns "$NS" study-labs.dev/w6b-ready
owned_require -n "$NS" service podinfo || die "06B-E1의 podinfo Service가 필요하다"

step "사전 점검: 다른 LB IPAM 풀이 없어야 한다(ippools)"
POOLS="$(lab_kube get ciliumloadbalancerippools.cilium.io -o name)" || die "풀 목록을 읽지 못했다(CRD 확인)"
[[ -z "$POOLS" ]] || die "이미 풀이 있다. 그 풀이 주소를 줄 수 있어 이 시험이 흐려진다: $POOLS"

step "podinfo를 LoadBalancer로 바꾼다(풀이 없으므로 EXTERNAL-IP는 <pending>이어야 한다)"
lab_kube -n "$NS" patch service podinfo -p '{"spec":{"type":"LoadBalancer"}}'
lab_kube -n "$NS" get service podinfo

step "풀 w6b-pool 만들기(192.0.2.0/24, allowFirstLastIPs: No, w6b 네임스페이스만)"
owned_apply -f "$M/w6b-pool.yaml"
if ! lab_kube -n "$NS" wait --for=jsonpath='{.status.loadBalancer.ingress}' service/podinfo --timeout=60s; then
  echo "wait가 시간 초과됐다. Service condition을 읽는다" >&2
  lab_kube -n "$NS" get service podinfo -o jsonpath='{.status.conditions}'
  echo
  exit 1
fi

step "관찰: 풀 생성 뒤"
lab_kube -n "$NS" get service podinfo
agent cilium-dbg service list | grep -A2 '192\.0\.2\.' || echo "(192.0.2. 항목 없음)"
echo "EXPECTED(예측, 실행 결과 아님): 전에는 <pending>, 뒤에는 192.0.2.1~254 안의 주소와 LoadBalancer 항목"
echo "이 주소가 클러스터 밖에서 닿는지는 시험하지 않았다. 도달성은 BGP나 L2 광고가 정하고 10주차에서 다룬다"
echo "정리: bash week06/part2/cleanup.sh"
