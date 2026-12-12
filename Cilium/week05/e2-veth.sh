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
PEER=$(lab_kube -n default exec pod-a -- cat /sys/class/net/eth0/iflink)   # 짝의 인덱스
ip -o link show | awk -F': ' -v i="$PEER" '$1==i {print $2}'
# [예상 - 미검증] 호스트 쪽 이름이 lxc로 시작하고 @if뒤 숫자가 위 ifindex와 같다. 근거: 책 p76, v1.20.5 pkg/datapath/connector/add.go L19(HostInterfacePrefix = "lxc"). 틀리면: 이 환경의 이름 규칙이 책과 다르다(원인은 이 확인만으로 가르지 않는다)
