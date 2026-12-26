#!/usr/bin/env bash
# LAB-05-E11 (읽기 전용, ping 만 만든다): 네이티브 라우팅에서 상대 PodCIDR 경로와 노드 사이 패킷을 본다.
# 선행: common/kind/up.sh week05/extra kind.yaml values-native.yaml, week05/extra/pods-remote.sh
source "$(dirname "$0")/lib.sh"
source "$(dirname "$0")/remote.sh"
record "$0" "$@"
require_context
require_remote_pods

step "라우팅 모드"
agent cilium-dbg status --verbose | grep -E 'Routing' -A 2
# 예상(미실행): Routing:  Network: Native   Host: Legacy
if onnode ip link show cilium_vxlan >/dev/null 2>&1; then die "cilium_vxlan 이 있다. 네이티브 모드로 만든 클러스터가 아니다"; fi

a="$(pod_ip pod-a)"; c="$(pod_ip pod-c)"
lxc_a="$(host_if pod-a)"
lxc_c="$(NODE=$REMOTE host_if pod-c)"
[[ -n "$lxc_a" && -n "$lxc_c" ]] || die "Pod 의 노드 쪽 장치를 찾지 못했다"
step "보내는 노드가 pod-c 로 가는 경로, 받는 노드가 pod-a 로 가는 경로"
onnode ip route get "$c"
NODE=$REMOTE onnode ip route get "$a"
# 예상(미실행): 다음 홉이 서로의 노드 IP이고 장치는 eth0이다
#   <pod-c IP> via <kind-worker2 IP> dev eth0 ...
#   <pod-a IP> via <kind-worker IP> dev eth0 ...
step "pod-a 의 경로 MTU"
kubectl exec pod-a -- ip route
# 예상(미실행): 터널 몫 50을 빼지 않으므로 1450이 보이지 않는다. mtu가 표시되면 1500이다(Docker 네트워크의 MTU가 1500일 때)

plain="icmp and host $a and host $c"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
capture "$NODE"   "$lxc_a" "$plain" "$tmp/1"
capture "$NODE"   eth0     "$plain" "$tmp/2"
capture "$REMOTE" "$lxc_c" "$plain" "$tmp/3"
kubectl exec pod-a -- ping -c 1 "$c"
wait || true
step "1. 보내는 노드의 $lxc_a"; cat "$tmp/1.out"
step "2. 보내는 노드의 eth0"; cat "$tmp/2.out"
step "3. 받는 노드의 $lxc_c"; cat "$tmp/3.out"
# 예상(미실행): 세 자리 모두 <pod-a IP> > <pod-c IP> 그대로이고 VXLAN 헤더가 없다. 요청의 ttl은 64, 63, 61
echo "EXPECTED(소스 읽기 기준, 실행 결과 아님): eth0 에서도 Pod IP 가 그대로 보인다. 요청의 ttl 은 1에서 64, 2에서 63, 3에서는 61(Legacy 라서 받는 노드의 커널 라우팅과 cilium_host 프로그램이 한 번씩 줄인다. BPF host routing 이면 62)"
