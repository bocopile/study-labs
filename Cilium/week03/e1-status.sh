#!/usr/bin/env bash
# LAB-03-E1 (읽기 전용): 커널과 설치 상태는 어떻게 읽히나? 선행: Cilium 설치
source "$(dirname "$0")/../common/lib.sh"
record "$0" "$@"
LAB_OWNER=cilium-w03
require_context
step() { printf '\n== %s\n' "$*"; }

step "커널 버전과 설정"
uname -r
grep -E 'CONFIG_BPF_SYSCALL=|CONFIG_NET_CLS_BPF=|CONFIG_NET_SCH_INGRESS=|CONFIG_VXLAN=' "/boot/config-$(uname -r)"
# [예상 - 미검증] 5.10 이상이고 네 줄이 =y 또는 =m

step "요건 실패 로그 수"
lab_kube -n kube-system logs ds/cilium -c cilium-agent | grep -c 'requirements failed' || true
# [예상 - 미검증] 0

step "노드와 파드"
lab_kube get nodes
lab_kube get pods -A -o wide
# [예상 - 미검증] 노드는 Ready, 파드는 Running

step "CNI 설정 파일"
sudo ls -l /etc/cni/net.d
sudo grep cniVersion /etc/cni/net.d/05-cilium.conflist
# [예상 - 미검증] 05-cilium.conflist 의 cniVersion 은 1.0.0

step "설치 상태: CLI 요약과 쿠버네티스 객체"
cilium status --wait
lab_kube -n kube-system get daemonset cilium cilium-envoy
lab_kube -n kube-system get deployment cilium-operator
# [예상 - 미검증] Cilium, Operator, Envoy 는 OK, Relay 와 ClusterMesh 는 disabled. DaemonSet Desired 는 1
