#!/usr/bin/env bash
# LAB-16 복구 (쓰기): e6 이 lab_change_helm 으로 기록해 둔 변경 전 차트와 값으로 Helm 릴리스를 되돌린다. helm rollback 이 안 될 때의 두 번째 경로다.
# 하는 일: 기록(~/.local/state/cilium-lab/<클러스터 UID>/cilium-w16/helm-upgrade.json)의 before 와 현재 릴리스를 대 본다.
#   현재가 before 와 같으면 기록만 지운다. 현재가 e6 직후(after)와 같으면 before 의 차트 버전과 값으로 helm upgrade --reset-values 를 한다.
#   둘 다 아니면(손으로 바꾼 값 등) 아무것도 바꾸지 않고 멈춘다.
# 기록이 없으면 할 일이 없다. 이 스크립트는 클러스터 안의 CRD 를 되돌리지 못한다(CRD 는 e8 의 비교로 본다).
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
require_cluster
lab_restore_helm upgrade
rollout_all
cilium version
helm list -n kube-system --filter cilium
