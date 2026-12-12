#!/usr/bin/env bash
# 블로그에 없는 책 시연 (파드 생성, 끝에서 삭제): netkit(책 p171~). 선행: common/kind/down.sh && common/kind/up.sh week08 kind.yaml values-netkit.yaml
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context

require_kernel 6.8 CONFIG_NETKIT CONFIG_BPF_SYSCALL
cilium config view | grep -E '^datapath-mode' | grep -q netkit \
  || die "netkit 값으로 만든 클러스터가 아니다. common/kind/up.sh week08 kind.yaml values-netkit.yaml"
status_line 'Device Mode|Routing|Masquerading'

trap 'owned_delete -n default -f "$M/traffic-distribution.yaml"' EXIT
owned_apply -n default -f "$M/traffic-distribution.yaml"
kubectl -n default rollout status deployment/echo --timeout=180s
kubectl -n default wait --for=condition=Ready pod/td-client-a --timeout=180s
kubectl -n default exec td-client-a -- curl -m 3 -s echo:8080 | head -1
docker exec kind-worker ip -d link show type netkit
