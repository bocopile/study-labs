#!/usr/bin/env bash
# LAB-12-E7. 라벨 값만 다른 Pod를 늘리면 identity가 늘어나는가? (환경 A, 쓰기: w12-id-lab 네임스페이스와 Pod 4개. 정리는 --cleanup)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
selector='io.kubernetes.pod.namespace=w12-id-lab'
count() { lab_kube get ciliumidentity -l "$selector" -o json | jq -e '.items | length'; }

observe() {
  local mode before after_three after_four
  require_agent
  mode="$(lab_kube -n kube-system get cm cilium-config -o jsonpath='{.data.identity-allocation-mode}')"
  [[ "$mode" == crd ]] || die "identityAllocationMode=crd가 필요하다"
  create_lab_namespace "$NS_ID" cilium-w12-id
  before="$(count)"
  echo "처음: $before"
  [[ "$before" == 0 ]] || die "이전 identity가 남아 있다. --cleanup 후 Operator 정리를 기다린다"

  owned_run -n "$NS_ID" p1 --image=busybox:1.36 --restart=Never --labels="app=idtest,run-id=1" -- sleep 3600
  owned_run -n "$NS_ID" p2 --image=busybox:1.36 --restart=Never --labels="app=idtest,run-id=2" -- sleep 3600
  owned_run -n "$NS_ID" p3 --image=busybox:1.36 --restart=Never --labels="app=idtest,run-id=3" -- sleep 3600
  lab_kube -n "$NS_ID" wait --for=condition=Ready pod/p1 pod/p2 pod/p3 --timeout=120s
  sleep 5
  after_three="$(count)"
  echo "라벨 값이 다른 Pod 3개 뒤: $after_three"
  owned_run -n "$NS_ID" p4 --image=busybox:1.36 --restart=Never --labels="app=idtest,run-id=1" -- sleep 3600
  lab_kube -n "$NS_ID" wait --for=condition=Ready pod/p4 --timeout=120s
  sleep 5
  after_four="$(count)"
  echo "p1과 같은 라벨의 Pod p4 뒤: $after_four"
  lab_kube -n "$NS_ID" get ciliumendpoint
}

cleanup() {
  local remaining
  delete_lab_namespace "$NS_ID" cilium-w12-id
  remaining="$(lab_kube get ns "$NS_ID" --ignore-not-found -o name)"
  printf 'w12-id-lab 조회: %s\n' "${remaining:-NotFound}"
  count
  [[ -z "$remaining" ]] || die "$NS_ID 네임스페이스가 남아 있다"
}

case "${1:-}" in
  --cleanup) cleanup ;;
  '') observe ;;
  *) die "사용법: $0 [--cleanup]" ;;
esac
