#!/usr/bin/env bash
# LAB-04-E1. 이 VM의 PodCIDR는 어느 객체에 적혀 있나?
source "$(dirname "$0")/../common/lib.sh"
record "$0" "$@"
require_context

# 명령 목적: 풀 설정이 어디 적혀 있는지 본다
cilium config view | grep -E 'ipam|cluster-pool'
# [예상 - 미검증] ipam cluster-pool, cluster-pool-ipv4-cidr 10.42.0.0/16, cluster-pool-ipv4-mask-size 24. 근거: 설치 때 `ipam.operator.clusterPoolIPv4PodCIDRList`로 준 CIDR 목록과 `clusterPoolIPv4MaskSize`의 차트 기본값 24. 틀리면: 설치 값이 기록과 다르다
# 명령 목적: 노드별 블록이 적힌 객체를 본다
kubectl get ciliumnode -o jsonpath='{range .items[*]}{.metadata.name}{"  "}{.spec.ipam.podCIDRs}{"\n"}{end}'
# [예상 - 미검증] 10.42.0.0/16 안의 /24 하나. 근거: podcidr.go. 틀리면: 이 환경의 블록 크기가 설정과 다르다
# 명령 목적: Host Scope가 읽는 자리(Node의 두 필드와 노드 어노테이션)에 PodCIDR가 있는지 본다
kubectl get node -o jsonpath='{range .items[*]}{.metadata.name}{"  "}{.spec.podCIDR}{"  "}{.spec.podCIDRs}{"  "}{.metadata.annotations.network\.cilium\.io/ipv4-pod-cidr}{"\n"}{end}'
# [예상 - 미검증] `spec.podCIDRs`에 `10.42.x.0/24` 하나가 있다. 근거: k3s가 컨트롤러 매니저에 `allocate-node-cidrs=true`와 기본 `cluster-cidr` 10.42.0.0/16을 넘기고 노드 마스크 기본이 24다(k3s `pkg/daemons/control/server.go`). 어노테이션은 비어 있을 수 있다. `annotateK8sNode`가 꺼져 있으면(차트 기본) 에이전트가 읽지 않으므로 값이 있다는 사실과 에이전트가 쓴다는 판정은 다르다. 틀리면: 셋 다 비어 있으면 이 구성에서는 Kubernetes가 노드 CIDR을 주지 않는 것이고 본문의 k3s 설명이 틀린 것이다. 위 `CiliumNode` 값과 같아도 같은 주체가 쓴 값은 아니다
# 명령 목적: 오퍼레이터가 노드별 오류를 남겼는지 본다(문서 Troubleshooting의 명령)
kubectl get ciliumnodes -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.ipam.operator-status}{"\n"}{end}'
# [예상 - 미검증] `error` 값이 없거나 비어 있다. 근거: 노드가 PodCIDR를 받았고 오퍼레이터는 배정에 성공하면 오류를 비운다(`podcidr.go`). 틀리면: `allocator full`이 있으면 풀이 이 VM에 비해 작게 설치된 것이다
# 명령 목적: 에이전트의 IPAM 줄과 할당된 주소 전체 목록을 본다(IPAM 줄과 Allocated addresses를 출력에서 찾는다)
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status --all-addresses
# [예상 - 미검증] `IPv4: n/254 allocated from <노드 CIDR>`, Allocated addresses에 router, health, 파드. 근거: ipallocator의 크기 계산, AllocateIPs, 문서 출력 예시. 틀리면: m이 256이면 "첫 주소와 끝 주소 제외" 설명이 이 출력에서 성립하지 않는다. health 줄이 없으면 헬스 체크가 꺼진 설치다
