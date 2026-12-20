#!/usr/bin/env bash
# LAB-09-E8 (쓰기, 새 ID, 관찰): 원격 연결이 끊긴 뒤 cacheTTL 이 지나면 백엔드가 빠지나? 선행: e5
# 상대 클러스터($OTHER: blue, 2개 구성이면 red)의 clustermesh-apiserver 를 0 으로 줄여 끊고, green 에서 관찰한 뒤 되돌린다.
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_mesh
has green || die "green 이 필요하다"

# 상대 풀의 백엔드 수
count() { kn green exec ds/cilium -c cilium-agent -- cilium-dbg shell -- db/show backends | grep -c "$OPOOL" || true; }

# 선행 확인: 끊기 전 백엔드가 0이면 관찰할 것이 없다. 설정을 바꾸기 전에 멈춘다.
# 2개 구성(red green)에서 e7 이 먼저 돌았다면 red 의 nginx 가 지워져 여기서 멈춘다. e8 을 e7 보다 먼저 한다(블로그 순서). e5 를 다시 하면 돌아온다.
before="$(count)"
(( before > 0 )) || die "green 에서 $OTHER 백엔드가 0개다. e5 가 끝났는지, e7 이 $OTHER 의 nginx 를 지우지 않았는지 확인한다(e5 를 다시 하면 돌아온다)"

restore() {
  step "복구"
  if [[ "${scaled:-false}" == true ]]; then
    kn "$OTHER" scale deployment clustermesh-apiserver --current-replicas=0 --replicas="$replicas"
  fi
  LAB_KUBE_CONTEXT=kind-green lab_restore_helm cache-ttl
  restart_cilium green
}
trap restore EXIT

step "green 에 cacheTTL=1m"
LAB_KUBE_CONTEXT=kind-green lab_change_helm cache-ttl cilium --context kind-green upgrade --version "$CILIUM_VERSION" --reuse-values --set clustermesh.cacheTTL=1m
restart_cilium green
cilium --context kind-green clustermesh status --wait

echo "끊기 전 $OTHER 백엔드: $(count)"

step "$OTHER 의 apiserver 중지"
replicas="$(kn "$OTHER" get deployment clustermesh-apiserver -o jsonpath='{.spec.replicas}')"
(( replicas > 0 )) || die "중지하기 전 apiserver가 이미 0개다"
kn "$OTHER" scale deployment clustermesh-apiserver --current-replicas="$replicas" --replicas=0
scaled=true
start=$SECONDS
for t in 15 45 90 150 240; do
  wait_s=$((t - (SECONDS - start)))
  if ((wait_s > 0)); then sleep "$wait_s"; fi   # 시간 경과 자체가 관찰 대상이다
  echo "${t}s 뒤 $OTHER 백엔드: $(count)"
done
kn green exec deployment/clustermesh-apiserver -c kvstoremesh -- clustermesh-apiserver kvstoremesh-dbg status || true
# 예상 결과를 적지 않는다(블로그: "기대값 없음"). 1m 뒤 0 이 되는지, 되지 않으면 그 시각까지의 값을 그대로 기록한다
