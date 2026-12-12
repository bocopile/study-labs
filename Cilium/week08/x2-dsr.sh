#!/usr/bin/env bash
# 블로그에 없는 책 시연 (쓰기, 끝에서 원복): DSR 전후 백엔드가 보는 출발지 IP(책 p156~). 선행: common/kind/up.sh week08
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

require_kernel 5.10 CONFIG_BPF_SYSCALL
revert() {
  owned_delete -n default -f "$M/dsr-app.yaml" || true
  lab_restore_helm dsr
}
trap revert EXIT
owned_apply -n default -f "$M/dsr-app.yaml"
kubectl -n default rollout status deployment/whatsmyip --timeout=180s
target="$(node_ip kind-worker2)"   # 백엔드가 없는 노드로 들어간다
ask() {
  docker run --rm --network kind "$NETSHOOT" sh -c \
    "ip -4 -o addr show eth0 | awk '{print \"client\", \$4}'; curl -m 5 -s http://$target:30080 | grep -E '^RemoteAddr' || echo '응답 없음'"
}
echo "kind-worker=$(node_ip kind-worker) kind-worker2=$target"
step "SNAT"
status_line 'Mode'
ask

step "DSR"
set_values dsr --set loadBalancer.mode=dsr
status_line 'Mode|DSR Dispatch Mode'
ask
