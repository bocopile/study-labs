#!/usr/bin/env bash
# LAB-08-E2 (쓰기, 끝에서 원복): LRP 전후의 service list 유형 열. 선행: e1
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

revert() {
  owned_delete -f "$M/lrp-policy.yaml" -f "$M/lrp-app.yaml" || true
  lab_restore_helm lrp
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
# [예상 - 미검증] 유형 ClusterIP, 백엔드 없음. 근거: my-service selector(app: MyApp)에 맞는 파드가 없다

step "정책 후"
owned_apply -f "$M/lrp-policy.yaml"
redirected() { dbg kind-worker service list | grep -F -w "$ip" | grep -q LocalRedirect; }
wait_for 60 redirected || echo "LocalRedirect 가 보이지 않는다"
show
dbg kind-worker lrp list
kubectl -n default get pod lrp-pod -o wide
# [예상 - 미검증] kind-worker 에서 LocalRedirect 이고 백엔드는 lrp-pod IP:80 하나. 근거: controller.go 의 ServiceMatcher redirect
# [예상 - 미검증] kind-worker2 에는 로컬 백엔드가 없다. 항목 모양은 확인하지 않았으니 기록한다(블로그 단일 노드에는 없는 관찰)

step "노드 두 곳의 클라이언트"
for p in lrp-client-same lrp-client-other; do
  rc=0
  code="$(kubectl -n default exec "$p" -- curl -m 3 -s -o /dev/null -w '%{http_code}' "http://$ip")" || rc=$?
  echo "$p -> code=$code exit=$rc"
done
# [예상 - 미검증] same 은 200. other 는 200 이 아닐 것으로 읽힌다(백엔드는 같은 노드 파드만). 틀리면: 값을 그대로 기록하고 other 노드의 service list 를 본다
