#!/usr/bin/env bash
# LAB-11-E2 (쓰기: 설정 변경과 재시작, 끝에 되돌린다): 기본 제외 목록은 몇 줄인가? 선행: common/kind/up.sh week11
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_context

step "실행 전 확인: 사용자 지정 목록이 없어야 한다"
kubectl -n kube-system get configmap ip-masq-agent >/dev/null 2>&1 && die "ip-masq-agent ConfigMap 이 있다. 기본 목록 검증이 아니다"
masq_line

trap 'step "복구"; lab_restore_helm nonmasq-list; masq_line' EXIT

step "eBPF masquerade 와 ip-masq-agent 켜기"
apply_cilium nonmasq-list --set bpf.masquerade=true --set ipMasqAgent.enabled=true
masq_line
# [예상 - 미검증] BPF (ip-masq-agent) 로 바뀐다. 근거: 책 p227. 틀리면: 값 미반영 또는 KPR 꺼짐
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg bpf ipmasq list
kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg bpf ipmasq list | grep -cE '^[0-9a-fA-F:.]+/[0-9]+' || true
# [예상 - 미검증] 12줄(기본 11개 + 169.254.0.0/16). IPv6 가 꺼진 kind 라 fe80::/10 은 없다.
# 근거: ipmasq.go 기본 목록과 masqLinkLocal 조건, 책 p227 출력 12줄. 틀리면: 이 버전의 기본 목록이나 조건이 다르다
