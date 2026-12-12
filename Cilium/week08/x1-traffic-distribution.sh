#!/usr/bin/env bash
# 블로그에 없는 책 시연 (쓰기, 끝에서 원복): Service Traffic Distribution(책 p147~p148). 선행: common/kind/up.sh week08
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

require_kernel 5.10 CONFIG_BPF_SYSCALL
trap 'owned_delete -n default -f "$M/traffic-distribution.yaml"' EXIT
owned_apply -n default -f "$M/traffic-distribution.yaml"
kubectl -n default rollout status deployment/echo --timeout=180s
kubectl -n default wait --for=condition=Ready pod/td-client-a pod/td-client-b --timeout=180s
kubectl -n default get pods -l app.kubernetes.io/name=echo -o wide

# 응답한 파드를 그 파드의 영역으로 바꿔 센다
count() {
  local c pod zone node
  declare -A zones
  while read -r pod node; do
    zones[$pod]="$(kubectl get node "$node" -o jsonpath='{.metadata.labels.topology\.kubernetes\.io/zone}')"
  done < <(kubectl -n default get pod -l app.kubernetes.io/name=echo -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.spec.nodeName}{"\n"}{end}')
  for c in td-client-a td-client-b; do
    echo "-- $c (100회)"
    kubectl -n default exec "$c" -- sh -c 'for i in $(seq 100); do curl -m 2 -s echo:8080 | grep "Request served by" || echo "Request served by FAIL"; done' \
      | while read -r _ _ _ pod; do echo "${zones[$pod]:-FAIL}"; done | sort | uniq -c
  done
}
step "기본"
count
# [예상 - 미검증] 두 영역이 섞여 나온다. 근거: 책 p147

step "trafficDistribution: PreferClose"
kubectl -n default patch svc echo -p '{"spec":{"trafficDistribution":"PreferClose"}}'
hinted() { kubectl -n default get endpointslices -l kubernetes.io/service-name=echo -o yaml | grep -q forZones; }
wait_for 60 hinted || die "EndpointSlice 에 zone 힌트가 없다"
count
# [예상 - 미검증] 각 클라이언트가 자기 영역만 응답받는다(a 는 zone-a). 근거: 책 p148, loadBalancer.serviceTopology=true. 틀리면: helm get values 와 service list 를 본다
