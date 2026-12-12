#!/usr/bin/env bash
# LAB-09-E7 (쓰기, 새 ID): 클러스터 라벨로 원격 Pod 를 고르는 정책의 허용과 차단. 선행: e5
# red 의 nginx Deployment 를 지운다(Service 는 남는다). e5 를 다시 하면 돌아온다.
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_mesh
has green || die "green 이 필요하다"
M="$W09/manifests"

step "red 의 로컬 백엔드 제거, 정책 적용 (정책은 메시로 동기화되지 않아 클러스터마다 적용한다)"
LAB_KUBE_CONTEXT=kind-red owned_delete -n default deployment nginx
for c in $CLUSTERS; do
  [[ "$c" == red ]] && continue
  LAB_KUBE_CONTEXT="kind-$c" owned_apply -n default -f "$M/nginx-policy.yaml"
done
LAB_KUBE_CONTEXT=kind-red owned_apply -n default -f "$M/frontend-policy.yaml" -f "$M/frontend-pod.yaml"
k red -n default wait --for=condition=Ready pod/frontend --timeout=180s
sleep 5   # 정책 반영 대기

probe() {
  local rc=0 code
  code="$(k red -n default exec "$1" -- curl -s -m 3 -o /dev/null -w '%{http_code}' http://nginx)" || rc=$?
  echo "$1 -> code=$code exit=$rc"
}
step "허용/차단"
probe frontend
probe mesh-test
# [예상 - 미검증] frontend 는 200, mesh-test 는 code=000 exit=28. 근거: 책 p195~p196, nginx ingress 정책.
# 틀리면: hubble 없이 볼 곳은 green 에서 kubectl get cnp, cilium-dbg monitor --type drop
