#!/usr/bin/env bash
# LAB-16B-E1 (읽기 전용): 에이전트와 오퍼레이터의 메트릭 포트 선언. 선행: common/kind/up.sh week16 (1.20.5)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
tpl='{.spec.template.metadata.annotations}{"\n"}{range .spec.template.spec.containers[*].ports[*]}{.name}{" "}{.containerPort}{"\n"}{end}'
kubectl -n kube-system get ds cilium -o jsonpath="$tpl"
kubectl -n kube-system get deploy cilium-operator -o jsonpath="$tpl"
# [예상 - 미검증] 에이전트에 prometheus 포트와 어노테이션 없음, 오퍼레이터에 9963 과 prometheus.io/*. 틀리면: helm get values
kubectl -n kube-system get cm cilium-config -o yaml | grep -E 'prometheus|hubble-metrics|enable-metrics'
# [예상 - 미검증] operator-prometheus-serve-addr :9963, enable-metrics. prometheus-serve-addr, hubble-metrics-server 는 없음
