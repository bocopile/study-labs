# 16주차 스크립트가 source 한다
source "$(dirname "${BASH_SOURCE[0]}")/../common/kind/lib.sh"
# common/kind/lib.sh 는 소유자를 cilium-<폴더 이름>(cilium-week16)으로 정한다. 5주차 이후와 같이 cilium-w<번호>로 통일한다
LAB_OWNER=cilium-w16
W="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
M="$W/manifests"
# 업그레이드와 롤백에 쓰는 고정 버전 (블로그 LAB-16-E5, E6, E8)
FROM_VERSION=1.19.11
TO_VERSION=1.20.5
NS=w16-restart
PROBES=(client client-x client-l7)
CHART=(cilium --repo https://helm.cilium.io)
# Cilium CRD 의 스키마 버전 레이블 키. v1.19.11 과 v1.20.5 태그의 pkg/k8s/apis/cilium.io/register.go 에 같은 키가 있다
CRD_VERSION_LABEL=io.cilium.k8s.crd.schema.version

source "$W/guard.sh"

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
# 이 숫자는 "새 연결 표본에서 200 이 아닌 응답과 성공 사이의 공백"이다. 에이전트가 없었던 시간이 아니다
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
  echo "(간격 0.2초 + 시간 초과 1초의 새 연결 표본이다. 최장간격은 에이전트가 없었던 시간이 아니다. 이 해상도보다 짧은 끊김과 기존 연결의 단절은 보지 못한다)"
}
rollout_all() {
  kubectl -n kube-system rollout status ds/cilium --timeout=600s
  kubectl -n kube-system rollout status ds/cilium-envoy --timeout=600s
  kubectl -n kube-system rollout status deploy/cilium-operator --timeout=600s
  cilium status --wait --wait-duration 10m
}
# Cilium CRD(group cilium.io)마다 한 줄: 이름, 스키마 버전 레이블, 버전:served:storage 목록, 스키마 해시 12자(탭 구분, 이름순).
# 값은 CRD 메타데이터와 스키마 해시뿐이고 사용자 리소스의 내용은 읽지 않는다
crd_snapshot() {
  local json name row sum
  json="$(lab_kube get crd -o json)" || return
  while IFS= read -r name; do
    row="$(jq -r --arg n "$name" --arg k "$CRD_VERSION_LABEL" '.items[] | select(.metadata.name == $n)
      | [.metadata.name, (.metadata.labels[$k] // "-"), ([.spec.versions[] | "\(.name):\(.served):\(.storage)"] | join(","))] | @tsv' <<<"$json")" || return
    sum="$(jq -cS --arg n "$name" '.items[] | select(.metadata.name == $n) | [.spec.versions[].schema]' <<<"$json" | sha256sum | cut -c1-12)" || return
    printf '%s\t%s\n' "$row" "$sum"
  done < <(jq -r '.items[] | select(.spec.group == "cilium.io") | .metadata.name' <<<"$json" | LC_ALL=C sort)
}
