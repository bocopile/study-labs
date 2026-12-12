# 공통 증적 저장. LAB_EVIDENCE_DIR로 VM 내부의 다른 절대 경로를 지정할 수 있다.
evidence_dir() {
  local root checkout
  [[ "${LAB_EVIDENCE_DIR:-$HOME}" == /* ]] || { echo "증적 경로는 절대 경로여야 한다" >&2; return 1; }
  root="$(realpath -m -- "${LAB_EVIDENCE_DIR:-$HOME/cilium-lab-evidence}")" || return
  checkout="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)" || return
  case "$root/" in
    /mnt/study-labs/*|"$checkout/"*) echo "증적은 마운트와 저장소 밖에 둔다: $root" >&2; return 1 ;;
  esac
  (umask 077; mkdir -p -- "$root") || return
  [[ -w "$root" ]] || { echo "증적 경로에 쓸 수 없다: $root" >&2; return 1; }
  printf '%s\n' "$root"
}

record() {
  local script="$1" root log rc
  shift
  [[ -n "${LAB_RECORDING:-}" ]] && return 0
  root="$(evidence_dir)" || exit 1
  log="$(mktemp "$root/$(basename "$(dirname "$script")")-$(basename "$script" .sh)-$(date +%Y%m%d-%H%M%S)-XXXXXX.log")" || exit 1
  export LAB_RECORDING=1
  set +e
  {
    printf '# %s %s cilium=%s kernel=%s arch=%s\n' "$(date -Iseconds)" "$(basename "$script")" "$CILIUM_VERSION" "$(uname -r)" "$(uname -m)"
    bash "$script" "$@"
  } 2>&1 | tee "$log"
  local statuses=("${PIPESTATUS[@]}")
  rc=${statuses[0]}
  [[ "${statuses[1]}" == 0 ]] || rc=1
  printf '# exit=%s\n' "$rc" | tee -a "$log" || exit 1
  exit "$rc"
}
