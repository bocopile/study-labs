#!/usr/bin/env bash
# LAB-10-E4 (쓰기: 정책 1개): L2 정책의 status 와 Lease. 선행: e2
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context
require_env_b

step "정책 적용 (책의 nodeSelector 와 interfaces 를 그대로 쓴다)"
owned_apply -f "$M/l2policy.yaml"
kubectl describe ciliuml2announcementpolicy l2-policy | sed -n '/Status:/,$p'
elected() { [[ -n "$(lease_holder)" ]]; }
wait_for 120 elected || die "Lease 가 생기지 않았다. 노드 라벨, 선택자, 에이전트 로그의 error 를 본다"
kubectl -n kube-system get lease | grep l2announce
