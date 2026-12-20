#!/usr/bin/env bash
# LAB-16-E6 (쓰기): preflight 뒤 1.19.11 -> 1.20.5 를 helm 으로 한 단계 올리고, 그동안의 새 연결 요청 표본을 센다. 선행: e5, e3
# 변경 전 상태 저장(스크립트가 하는 일): (1) Helm 변경 전 차트와 값을 lab_change_helm 이 상태 폴더에 기록한다
#   (~/.local/state/cilium-lab/<클러스터 UID>/cilium-w16/helm-upgrade.json), (2) 변경 전 값 파일(values-before-upgrade.yaml), helm history(history-before-upgrade.json),
#   Cilium CRD 스냅샷(crd-before-upgrade.tsv)을 같은 폴더에 남긴다(권한 700, 저장소 밖). 값 파일에는 설치 값이 있으니 공유하지 않는다.
# 복구 경로: 실패하면 스크립트가 명령을 알려 준다. (1) helm rollback cilium <변경 전 리비전> -n kube-system  (= week16/e8-rollback.sh)
#   (2) bash week16/recover.sh (기록해 둔 변경 전 차트와 값으로 helm upgrade)  (3) 클러스터를 버리고 다시 만든다(common/kind/down.sh 와 up.sh)
# 이 스크립트가 쓰는 helm 은 helm.cilium.io 에서 차트를, 노드는 quay.io 에서 이미지를 받는다(외부 접속)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_env_b "$FROM_VERSION"
need_ns
cilium status --wait
t="$(mktemp -d)"
state="$(lab_state_dir)"
rev_before="$(lab_helm history cilium -o json | jq -r 'map(select(.status == "deployed")) | last | .revision')"
finish() {
  local rc=$?
  rm -rf "$t"
  if (( rc != 0 )); then
    {
      echo "중단(종료 코드 $rc). 복구 경로:"
      echo "  1) helm rollback cilium ${rev_before:-<helm history 로 확인한 번호>} -n kube-system   (또는 bash week16/e8-rollback.sh)"
      echo "  2) bash week16/recover.sh   (기록해 둔 변경 전 차트와 값으로 되돌린다)"
      echo "  3) bash common/kind/down.sh 로 클러스터를 지우고 CILIUM_VERSION=$FROM_VERSION bash common/kind/up.sh week16 으로 다시 만든다"
    } >&2
  fi
  return "$rc"
}
trap finish EXIT
[[ "$(agent_version)" == "$FROM_VERSION" ]] || die "현재 $(agent_version). $FROM_VERSION 에서 시작한다"

step "1.20 필수 변경 확인 (proxylib 규칙, v2alpha1 CiliumNodeConfig)"
policies="$(kubectl get cnp,ccnp -A -o yaml)"   # 조회 실패를 '규칙 없음'으로 읽지 않으려고 파이프 밖에서 받는다
if grep -nE '^\s+(kafka|l7proto|l7):' <<<"$policies"; then die "proxylib 규칙이 있다"; fi
kubectl get ciliumnodeconfigs -A 2>&1 || true
step "변경 전 상태 저장"
helm get values cilium -n kube-system -o yaml >"$t/old-values.yaml"
cat "$t/old-values.yaml"
[[ -s "$t/old-values.yaml" ]] || die "값 파일이 비었다"
(umask 077; cp "$t/old-values.yaml" "$state/values-before-upgrade.yaml")
lab_helm history cilium -o json | jq -c 'map({revision, chart, status, updated})' >"$state/history-before-upgrade.json"
crd_snapshot >"$state/crd-before-upgrade.tsv"
echo "변경 전 리비전=$rev_before, 상태 폴더에 값, history, CRD 스냅샷($(wc -l <"$state/crd-before-upgrade.tsv")줄)을 남겼다"

step "preflight"
extra=()
if [[ "$(kubectl -n kube-system get cm cilium-config -o jsonpath='{.data.kube-proxy-replacement}')" == true ]]; then
  ep="$(kubectl get endpoints kubernetes -o jsonpath='{.subsets[0].addresses[0].ip} {.subsets[0].ports[0].port}')"
  extra=(--set "k8sServiceHost=${ep% *}" --set "k8sServicePort=${ep#* }")
fi
helm template "${CHART[@]}" --version "$TO_VERSION" -n kube-system --set preflight.enabled=true --set agent=false \
  --set operator.enabled=false ${extra[@]+"${extra[@]}"} >"$t/preflight.yaml"
owned_delete -f "$t/preflight.yaml"
owned_apply -f "$t/preflight.yaml"
kubectl -n kube-system rollout status ds/cilium-pre-flight-check --timeout=600s
kubectl -n kube-system wait --for=condition=Available deploy/cilium-pre-flight-check --timeout=600s
kubectl -n kube-system get ds cilium cilium-pre-flight-check
kubectl -n kube-system get deploy cilium-pre-flight-check
owned_delete -f "$t/preflight.yaml"

step "helm upgrade (--reuse-values 를 쓰지 않는다)"
baseline
t0="$(now)"; date -u +%H:%M:%S
# upgradeCompatibility=1.19: 문서는 처음 설치한 버전으로 두라고 한다. v1.20.5 차트에서 이 값을 비교하는 가장 높은 기준은 1.18 이라 비운 것과 같은 렌더로 읽힌다(소스 읽기, e2 가 렌더로 확인한다)
lab_change_helm upgrade lab_helm upgrade cilium "${CHART[@]}" --version "$TO_VERSION" -f "$t/old-values.yaml" --set upgradeCompatibility=1.19
rollout_all
date -u +%H:%M:%S
sleep 15
t1="$(now)"
cilium version
[[ "$(agent_version)" == "$TO_VERSION" ]] || die "업그레이드 뒤 버전이 $(agent_version)"
crd_snapshot >"$state/crd-after-upgrade.tsv"
echo "업그레이드 직후 CRD 스냅샷을 남겼다($(wc -l <"$state/crd-after-upgrade.tsv")줄). e8 이 롤백 뒤와 비교한다"
step "집계"
summary "$t0" "$t1"
