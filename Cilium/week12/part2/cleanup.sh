#!/usr/bin/env bash
# LAB-12B-E3. 2편 두 실습(LAB-12B-E1, E2)의 공통 정리 (환경 A, 삭제: 소유 표시가 있는 정책 w12-hyphen, w12-invalid. test Pod 라벨은 기록된 원래 값과 Pod UID가 맞을 때만 되돌린다)
source "$(dirname "$0")/../lib-week.sh"
record "$0" "$@"
require_context
owned_require ns "$NS_LAB" || die "앞 글의 w12-lab 네임스페이스가 필요하다"

# 위 두 블록의 정책과 test Pod의 라벨만 되돌린다.
owned_delete -n "$NS_LAB" cnp w12-hyphen w12-invalid
lab_restore_metadata part2-test
remaining="$(lab_kube -n "$NS_LAB" get cnp -o name)"
lab_kube -n "$NS_LAB" get cnp
[[ -z "$remaining" ]] || die "w12-lab에 정책이 남아 있다"
