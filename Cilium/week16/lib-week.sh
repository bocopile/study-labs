# 16주차 스크립트가 source 한다
source "$(dirname "${BASH_SOURCE[0]}")/../common/kind/lib.sh"
W="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
M="$W/manifests"
# 업그레이드와 롤백에 쓰는 고정 버전 (블로그 LAB-16-E5, E6)
FROM_VERSION=1.19.11
TO_VERSION=1.20.5
NS=w16-restart
PROBES=(client client-x client-l7)
CHART=(cilium --repo https://helm.cilium.io)

need_ns() { owned_require ns "$NS" || die "e3 을 먼저 실행한다"; }
agent_version() { kubectl -n kube-system get ds cilium -o jsonpath='{.spec.template.spec.containers[0].image}' | sed -E 's/.*:v([0-9.]+).*/\1/'; }
now() { kubectl -n "$NS" exec client -- cut -d' ' -f1 /proc/uptime; }
# 모든 probe 의 최근 5개가 200 이어야 측정을 시작한다
baseline() {
  local p i bad
  for p in "${PROBES[@]}"; do
    for i in $(seq 30); do
      bad="$(kubectl -n "$NS" logs "$p" --tail=5 | awk '$2!=200' | wc -l)"
      [[ "$bad" -eq 0 ]] && break
      sleep 2
    done
    [[ "$bad" -eq 0 ]] || die "$p 가 측정 전부터 실패한다"
  done
}
# $1 시작, $2 끝(uptime 초). probe 별 시도, 실패, 최장 무응답 구간(성공 사이 간격). 전역 FAILS_<이름> 에 실패 수
summary() {
  local p line
  for p in "${PROBES[@]}"; do
    line="$(kubectl -n "$NS" logs "$p" | awk -v a="$1" -v b="$2" '
      BEGIN { last = a }
      $1 >= a && $1 <= b { n++; if ($2 == 200) { if ($1 - last > gap) gap = $1 - last; last = $1 } else { f++; c[$2]++ } }
      END { if (b - last > gap) gap = b - last; s = ""; for (k in c) s = s k "x" c[k] " "; printf "%d %d %.2f %s", n, f, gap, s }')"
    read -r n f gap codes <<<"$line"
    printf '%-10s 시도=%s 실패=%s 최장간격=%s초 코드=%s\n' "$p" "$n" "$f" "$gap" "${codes:--}"
    printf -v "FAILS_${p//-/_}" '%s' "$f"
  done
  echo "(간격 0.2초 + 시간 초과 1초의 새 연결 표본이다. 이 해상도보다 짧은 끊김과 기존 연결의 단절은 보지 못한다)"
}
rollout_all() {
  kubectl -n kube-system rollout status ds/cilium --timeout=600s
  kubectl -n kube-system rollout status ds/cilium-envoy --timeout=600s
  kubectl -n kube-system rollout status deploy/cilium-operator --timeout=600s
  cilium status --wait --wait-duration 10m
}
