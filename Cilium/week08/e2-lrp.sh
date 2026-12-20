#!/usr/bin/env bash
# LAB-08-E2 (쓰기, 끝에서 원복): LRP 전후의 service list 유형 열. 환경 B(kind 5노드). 선행: common/kind/up.sh week08
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_env_b

revert() {
  owned_delete -f "$M/lrp-policy.yaml" -f "$M/lrp-app.yaml" || true
  restore_values lrp
}
trap revert EXIT

step "LRP 켜기"
require_kernel 5.12 CONFIG_BPF_SYSCALL
set_values lrp --set localRedirectPolicies.enabled=true
owned_apply -n default -f "$M/lrp-app.yaml"
kubectl -n default wait --for=condition=Ready pod/lrp-pod pod/lrp-client-same pod/lrp-client-other --timeout=180s
ip="$(kubectl -n default get svc my-service -o jsonpath='{.spec.clusterIP}')"
[[ -n "$ip" ]] || die "ClusterIP 가 비었다"

show() {
  local node
  for node in kind-worker kind-worker2; do
    echo "-- $node 의 에이전트"
    dbg "$node" service list | grep -F -w "$ip" || echo "($ip 항목 없음)"
  done
}
step "정책 전"
show

step "정책 후"
owned_apply -f "$M/lrp-policy.yaml"
redirected() { dbg kind-worker service list | grep -F -w "$ip" | grep -q LocalRedirect; }
wait_for 60 redirected || echo "LocalRedirect 가 보이지 않는다"
show
dbg kind-worker lrp list
kubectl -n default get pod lrp-pod -o wide

step "노드 두 곳의 클라이언트"
for p in lrp-client-same lrp-client-other; do
  rc=0
  code="$(kubectl -n default exec "$p" -- curl -m 3 -s -o /dev/null -w '%{http_code}' "http://$ip")" || rc=$?
  echo "$p -> code=$code exit=$rc"
done
