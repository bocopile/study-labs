#!/usr/bin/env bash
# LAB-12-E6. 실습 리소스는 어떻게 정리하나?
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
# [예상 - 미검증] ns 조회는 NotFound이고 cnp 조회에 w12-lab의 정책이 없다. 근거: 네임스페이스 삭제는 안의 리소스를 함께 지운다. 틀리면: Terminating이 길면 잠시 뒤 다시 본다
[[ -z "$remaining" ]] && jq -e 'all(.items[]; .metadata.namespace != "w12-lab")' <<<"$cnps" >/dev/null ||
  die "w12-lab 또는 정책이 남아 있다"
