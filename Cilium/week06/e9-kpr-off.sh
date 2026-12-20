#!/usr/bin/env bash
# LAB-06-E9 (쓰기, 선택, 환경 E): KPR을 끈 대조군. 클러스터 전역 Cilium 설정을 바꾸고 agent와 operator를 다시 시작한 뒤, 같은 관찰(E4~E7)을 하고 원래 값으로 되돌린다.
# 선행: E2, 그리고 E4~E7을 KPR이 켜진 상태에서 한 번 해 본 뒤. 이 스크립트는 같은 실행 안에서 복구까지 한다.
# 설정 변경은 common/settings.sh의 lab_change_helm이 변경 전 Helm 값을 상태 파일에 적고, 복구는 lab_restore_helm이 그 값으로 되돌린다.
# 이 값은 본문의 cilium upgrade --reuse-values --set kubeProxyReplacement=false 와 같은 변경이다(helm upgrade로 같은 값을 준다).
# 중간에 실패하거나 중단돼도 EXIT 처리에서 복구를 시도한다. 그래도 남으면 bash week06/e9-kpr-off.sh --restore 로 다시 복구한다.
# 일회용 VM(cilium-lab-w06)에서 실행하는 것을 권한다. 기본 cilium-lab에서는 LAB06_ALLOW_CLUSTER_CHANGE=yes 가 필요하다.
source "$(dirname "$0")/lib-week.sh"
require_lima
record "$0" "$@"
HERE="$(cd "$(dirname "$0")" && pwd)"

restore_kpr() {
  local dir
  dir="$(lab_state_dir)" || return 1
  if [[ ! -f "$dir/helm-kpr.json" ]]; then
    echo "복구 기록이 없다(바꾼 것이 없거나 이미 복구했다)"
    return 0
  fi
  step "복구: 저장한 Helm 값으로 되돌린다(lab_restore_helm)"
  lab_restore_helm kpr || { echo "복구 보류. 위 메시지를 읽고 helm get values, cilium status를 확인한다. 안 되면 VM을 다시 만든다" >&2; return 1; }
  lab_kube -n kube-system rollout restart ds/cilium deployment/cilium-operator
  lab_kube -n kube-system rollout status ds/cilium --timeout=150s
  cilium status --wait --wait-duration 2m
  cilium config view | grep -E "^kube-proxy-replacement"
}

kpr_off() {
  lab_helm upgrade cilium cilium --repo https://helm.cilium.io --version "$CILIUM_VERSION" \
    --reuse-values --set kubeProxyReplacement=false --wait --timeout 5m
}

if [[ "${1:-}" == --restore ]]; then
  LAB06_EXPECT_KPR=any
  require_env_e
  restore_kpr
  exit
fi

require_env_e
require_setup
CHANGED=0
on_exit() {
  local rc=$?
  trap - EXIT
  if (( CHANGED )); then
    echo "종료 처리: 설정이 바뀐 채라 복구를 시도한다" >&2
    restore_kpr || rc=1
  fi
  exit "$rc"
}
trap on_exit EXIT
trap 'exit 130' INT TERM

step "사전 점검: agent가 API 서버를 127.0.0.1로 직접 보고 있어야 KPR을 꺼도 연결이 유지된다"
HOST="$(lab_kube -n kube-system get ds cilium -o jsonpath='{.spec.template.spec.containers[*].env[?(@.name=="KUBERNETES_SERVICE_HOST")].value}')"
[[ "$HOST" == 127.0.0.1 ]] || die "API 서버 주소가 127.0.0.1이 아니므로 바꾸지 않는다: $HOST"
[[ ! -f "$(lab_state_dir)/helm-kpr.json" ]] || die "이전 복구 기록이 있다. bash week06/e9-kpr-off.sh --restore 를 먼저 한다"

step "변경: kubeProxyReplacement=false (다른 값은 그대로)"
CHANGED=1
lab_change_helm kpr kpr_off
lab_kube -n kube-system rollout restart ds/cilium deployment/cilium-operator
lab_kube -n kube-system rollout status ds/cilium --timeout=150s
cilium status --wait --wait-duration 2m
cilium config view | grep -E "^kube-proxy-replacement|^bpf-lb-sock " || true
echo "cil_sock 프로그램 수(0이어도 grep -c의 종료 코드 1은 실패가 아니다):"
sudo bpftool cgroup tree | grep -c cil_sock || true

step "관찰: E4~E7을 한 번 더(KPR false)"
LAB06_EXPECT_KPR=false bash "$HERE/e4-socket.sh" || echo "관찰 단계가 실패했다(종료 코드 $?). 그래도 복구는 진행한다"
echo "EXPECTED(예측, 실행 결과 아님): 소켓 훅이 없으면 원격 주소(O1)와 getpeername(O5)이 둘 다 ClusterIP, 클라이언트 쪽 lxc의 첫 SYN 목적지도 ClusterIP"

restore_kpr
CHANGED=0
trap - EXIT
echo "복구 확인: KPR은 원래 값이다. 다음: E10 또는 bash week06/cleanup.sh"
