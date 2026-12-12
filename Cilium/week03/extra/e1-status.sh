#!/usr/bin/env bash
# LAB-03-E1 (읽기 전용): 커널과 설치 상태는 어떻게 읽히나? 선행: common/kind/up.sh week03/extra
source "$(dirname "$0")/../../common/kind/lib.sh"
LAB_OWNER=cilium-w03-kind
record "$0" "$@"
require_context

step "커널 버전과 설정 (kind 노드는 VM 커널을 함께 쓴다)"
uname -r
grep -E 'CONFIG_BPF_SYSCALL=|CONFIG_NET_CLS_BPF=|CONFIG_NET_SCH_INGRESS=|CONFIG_VXLAN=' "/boot/config-$(uname -r)"
# [예상 - 미검증] 5.10 이상이고 네 줄이 =y 또는 =m. 틀리면: cilium-agent 로그의 요건 검사 메시지를 본다

step "요건 실패 로그 수"
kubectl -n kube-system logs ds/cilium -c cilium-agent | grep -c 'requirements failed' || true
# [예상 - 미검증] 0

step "CNI 설정 파일 (worker 노드 컨테이너 안)"
docker exec "${CLUSTER_NAME}-worker" sh -c 'ls -l /etc/cni/net.d; grep cniVersion /etc/cni/net.d/05-cilium.conflist'
# [예상 - 미검증] 05-cilium.conflist 가 있다. 다른 설정이 있었다면 *.cilium_bak

step "설치 상태"
cilium status
kubectl -n kube-system get daemonset cilium cilium-envoy
kubectl -n kube-system get deployment cilium-operator
# [예상 - 미검증] Cilium, Operator, Envoy 는 OK, Relay 와 ClusterMesh 는 disabled. 노드 3대라 DaemonSet Desired 는 3
