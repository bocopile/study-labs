# week05 k3s 스크립트(환경 A) 공용. common/lib.sh를 먼저 source한다.
#
# 이미지는 kind용 week05/extra/manifests/pods.yaml과 같은 태그와 digest다.
# 이 digest는 extra 매니페스트에서 가져왔고 이번에 레지스트리에서 다시 확인하지 않았다(arm64 VM에서 받아지는지는 실행 전 미확인).
NETSHOOT_IMAGE='nicolaka/netshoot:v0.14@sha256:7f08c4aff13ff61a35d30e30c5c1ea8396eac6ab4ce19fd02d5a4b3b5d0d09a2'

step() { printf '\n== %s\n' "$*"; }

# 읽기 전용 스크립트의 선행 확인. LAB_OWNER가 설정된 뒤에 부른다.
# 이름이 같은 다른 Pod에 exec하지 않도록 소유 표시(cilium-w05)까지 확인한다.
require_pods() {
  local pod phase
  for pod in pod-a pod-b; do
    owned_require -n default pod "$pod" || die "$pod 가 없거나 이 실습의 Pod가 아니다. 먼저 bash week05/e1-pods.sh를 실행한다"
    phase="$(lab_kube -n default get pod "$pod" -o jsonpath='{.status.phase}')"
    [[ "$phase" == Running ]] || die "$pod 상태가 Running이 아니다($phase)"
  done
}
