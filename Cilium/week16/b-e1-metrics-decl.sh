#!/usr/bin/env bash
# LAB-16B-E1 (읽기 전용): 에이전트와 오퍼레이터의 메트릭 포트 선언. 선행: 1.20.5 클러스터(common/kind/up.sh week16 또는 1편의 e6 이후)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b "$TO_VERSION"
tpl='{.spec.template.metadata.annotations}{"\n"}{range .spec.template.spec.containers[*].ports[*]}{.name}{" "}{.containerPort}{"\n"}{end}'
kubectl -n kube-system get ds cilium -o jsonpath="$tpl"
kubectl -n kube-system get deploy cilium-operator -o jsonpath="$tpl"
kubectl -n kube-system get cm cilium-config -o yaml | grep -E 'prometheus|hubble-metrics|enable-metrics' || echo "해당 키 없음"
