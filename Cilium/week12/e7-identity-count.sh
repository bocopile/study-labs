#!/usr/bin/env bash
# LAB-12-E7. 라벨 값만 다른 Pod를 늘리면 identity가 늘어나는가?
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
selector='io.kubernetes.pod.namespace=w12-id-lab'
count() { lab_kube get ciliumidentity -l "$selector" -o json | jq -e '.items | length'; }

observe() {
  local mode before after_three after_four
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
  # [예상 - 미검증] 개수가 0, 3, 3으로 늘고 ciliumendpoint에서 p1과 p4의 SECURITY IDENTITY 번호가 같고 p2, p3은 서로 다르다. 근거: security label 집합이 identity를 정하고 기본값에서는 거의 모든 Pod 라벨이 identity에 들어간다(책 p251~252, v1.20.5 문서). 이 값이 번호 상한과 어떻게 이어지는지는 추정이며 이 블록은 확인하지 않는다. 틀리면: 개수가 같으면 `run-id`가 identity에서 제외된 설정일 수 있으니 `kubectl -n kube-system exec ds/cilium -- cilium-dbg config view`의 라벨 설정을 먼저 본다. 처음 값이 0이 아니거나 `조회실패`가 나오면 전제가 깨진 것이므로 결과를 읽지 않는다
}

cleanup() {
  local remaining
  delete_lab_namespace "$NS_ID" cilium-w12-id
  remaining="$(lab_kube get ns "$NS_ID" --ignore-not-found -o name)"
  printf 'w12-id-lab 조회: %s\n' "${remaining:-NotFound}"
  count
  # [예상 - 미검증] ns 조회는 NotFound이고 마지막 개수는 바로 0이 아닐 수 있으며 시간이 지난 뒤 줄어든다. 근거: 네임스페이스 삭제는 Pod를 지우고, 사용되지 않는 identity는 Operator의 가비지 컬렉션이 정리한다. 설정값은 v1.20.5 Operator 명령 문서의 `--identity-gc-interval` 기본 15분, `--identity-heartbeat-timeout` 기본 30분이다. 정리는 미사용 확인과 삭제가 여러 순회에 걸쳐 일어날 수 있어 이 값이 삭제 완료 기한은 아니다. 틀리면: 30분 넘게 남으면 Operator 로그와 설정 값을 먼저 본다. 이 실습은 정리 완료 시점을 확인하지 않아도 된다
  [[ -z "$remaining" ]] || die "$NS_ID 네임스페이스가 남아 있다"
}

case "${1:-}" in
  --cleanup) cleanup ;;
  '') observe ;;
  *) die "사용법: $0 [--cleanup]" ;;
esac
