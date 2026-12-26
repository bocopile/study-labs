#!/usr/bin/env bash
# LAB-05-E6 (읽기 전용, ping 트래픽만 만든다): 같은 노드 ping의 응답 TTL, pod-b 쪽 lxc 캡처, cilium_vxlan 카운터.
# 환경 A(k3s cilium-lab). 선행: week05/e1-pods.sh, 라우팅 모드 tunnel. kind용 변형은 week05/extra/e6-ping.sh(환경 B)다.
# 본문 명령과 같은 순서이고 sleep 3 대신 tcpdump가 대기 상태가 될 때까지 기다린다(최대 15초).
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
record "$0" "$@"
LAB_OWNER=cilium-w05
require_context
require_pods
command -v tcpdump >/dev/null || die "tcpdump가 VM에 없다"
sudo -n true 2>/dev/null || die "tcpdump를 sudo로 암호 없이 실행할 수 없다"
ip link show cilium_vxlan >/dev/null 2>&1 ||
  die "cilium_vxlan 장치가 없다. 라우팅 모드가 tunnel이 아니면 이 실습의 전제가 다르다(bash week05/e4-mode.sh로 Routing 줄을 먼저 본다)"

POD_A_IP="$(lab_kube -n default get pod pod-a -o jsonpath='{.status.podIP}')"
POD_B_IP="$(lab_kube -n default get pod pod-b -o jsonpath='{.status.podIP}')"
PEER_B="$(lab_kube -n default exec pod-b -- cat /sys/class/net/eth0/iflink)"
LXC_B="$(ip -o link show | awk -F': ' -v i="$PEER_B" '$1 == i {print $2}' | cut -d@ -f1)"
[[ -n "$POD_A_IP" && -n "$POD_B_IP" && -n "$LXC_B" ]] || die "Pod IP 또는 pod-b 쪽 호스트 장치를 찾지 못했다"
echo "pod-b 쪽 호스트 장치: $LXC_B"

# 패킷 수는 ip -s link show의 RX와 TX 두 번째 열이다.
vxlan_packets() { ip -s link show cilium_vxlan | awk '/RX:/ {getline; rx = $2} /TX:/ {getline; tx = $2} END {print "rx=" rx " tx=" tx}'; }

step "ping 전 cilium_vxlan 카운터"
ip -s link show cilium_vxlan
before="$(vxlan_packets)"

step "pod-b 쪽 장치($LXC_B) 캡처를 켜고 ping"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
sudo -n timeout 30 tcpdump -lnvi "$LXC_B" -c 4 "icmp and host $POD_A_IP and host $POD_B_IP" >"$tmp/cap" 2>"$tmp/err" &
cap=$!
for _ in $(seq 30); do
  grep -q 'listening on' "$tmp/err" 2>/dev/null && break
  sleep 0.5
done
grep -q 'listening on' "$tmp/err" || die "tcpdump가 대기 상태가 되지 않았다: $(cat "$tmp/err")"
ping_out="$(lab_kube -n default exec pod-a -- ping -c 2 "$POD_B_IP")"
echo "$ping_out"
# 예상(미실행): 응답 두 줄 모두 ttl=63, 손실 0%
#   64 bytes from <pod-b IP>: icmp_seq=1 ttl=63 time=.. ms
wait "$cap" || echo "캡처가 4개를 채우지 못하고 끝났다(30초 제한)"
cat "$tmp/cap" "$tmp/err"
# 예상(미실행): ICMP 패킷 네 개(요청 2, 응답 2). UDP 8472나 VXLAN 헤더는 없다
#   요청 <pod-a IP> > <pod-b IP>: ICMP echo request   ttl 63(보내는 쪽 lxc에서 이미 1 줄었다)
#   응답 <pod-b IP> > <pod-a IP>: ICMP echo reply     ttl 64(pod-b가 막 보낸 값)

step "ping 후 cilium_vxlan 카운터"
ip -s link show cilium_vxlan
after="$(vxlan_packets)"
# 예상(미실행): RX, TX의 packets 값이 ping 전과 같다. 같은 노드라 터널 장치를 지나지 않는다

step "판정 근거"
ttls="$(grep -oE 'ttl=[0-9]+' <<<"$ping_out" | sort -u | tr '\n' ' ' || true)"
echo "OBSERVED: 응답 ${ttls:-ttl 없음}, cilium_vxlan 전 $before 후 $after"
echo "EXPECTED(소스 읽기 기준, 실행 결과 아님): 응답 ttl=63, 캡처에 터널 헤더 없는 ICMP 네 줄, cilium_vxlan 카운터 증가 없음"
if [[ "$before" == "$after" ]]; then
  echo "판정: cilium_vxlan의 패킷 카운터가 변하지 않았다(장치 전체 카운터라 다른 트래픽이 섞이지 않은 경우의 해석)"
else
  echo "판정 보류: cilium_vxlan 카운터가 변했다. 다른 트래픽이 섞였는지 먼저 본다"
fi
echo "TTL이 줄어든 분기는 이 출력으로 가르지 못한다. 캡처는 전달을 보이며 송신 쪽 프로그램 실행의 증거가 아니다"
