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
# [예상 - 미검증] RemoteAddr 는 client 주소가 아니라 노드 쪽 주소. 근거: 책 p156~p157 의 SNAT 경로

step "DSR"
set_values dsr --set loadBalancer.mode=dsr
status_line 'Mode|DSR Dispatch Mode'
ask
# [예상 - 미검증] RemoteAddr 가 client 주소, DSR Dispatch Mode 는 IP option 계열. 근거: kubeproxy-free 문서(native routing 에서 opt)
# 틀리면: 응답이 없으면 반환 패킷(출발지 kind-worker2 IP, 송신 kind-worker)이 도커 브리지에서 버려지는지 client 에서 tcpdump 로 본다. 이 환경의 DSR 왕복은 확인하지 않았다
