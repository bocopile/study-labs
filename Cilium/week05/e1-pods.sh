#!/usr/bin/env bash
# LAB-05-E1. 테스트 Pod 두 개는 어떻게 만드나?
source "$(dirname "$0")/../common/lib.sh"
record "$0" "$@"
LAB_OWNER=cilium-w05
require_context

# 두 이름 모두 비어 있어야 첫 Pod를 만든다.
existing="$(lab_kube -n default get pod pod-a pod-b --ignore-not-found -o name)"
[[ -z "$existing" ]] || die "pod-a 또는 pod-b가 이미 있다. 이 실습이 만든 Pod라면 cleanup.sh를 먼저 실행한다"
# 명령 목적: 같은 노드에 pod-a, pod-b 생성(단일 노드라 같은 노드에 배치된다)
for p in pod-a pod-b; do
  owned_run -n default "$p" --image=nicolaka/netshoot --restart=Never -- sleep infinity
done
lab_kube -n default wait --for=condition=Ready pod/pod-a pod/pod-b --timeout=120s ||
  die "Pod 준비 실패: kubectl -n default describe pod pod-a pod-b로 ImagePullBackOff 등을 확인한다"
lab_kube -n default get pod pod-a pod-b -o wide
# [예상 - 미검증] 두 Pod가 Running이고 IP가 설치 때 지정한 10.42.0.0/16 안에 있다. 근거: 설치 값. 틀리면: IPAM 설정이 설치 절차와 다르다
# [중지 조건 - 판정 기준이며 예상 결과가 아니다] ImagePullBackOff 또는 120초 시간 초과
