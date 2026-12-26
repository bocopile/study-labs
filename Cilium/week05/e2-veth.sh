#!/usr/bin/env bash
# LAB-05-E2. veth 쌍의 인덱스는 어떻게 짝지어지나?
source "$(dirname "$0")/../common/lib.sh"
record "$0" "$@"
require_context
lab_kube -n default get pod pod-a pod-b
for pod in pod-a pod-b; do
  phase="$(lab_kube -n default get pod "$pod" -o jsonpath='{.status.phase}')"
  [[ "$phase" == Running ]] || die "$pod 상태가 Running이 아니다"
done

# 명령 목적: pod-a의 eth0 인덱스와 짝 인덱스, 호스트 쪽 장치 이름 찾기
lab_kube -n default exec pod-a -- cat /sys/class/net/eth0/ifindex   # 이 장치의 인덱스
# 예상(미실행): 숫자 하나. pod-a 안에서 본 eth0의 번호다(아래의 <N>)
PEER=$(lab_kube -n default exec pod-a -- cat /sys/class/net/eth0/iflink)   # 짝의 인덱스
ip -o link show | awk -F': ' -v i="$PEER" '$1==i {print $2}'
# 예상(미실행): lxc<임의 문자열>@if<N>. @if 뒤의 숫자가 위에서 나온 eth0의 번호와 같으면 한 쌍이다
