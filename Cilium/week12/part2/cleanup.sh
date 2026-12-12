#!/usr/bin/env bash
# 무효한 조합은 `VALID`에 어떻게 보이나? (두 실습의 공통 정리)
source "$(dirname "$0")/../lib-week.sh"
record "$0" "$@"
require_context
owned_require ns "$NS_LAB" || die "앞 글의 w12-lab 네임스페이스가 필요하다"

# 위 두 블록의 정책과 test Pod의 라벨만 되돌린다.
owned_delete -n "$NS_LAB" cnp w12-hyphen w12-invalid
lab_restore_metadata part2-test
remaining="$(lab_kube -n "$NS_LAB" get cnp -o name)"
lab_kube -n "$NS_LAB" get cnp
# [예상 - 미검증] 남은 정책이 없다. 네임스페이스 삭제는 앞 글의 정리 실습을 따른다
[[ -z "$remaining" ]] || die "w12-lab에 정책이 남아 있다"
