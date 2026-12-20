#!/usr/bin/env bash
# LAB-04-E1 (지시서 LAB 01, 02). 이 VM의 IPAM 모드와 PodCIDR는 어느 객체에 적혀 있나?
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
require_context
require_cilium_ready any   # DaemonSet cilium과 에이전트 파드 Ready를 먼저 본다(모드는 이 스크립트가 읽는다)

# LAB 01 명령 목적: 이 클러스터의 IPAM 모드를 설정 맵에서 읽는다
kubectl -n kube-system get cm cilium-config -o jsonpath='{.data.ipam}{"\n"}'
# LAB 02 명령 목적: Node와 CiliumNode의 PodCIDR를 나란히 본다(필드가 다른 객체)
kubectl get nodes -o custom-columns='NODE:.metadata.name,CIDR:.spec.podCIDR,CIDRS:.spec.podCIDRs'
kubectl get ciliumnodes -o custom-columns='NODE:.metadata.name,CIDR:.spec.ipam.podCIDRs'
# 명령 목적: 풀 설정이 어디 적혀 있는지 본다
cilium config view | grep -E 'ipam|cluster-pool'
# 명령 목적: 노드별 블록이 적힌 객체를 본다
kubectl get ciliumnode -o jsonpath='{range .items[*]}{.metadata.name}{"  "}{.spec.ipam.podCIDRs}{"\n"}{end}'
# 명령 목적: Host Scope가 읽는 자리(Node의 두 필드와 노드 어노테이션)에 PodCIDR가 있는지 본다
kubectl get node -o jsonpath='{range .items[*]}{.metadata.name}{"  "}{.spec.podCIDR}{"  "}{.spec.podCIDRs}{"  "}{.metadata.annotations.network\.cilium\.io/ipv4-pod-cidr}{"\n"}{end}'
# 명령 목적: 오퍼레이터가 노드별 오류를 남겼는지 본다(문서 Troubleshooting의 명령)
kubectl get ciliumnodes -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.ipam.operator-status}{"\n"}{end}'
# 명령 목적: 에이전트의 IPAM 줄과 할당된 주소 전체 목록을 본다(IPAM 줄과 Allocated addresses를 출력에서 찾는다)
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status --all-addresses
