# 상태는 증적과 분리하고 클러스터 UID를 경로에 넣는다.
lab_state_dir() {
  local uid root
  uid="$(lab_kube get ns kube-system -o jsonpath='{.metadata.uid}')" || return
  [[ "$uid" =~ ^[a-fA-F0-9-]+$ ]] || return 1
  root="$(realpath -m -- "$HOME/.local/state/cilium-lab/$uid/${LAB_OWNER:?실습 소유자 필요}")" || return
  case "$root/" in /mnt/study-labs/*) return 1;; esac
  (umask 077; mkdir -p "$root") || return
  printf '%s\n' "$root"
}

lab_helm() {
  local args=()
  [[ -z "${LAB_KUBE_CONTEXT:-}" ]] || args+=(--kube-context "$LAB_KUBE_CONTEXT")
  helm "${args[@]}" -n kube-system "$@"
}

lab_helm_state() {
  local version values
  version="$(lab_helm list --all --filter '^cilium$' -o json |
    jq -er '.[0].chart | select(startswith("cilium-")) | ltrimstr("cilium-")')" || return
  values="$(lab_helm get values cilium -o json)" || return
  jq -cS -n --arg version "$version" --argjson values "$values" '{version:$version,values:($values // {})}'
}

# $1 복구 키, 나머지는 Cilium Helm 값을 쓰는 명령. 변경 전 값과 변경 직후 값을 기록한다.
lab_change_helm() (
  set -euo pipefail
  umask 077
  local dir state key="$1" before after saved rc=0
  shift
  dir="$(lab_state_dir)" || return
  state="$dir/helm-$key.json"
  exec 9>"$(dirname "$dir")/.lock" || return
  flock -x 9 || return
  before="$(lab_helm_state)" || return
  saved="$before"
  if [[ -f "$state" ]]; then
    [[ "$before" == "$(jq -cS .after "$state")" ]] ||
      { echo "Helm 값이 실습 변경 뒤 달라짐: $state" >&2; return 1; }
    saved="$(jq -cS .before "$state")" || return
  else
    jq -cn --argjson before "$before" '{before:$before,after:$before}' >"$state.tmp" &&
      mv "$state.tmp" "$state" || return
  fi
  "$@" || rc=$?
  after="$(lab_helm_state)" || return
  jq -cn --argjson before "$saved" --argjson after "$after" '{before:$before,after:$after}' >"$state.tmp" &&
    mv "$state.tmp" "$state" || return
  return "$rc"
)

lab_restore_helm() (
  set -euo pipefail
  umask 077
  local dir state current before after chart
  dir="$(lab_state_dir)" || return
  state="$dir/helm-$1.json"
  exec 9>"$(dirname "$dir")/.lock" || return
  flock -x 9 || return
  [[ -f "$state" ]] || return 0
  before="$(jq -cS .before "$state")" || return
  after="$(jq -cS .after "$state")" || return
  current="$(lab_helm_state)" || return
  if [[ "$current" != "$before" ]]; then
    [[ "$current" == "$after" ]] ||
      { echo "현재 Helm 값이 실습 적용값과 달라 복구 보류: $state" >&2; return 1; }
    chart="$(jq -r .version <<<"$before")" || return
    jq -c .values <<<"$before" | lab_helm upgrade cilium cilium --repo https://helm.cilium.io \
      --version "$chart" --reset-values -f - --wait --timeout 5m || return
    [[ "$(lab_helm_state)" == "$before" ]] || return 1
  fi
  rm "$state"
)

# 노드 라벨과 어노테이션처럼 기존 객체에서 실습이 바꾸는 필드 하나를 저장한다.
# 복구 키 [-n 네임스페이스] 리소스 이름 labels|annotations 필드 [새 값]
lab_change_metadata() (
  umask 077
  local dir state live before after scope=()
  dir="$(lab_state_dir)" || return
  state="$dir/meta-$1.json"
  shift
  if [[ "${1:-}" == -n ]]; then
    scope=(-n "$2")
    shift 2
  fi
  exec 9>"$(dirname "$dir")/.lock" || return
  flock -x 9 || return
  live="$(lab_kube "${scope[@]}" get "$1" "$2" -o json)" || return
  before="$(jq -c --arg map "$3" --arg key "$4" '.metadata[$map][$key]' <<<"$live")" || return
  after=null
  [[ $# -lt 5 ]] || after="$(jq -cn --arg value "$5" '$value')" || return
  if [[ -f "$state" ]]; then
    [[ "$(jq -r .uid "$state")" == "$(jq -r .metadata.uid <<<"$live")" &&
      "$(jq -c .after "$state")" == "$before" && "$(jq -c .after "$state")" == "$after" ]] ||
      { echo "기존 복구 기록과 현재 객체가 다름: $state" >&2; return 1; }
    return 0
  fi
  jq -c --arg resource "$1" --arg map "$3" --arg key "$4" --argjson before "$before" --argjson after "$after" \
    '.metadata | {uid,name,namespace,resource:$resource,map:$map,key:$key,before:$before,after:$after}' \
    <<<"$live" >"$state.tmp" && mv "$state.tmp" "$state" || return
  lab_patch_metadata "$1" "$2" "$3" "$4" "$after" "$live"
)

lab_patch_metadata() {
  local patch ns scope=()
  ns="$(jq -r '.metadata.namespace // ""' <<<"$6")" || return
  [[ -z "$ns" ]] || scope=(-n "$ns")
  patch="$(jq -c --arg map "$3" --arg key "$4" --argjson value "$5" \
    '{metadata:{resourceVersion:.metadata.resourceVersion,($map):{($key):$value}}}' <<<"$6")" || return
  lab_kube "${scope[@]}" patch "$1" "$2" --type merge -p "$patch"
}

lab_restore_metadata() (
  local dir state resource name map key uid ns scope=() live current before after
  dir="$(lab_state_dir)" || return
  state="$dir/meta-$1.json"
  exec 9>"$(dirname "$dir")/.lock" || return
  flock -x 9 || return
  [[ -f "$state" ]] || return 0
  read -r resource name map key uid ns < <(jq -r '[.resource,.name,.map,.key,.uid,(.namespace // "-")] | @tsv' "$state")
  [[ "$ns" == - ]] || scope=(-n "$ns")
  live="$(lab_kube "${scope[@]}" get "$resource" "$name" -o json)" || return
  [[ "$(jq -r .metadata.uid <<<"$live")" == "$uid" ]] ||
    { echo "객체가 교체되어 복구 보류: $state" >&2; return 1; }
  current="$(jq -c --arg map "$map" --arg key "$key" '.metadata[$map][$key]' <<<"$live")" || return
  before="$(jq -c .before "$state")" || return
  after="$(jq -c .after "$state")" || return
  if [[ "$current" != "$before" ]]; then
    [[ "$current" == "$after" ]] ||
      { echo "현재 필드가 실습 적용값과 달라 복구 보류: $state" >&2; return 1; }
    lab_patch_metadata "$resource" "$name" "$map" "$key" "$before" "$live" || return
  fi
  rm "$state"
)
