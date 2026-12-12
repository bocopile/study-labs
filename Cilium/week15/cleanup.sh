#!/usr/bin/env bash
# LAB-15 정리 (삭제, 블로그에 별도 LAB ID 없음): 15주차가 만든 것만 지우고 Hubble 값을 변경 전 상태로 복구한다. 클러스터는 common/kind/down.sh
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
for ns in hubble-drop hubble-l7 webshop; do delete_ns "$ns"; done
for key in redact metrics ui relay; do lab_restore_helm "$key"; done
kubectl -n kube-system get deploy
# [예상 - 미검증] Relay와 UI가 실습 이전 설정에 맞는다
