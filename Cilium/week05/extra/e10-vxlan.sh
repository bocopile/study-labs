#!/usr/bin/env bash
# LAB-05-E10 (읽기 전용, ping 만 만든다): 다른 노드의 Pod 로 가는 ping 한 번을 세 자리에서 동시에 잡는다.
# 선행: common/kind/up.sh week05/extra, week05/extra/pods-remote.sh. 라우팅 모드 tunnel(vxlan).
source "$(dirname "$0")/lib.sh"
source "$(dirname "$0")/remote.sh"
record "$0" "$@"
require_context
require_remote_pods
onnode ip link show cilium_vxlan >/dev/null 2>&1 || die "cilium_vxlan 이 없다. 터널 모드가 아니다"

a="$(pod_ip pod-a)"; c="$(pod_ip pod-c)"
lxc_a="$(host_if pod-a)"
lxc_c="$(NODE=$REMOTE host_if pod-c)"
[[ -n "$lxc_a" && -n "$lxc_c" ]] || die "Pod 의 노드 쪽 장치를 찾지 못했다"
# 바깥 UDP 헤더에서 센 위치: UDP 8 + VXLAN 8 + 안쪽 Ethernet 14 + 안쪽 IPv4 출발 주소 12 = 42, 도착 주소 46
ah="$(ip_hex "$a")"; ch="$(ip_hex "$c")"
inner="udp port 8472 and ((udp[42:4]=$ah and udp[46:4]=$ch) or (udp[42:4]=$ch and udp[46:4]=$ah))"
plain="icmp and host $a and host $c"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

step "pod-a=$a($NODE $lxc_a) -> pod-c=$c($REMOTE $lxc_c)"
capture "$NODE"   "$lxc_a" "$plain" "$tmp/1"
capture "$NODE"   eth0     "$inner" "$tmp/2" -T vxlan
capture "$REMOTE" "$lxc_c" "$plain" "$tmp/3"
kubectl exec pod-a -- ping -c 1 "$c"
wait || true
# 예상(미실행): 1 received, 0% packet loss

step "1. 보내는 노드의 $lxc_a (캡슐화 전)"; cat "$tmp/1.out"
step "2. 보내는 노드의 eth0 (캡슐화 뒤, 바깥과 안쪽)"; cat "$tmp/2.out"
step "3. 받는 노드의 $lxc_c (캡슐을 벗기고 전달)"; cat "$tmp/3.out"
# 예상(미실행): 같은 요청이 세 자리에서 이렇게 보인다(ping 기본 크기 기준)
#   1. 길이  98  <pod-a IP> > <pod-c IP>: ICMP echo request, ttl 64
#   2. 길이 148  <보내는 노드 IP>.<포트> > <받는 노드 IP>.8472: VXLAN, vni <pod-a의 identity>
#      그 안의 길이 98  <pod-a IP> > <pod-c IP>: ICMP echo request, ttl 64
#   3. 길이  98  <pod-a IP> > <pod-c IP>: ICMP echo request, ttl 63
echo "EXPECTED(소스 읽기 기준, 실행 결과 아님): 요청의 안쪽 ttl 은 1과 2에서 64, 3에서 63. 2의 프레임 길이는 바깥이 안쪽보다 50 크다"

step "경로 MTU 를 꽉 채운 ping 과 1바이트 넘긴 ping"
mtu="$(kubectl exec pod-a -- ip route get "$c" | sed -nE 's/.* mtu ([0-9]+).*/\1/p' | head -n 1)"
dev="$(kubectl exec pod-a -- cat /sys/class/net/eth0/mtu)"
echo "OBSERVED: eth0 mtu=$dev, 경로 mtu=${mtu:-속성 없음}"
# 예상(미실행): eth0 mtu=1500, 경로 mtu=1450(Docker 네트워크의 MTU가 1500일 때)
[[ -n "$mtu" ]] || die "경로에 mtu 속성이 없다. week05/e3-route.sh 의 출력을 먼저 본다"
kubectl exec pod-a -- ping -c 1 -M do -s $((mtu - 28)) "$c" || echo "(실패)"
# 예상(미실행): 성공. 경로 MTU가 1450이면 -s 1422다
kubectl exec pod-a -- ping -c 1 -M do -s $((mtu - 27)) "$c" || echo "(실패: 경로 MTU 를 1바이트 넘겼으므로 예상한 결과다)"
# 예상(미실행): Message too long 또는 message too long, mtu=1450 오류와 "(실패: ...)" 줄. 1바이트 넘어서 나가지 못한다
