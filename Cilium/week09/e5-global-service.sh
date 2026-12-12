#!/usr/bin/env bash
# LAB-09-E5 (쓰기, 새 ID): global service 응답 분포와 affinity=local 전환. 선행: e4
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_mesh
has green || die "green 이 필요하다"
M="$W09/manifests"

restore_affinity() {
  local c rc=0
  for c in $CLUSTERS; do LAB_KUBE_CONTEXT="kind-$c" lab_restore_metadata affinity || rc=1; done
  return "$rc"
}
restore_scale() {
  [[ "${scaled:-false}" == false ]] ||
    k green -n default scale deployment nginx --current-replicas=0 --replicas="$original_replicas"
}
trap 'rc=0; restore_scale || rc=1; restore_affinity || rc=1; (( rc == 0 )) || exit "$rc"' EXIT
step "모든 클러스터에 같은 이름의 global Service 와 시험 Pod"
for c in $CLUSTERS; do
  LAB_KUBE_CONTEXT="kind-$c" owned_apply -n default -f "$M/global-service.yaml" -f "$M/test-client.yaml"
  LAB_KUBE_CONTEXT="kind-$c" lab_change_metadata affinity service nginx annotations service.cilium.io/affinity
  k "$c" -n default rollout status deployment/nginx --timeout=180s
  k "$c" -n default wait --for=condition=Ready pod/mesh-test --timeout=180s
done
sleep 10   # 원격 백엔드 전파 대기. 분포가 로컬뿐이면 다시 실행한다

# $1 클러스터. 30번 요청해 응답한 노드별 횟수를 낸다
hits() {
  echo "-- $1 에서 30회"
  k "$1" -n default exec mesh-test -- sh -c 'for i in $(seq 30); do curl -s -m 3 nginx || echo FAIL; echo; done' |
    sed 's/<[^>]*>//g' | grep . | sort | uniq -c
}

step "affinity 없음"
hits green
# [예상 - 미검증] 모든 클러스터의 워커 이름이 섞인다. 근거: 책 p189. 틀리면: global 어노테이션, clustermesh status

step "green 에만 affinity=local"
LAB_KUBE_CONTEXT=kind-green lab_restore_metadata affinity
LAB_KUBE_CONTEXT=kind-green lab_change_metadata affinity service nginx annotations service.cilium.io/affinity local
sleep 5
hits green
# [예상 - 미검증] green-* 만. 근거: 책 p190~p191. 틀리면: kubectl --context kind-green get svc nginx -o yaml

step "green 의 백엔드를 0 으로"
original_replicas="$(k green -n default get deployment nginx -o jsonpath='{.spec.replicas}')"
k green -n default scale deployment nginx --current-replicas="$original_replicas" --replicas=0
scaled=true
k green -n default wait --for=delete pod -l app.kubernetes.io/name=nginx --timeout=120s
sleep 5
hits green
# [예상 - 미검증] green-* 이 없고 원격 클러스터의 워커만. 근거: 블로그 affinity 표(Active 로컬이 0이면 원격 추가)

step "green 복구 후 $OTHER 에는 affinity 가 없다"
restore_scale
scaled=false
k green -n default rollout status deployment/nginx --timeout=180s
sleep 5
hits "$OTHER"
# [예상 - 미검증] 여러 클러스터가 섞인다. 근거: 책 p192, 설정은 붙인 클러스터에만 영향
restore_affinity
