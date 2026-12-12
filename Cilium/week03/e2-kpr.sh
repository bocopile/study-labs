#!/usr/bin/env bash
# LAB-03-E2 (읽기 전용): kube-proxy 대체는 어떻게 확인하나? 선행: Cilium 설치
source "$(dirname "$0")/../common/lib.sh"
record "$0" "$@"
LAB_OWNER=cilium-w03
require_context
step() { printf '\n== %s\n' "$*"; }

step "설치에 넘긴 값"
helm -n kube-system get values cilium
# [예상 - 미검증] vm/cilium-lab-values.yaml 과 같다

step "에이전트가 보고하는 값"
lab_kube -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status | grep KubeProxyReplacement
# [예상 - 미검증] True

step "KUBE-SERVICES 가 든 iptables 행 수"
sudo iptables-save | awk '/KUBE-SERVICES/ {count++} END {print count+0}'
# [예상 - 미검증] 0. k3s 를 --disable-kube-proxy 로 띄웠다
