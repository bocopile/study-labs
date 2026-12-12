#!/usr/bin/env bash
# LAB-07-E4 (읽기 전용): 책의 L2 정책이 어느 노드를 고를 수 있나? 선행: common/kind/up.sh week07
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

step "control-plane 라벨"
kubectl get node -o wide
kubectl get node -l '!node-role.kubernetes.io/control-plane'
# [예상 - 미검증] worker 2대가 후보다. 근거: 책 p117~p118 의 DoesNotExist. 단일 노드 k3s 를 전제한 블로그 예상(후보 없음)과 다르다
# 이 결과는 nodeSelector 통과 여부일 뿐이다. interfaces 조건과 응답은 x1 에서 본다
