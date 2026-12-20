#!/usr/bin/env bash
# LAB-12-E6. 실습 리소스는 어떻게 정리하나? (환경 A, 삭제. 소유 표시 cilium-w12와 라벨 study-lab=cilium-w12가 모두 맞고 UID가 같은 w12-lab만 지운다. w12-id-lab은 E7 --cleanup)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
case "${1:-}" in
  --policy-only)
    require_setup
    owned_delete -n "$NS_LAB" cnp webserver-8080-only
    lab_kube -n "$NS_LAB" get cnp
    exit
    ;;
  '') ;;
  *) die "사용법: $0 [--policy-only]" ;;
esac

delete_lab_namespace "$NS_LAB" cilium-w12
remaining="$(lab_kube get ns "$NS_LAB" --ignore-not-found -o name)"
cnps="$(lab_kube get cnp -A -o json)"
printf 'w12-lab 조회: %s\n' "${remaining:-NotFound}"
lab_kube get cnp -A
[[ -z "$remaining" ]] && jq -e 'all(.items[]; .metadata.namespace != "w12-lab")' <<<"$cnps" >/dev/null ||
  die "w12-lab 또는 정책이 남아 있다"
