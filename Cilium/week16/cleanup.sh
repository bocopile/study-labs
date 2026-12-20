#!/usr/bin/env bash
# LAB-16 정리 (삭제): 실습 네임스페이스와 남은 preflight 객체. 클러스터와 Cilium 버전은 건드리지 않는다. 클러스터는 common/kind/down.sh
# 지우는 것: 소유 표시(study-labs.dev/owner=cilium-w16)와 UID 조건이 맞는 w16-restart 네임스페이스, 렌더한 preflight 객체 중 소유 표시가 있는 것.
# 하나가 실패해도 나머지를 계속하고 끝에서 종료 코드 1 로 알린다.
# 지우지 않는 것: 상태 폴더(~/.local/state/cilium-lab/<클러스터 UID>/cilium-w16)의 변경 전 값, history, CRD 스냅샷과 Helm 변경 기록, 증적 폴더의 로그, sysdump zip.
#   상태 폴더에는 설치 값이 있고 증적 로그에는 주소와 이름이 있으니 공유하지 말고, 필요 없으면 직접 지운다.
# 버전이 1.19.11 로 돌아가야 하면 e8 이나 recover.sh 를 쓴다(이 스크립트는 버전을 바꾸지 않는다).
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
require_cluster
RC=0
owned_delete ns "$NS" || RC=1
if pf="$(helm template "${CHART[@]}" --version "$TO_VERSION" -n kube-system --set preflight.enabled=true --set agent=false --set operator.enabled=false)"; then
  owned_delete -f - <<<"$pf" || RC=1
else
  echo "preflight 를 렌더하지 못했다(차트를 받지 못했을 수 있다). 남은 preflight 객체는 kubectl -n kube-system get ds,deploy 로 직접 본다" >&2
  RC=1
fi
step "남은 것"
kubectl get ns "$NS" 2>&1 || true
kubectl -n kube-system get ds,deploy
if state="$(lab_state_dir 2>/dev/null)" && [[ -f "$state/helm-upgrade.json" ]]; then
  echo "e6 의 Helm 변경 기록이 남아 있다. 시작 상태(1.19.11)로 되돌릴 때만 week16/recover.sh 를 쓴다. 지금 버전: $(agent_version)"
fi
(( RC == 0 )) || echo "건너뛰거나 지우지 못한 것이 있다. 위 메시지를 확인한다" >&2
exit "$RC"
