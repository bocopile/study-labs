#!/usr/bin/env bash
# LAB-15 정리 (삭제와 원복, 블로그의 "실습 정리"): 15주차가 만든 것만 지우고 Hubble Helm 값을 변경 전 상태로 되돌린다. 클러스터는 common/kind/down.sh
# 지우는 것은 소유 표시(study-labs.dev/owner=cilium-w15)와 UID 조건이 맞는 객체뿐이다. 블록으로 직접 만든 것(소유 표시 없음)은 건너뛴다.
# 되돌리는 순서는 변경의 역순(redact, metrics, ui, relay)이다. 하나가 실패해도 나머지를 계속하고 끝에서 종료 코드 1로 알린다.
# 되돌리지 않는 것: Exporter 파일 events.log(kind 노드 안에 남고 down.sh 가 노드와 함께 지운다), 블록으로 연 port-forward.
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
require_cluster

RC=0
for ns in hubble-drop hubble-l7 webshop; do delete_ns "$ns" || RC=1; done
for key in redact metrics ui relay; do lab_restore_helm "$key" || RC=1; done

step "남은 것"
kubectl get namespace hubble-drop hubble-l7 webshop 2>&1 || true
kubectl -n kube-system get deploy
(( RC == 0 )) || echo "건너뛰거나 복구하지 못한 것이 있다. 위 메시지를 확인한다" >&2
exit "$RC"
