#!/usr/bin/env bash
# LAB-03-E0 (읽기 전용): CNI 설치 전 노드는 어떻게 보이나? 선행: installCilium=false 로 만든 VM
source "$(dirname "$0")/../common/lib.sh"
record "$0" "$@"
LAB_OWNER=cilium-w03
require_context
step() { printf '\n== %s\n' "$*"; }

[[ -z "$(lab_kube -n kube-system get daemonset cilium --ignore-not-found -o name)" ]] ||
  die "Cilium 이 이미 설치되어 있다. installCilium=false 로 만든 VM 에서 실행한다"

step "노드 상태"
lab_kube get nodes
lab_kube get node "$(hostname -s)" -o jsonpath='{range .status.conditions[?(@.type=="Ready")]}{.status}{" "}{.reason}{" "}{.message}{"\n"}{end}'
# [예상 - 미검증] False KubeletNotReady 이고 메시지에 NetworkPluginNotReady 가 들어 있다

step "파드 상태"
lab_kube get pods -A -o wide
# [예상 - 미검증] 파드 네트워크를 쓰는 CoreDNS 등은 Pending 이다

step "CNI 설정 디렉터리"
sudo ls -l /etc/cni/net.d 2>/dev/null || echo "디렉터리 없음"
# [예상 - 미검증] 05-cilium.conflist 가 없다
