#!/usr/bin/env bash
# LAB-05-E3 (읽기 전용): Pod의 default 경로 다음 홉은 cilium_host의 주소와 같은가? 경로 MTU는 장치 MTU보다 50 작은가?
# 환경 A(k3s cilium-lab). 선행: week05/e1-pods.sh. kind 3노드용 변형은 week05/extra/e3-route.sh(환경 B)다.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
record "$0" "$@"
LAB_OWNER=cilium-w05
require_context
require_pods

step "pod-a의 경로와 eth0"
routes="$(lab_kube -n default exec pod-a -- ip route)"
echo "$routes"
# 예상(미실행): 기본 경로의 via는 cilium_host의 주소, mtu는 1450(기반 MTU 1500에서 터널 50을 뺀 값)
#   default via <cilium_host IP> dev eth0 mtu 1450
#   <cilium_host IP> dev eth0 scope link
link="$(lab_kube -n default exec pod-a -- ip link show eth0)"
echo "$link"
# 예상(미실행): eth0@if<번호> ... mtu 1500. 장치 MTU는 줄지 않고 경로 MTU만 준다

step "호스트의 cilium_host 주소, cilium_host와 cilium_net 상세"
host_addr="$(ip -4 -br addr show dev cilium_host)"
echo "$host_addr"
# 예상(미실행): cilium_host@cilium_net  UP  <위의 via와 같은 IP>/32
ip -d link show cilium_host
ip -d link show cilium_net
# 예상(미실행): 두 장치 모두 veth이고 이름이 cilium_host@cilium_net, cilium_net@cilium_host로 서로를 가리킨다

step "판정 근거(두 값의 비교일 뿐 원인을 확정하지 않는다)"
via="$(awk '$1 == "default" {print $3; exit}' <<<"$routes")"
host_ip="$(awk '{print $3; exit}' <<<"$host_addr")"
host_ip="${host_ip%%/*}"
route_mtu="$(awk '$1 == "default" {for (i = 1; i < NF; i++) if ($i == "mtu") print $(i + 1)}' <<<"$routes")"
dev_mtu="$(sed -nE 's/.* mtu ([0-9]+).*/\1/p' <<<"$link" | head -n 1)"
echo "OBSERVED: default via=${via:-없음} cilium_host inet=${host_ip:-없음}, 경로 mtu=${route_mtu:-속성 없음} eth0 mtu=${dev_mtu:-없음}"
echo "EXPECTED(소스 읽기와 책 서술, 실행 결과 아님): via가 cilium_host 주소와 같고, 터널 모드(기반 MTU 1500)면 경로 mtu가 eth0 mtu보다 50 작다"
if [[ -n "$via" && "$via" == "$host_ip" ]]; then
  echo "판정: default via 주소가 cilium_host의 주소와 같다"
else
  echo "판정 보류: via와 cilium_host 주소가 같지 않거나 비었다. 위 출력을 직접 읽는다"
fi
if [[ -n "$route_mtu" && -n "$dev_mtu" ]]; then
  echo "경로 mtu와 장치 mtu의 차이: $((dev_mtu - route_mtu)) (기반 MTU가 1500이 아니면 절대값은 다르고, 터널 비용 50과 같은지만 본다)"
else
  echo "판정 보류: default 경로에 mtu 속성이 없다"
fi
