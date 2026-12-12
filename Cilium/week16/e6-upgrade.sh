#!/usr/bin/env bash
# LAB-16-E6 (쓰기): preflight 뒤 1.19.11 -> 1.20.5 를 helm 으로 한 단계 올리고 중단 시간을 잰다. 선행: e5, e3
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
need_ns
[[ "$(agent_version)" == "$FROM_VERSION" ]] || die "현재 $(agent_version). $FROM_VERSION 에서 시작한다"
cilium status --wait
t="$(mktemp -d)"; trap 'rm -rf "$t"' EXIT

step "1.20 필수 변경 확인 (proxylib 규칙, v2alpha1 CiliumNodeConfig)"
kubectl get cnp,ccnp -A -o yaml | grep -nE '^\s+(kafka|l7proto|l7):' && die "proxylib 규칙이 있다"
kubectl get ciliumnodeconfigs -A 2>&1 || true
step "값 저장"
helm get values cilium -n kube-system -o yaml > "$t/old-values.yaml"; cat "$t/old-values.yaml"
[[ -s "$t/old-values.yaml" ]] || die "값 파일이 비었다"

step "preflight"
extra=()
if [[ "$(kubectl -n kube-system get cm cilium-config -o jsonpath='{.data.kube-proxy-replacement}')" == true ]]; then
  ep="$(kubectl get endpoints kubernetes -o jsonpath='{.subsets[0].addresses[0].ip} {.subsets[0].ports[0].port}')"
  extra=(--set "k8sServiceHost=${ep% *}" --set "k8sServicePort=${ep#* }")
fi
helm template "${CHART[@]}" --version "$TO_VERSION" -n kube-system --set preflight.enabled=true --set agent=false \
  --set operator.enabled=false ${extra[@]+"${extra[@]}"} > "$t/preflight.yaml"
owned_delete -f "$t/preflight.yaml"
owned_apply -f "$t/preflight.yaml"
kubectl -n kube-system rollout status ds/cilium-pre-flight-check --timeout=600s
kubectl -n kube-system wait --for=condition=Available deploy/cilium-pre-flight-check --timeout=600s
kubectl -n kube-system get ds cilium cilium-pre-flight-check
kubectl -n kube-system get deploy cilium-pre-flight-check
owned_delete -f "$t/preflight.yaml"
# [예상 - 미검증] preflight DaemonSet READY 가 cilium 과 같고 Deployment 1/1. 틀리면: cnp-validator 로그를 보고 업그레이드하지 않는다(set -e 로 멈춘다)

step "helm upgrade (--reuse-values 를 쓰지 않는다)"
baseline
t0="$(now)"; date -u +%H:%M:%S
helm upgrade cilium "${CHART[@]}" --version "$TO_VERSION" -n kube-system -f "$t/old-values.yaml" --set upgradeCompatibility=1.19
rollout_all
date -u +%H:%M:%S
sleep 15
t1="$(now)"
cilium version
[[ "$(agent_version)" == "$TO_VERSION" ]] || die "업그레이드 뒤 버전이 $(agent_version)"
step "집계"
summary "$t0" "$t1"
# [예상 - 미검증] client, client-x 는 실패가 0 에 가깝고 client-l7 은 Envoy 교체 구간에 실패(버전 노트 서문: L7 프록시 경로는 끊긴다). 숫자는 기록만 하고 통과 기준으로 쓰지 않는다
