# 13주차 스크립트가 source 한다. common/kind/lib.sh 위에 이 주차에서만 쓰는 함수를 얹는다.
source "$(dirname "${BASH_SOURCE[0]}")/../common/kind/lib.sh"
# common/kind/lib.sh는 소유자를 cilium-<폴더 이름>(cilium-week13)으로 정한다. 5, 7주차와 같이 cilium-w<번호>로 통일한다
LAB_OWNER=cilium-w13
W="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
M="$W/manifests"
NS_LAB=w13; NS_BOOK=w13-book
TABLE_FAIL=0

source "$W/guard.sh"

# 네임스페이스도 생성 시 소유권을 기록한다.
ensure_ns() { owned_namespace "$1"; }
delete_ns() { owned_delete namespace "$1"; }

# 파드가 있는 노드의 cilium 에이전트 파드 이름. 다중 노드라 ds/cilium 은 쓰지 않는다
agent_of() {
  local node
  node="$(kubectl -n "$1" get pod "$2" -o jsonpath='{.spec.nodeName}')"
  kubectl -n kube-system get pod -l k8s-app=cilium --field-selector "spec.nodeName=$node" -o jsonpath='{.items[0].metadata.name}'
}

verdict() {
  [[ $TABLE_FAIL -eq 0 ]] || die "허용/차단 표 불일치 ${TABLE_FAIL}건"
  echo "판정: 허용/차단 표 전부 일치"
}
# $1 네임스페이스, $2 파드, $3 URL
http() { kubectl -n "$1" exec "$2" -- curl -sS -k -o /dev/null -m 2 "$3"; }

# HTTP 상태 코드 한 행. 사용: expect_code <코드 정규식> <설명> <ns> <pod> <curl 인자...>
expect_code() {
  local want="$1" desc="$2" ns="$3" pod="$4" got="" rc i mark=OK
  shift 4
  for i in $(seq 10); do
    rc=0; got="$(kubectl -n "$ns" exec "$pod" -- curl -sS -o /dev/null -m 5 -w '%{http_code}' "$@" 2>/dev/null)" || rc=$?
    [[ "$got" =~ ^($want)$ ]] && break
    sleep 2
  done
  [[ "$got" =~ ^($want)$ ]] || { mark=FAIL; TABLE_FAIL=$((TABLE_FAIL + 1)); }
  printf '%-4s 기대=%-8s 실제=%s(curl=%s) %s\n' "$mark" "$want" "${got:-없음}" "$rc" "$desc"
}
agent_exec() { local a; a="$(agent_of "$1" "$2")"; shift 2; kubectl -n kube-system exec "$a" -c cilium-agent -- "$@"; }
# netshoot Pod 를 kind-worker 에 띄운다(FQDN 캐시는 노드별이라 노드를 고정한다). 사용: probe_pod <이름> <app 라벨>
probe_pod() {
  if [[ -n "$(kubectl -n "$NS_LAB" get pod "$1" --ignore-not-found -o name)" ]]; then
    owned_require -n "$NS_LAB" pod "$1"
  else
    owned_run -n "$NS_LAB" "$1" --image=nicolaka/netshoot:v0.14 --labels "app=$2" --restart=Never \
         --overrides='{"spec":{"nodeSelector":{"kubernetes.io/hostname":"kind-worker"}}}' -- sleep 3600
  fi
  kubectl -n "$NS_LAB" wait --for=condition=Ready "pod/$1" --timeout=180s
}

# Helm 메타데이터에 생성 시 기록한 소유자를 확인한 뒤 같은 버전만 재사용한다.
tls_chart() {
  local name="$1" chart="$2" version="$3" releases
  shift 3
  releases="$(helm -n cert-manager list --all --filter "^$name$" -o json)" || return
  if [[ "$(jq length <<<"$releases")" == 0 ]]; then
    helm -n cert-manager install "$name" "$chart" --version "$version"       --labels "study-labs-owner=$LAB_OWNER" --wait --timeout 5m "$@"
  else
    helm -n cert-manager list --filter "^$name$" --selector "study-labs-owner=$LAB_OWNER" -o json |
      jq -e --arg chart "$name-${version#v}" --arg tagged "$name-$version"         'length == 1 and (.[0].chart == $chart or .[0].chart == $tagged)' >/dev/null ||
      die "$name 릴리스 소유자, 상태 또는 차트 버전이 다르다"
  fi
}

remove_tls_chart() {
  local name="$1" releases owned
  releases="$(helm -n cert-manager list --all --filter "^$name$" -o json)" || return
  [[ "$(jq length <<<"$releases")" != 0 ]] || return 0
  owned="$(helm -n cert-manager list --all --filter "^$name$" --selector "study-labs-owner=$LAB_OWNER" -o json)" || return
  [[ "$(jq length <<<"$owned")" == 1 ]] ||
    { echo "$name 릴리스 소유권 불일치" >&2; return 1; }
  helm -n cert-manager uninstall "$name" --wait
}
