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

step "요건 실패 로그 수"
lab_kube -n kube-system logs ds/cilium -c cilium-agent | grep -c 'requirements failed' || true

step "노드와 파드"
lab_kube get nodes
lab_kube get pods -A -o wide

step "CNI 설정 파일"
sudo ls -l /etc/cni/net.d
sudo grep cniVersion /etc/cni/net.d/05-cilium.conflist

step "설치 상태: CLI 요약과 쿠버네티스 객체"
cilium status --wait
lab_kube -n kube-system get daemonset cilium cilium-envoy
lab_kube -n kube-system get deployment cilium-operator
