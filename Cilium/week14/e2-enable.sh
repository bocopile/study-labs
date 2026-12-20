#!/usr/bin/env bash
# LAB-14-E2 (쓰기, 환경 B): WireGuard 를 켠다. 재시작 중 트래픽이 끊길 수 있다. 선행: e1 의 중지 조건에 걸리지 않음
# 되돌리기: week14/cleanup.sh (이 스크립트가 바꾼 Helm 값만 복구한다. 손 명령으로 바꾼 값은 복구하지 못한다)
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b
modinfo wireguard >/dev/null 2>&1 || grep -q '^CONFIG_WIREGUARD=y' "/boot/config-$(uname -r)" ||
  die "WireGuard 커널 지원을 확인하지 못했다 (e1)"

step "현재 Helm 값 (복구 기준)"
helm -n kube-system get values cilium -o yaml

step "켜기 (차트 기본 type 이 ipsec 이라 wireguard 를 명시한다)"
set_wireguard true || echo "upgrade 또는 rollout 실패. 아래 Pod 상태를 보고 week14/cleanup.sh 로 되돌린다"
kubectl -n kube-system get pods -l k8s-app=cilium
cilium status | mask_pubkey
# 관찰 항목(예상 없음): 모든 Cilium Pod 가 다시 뜨고 status 가 OK 인지. 책 p299 는 에이전트와 operator 재시작을 요구한다
# [중지 조건] CrashLoopBackOff 또는 5분 초과
