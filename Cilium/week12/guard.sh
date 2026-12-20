# week12 공용 가드(환경 A, cilium-lab k3s 노드 1대). lib-week.sh가 common/lib.sh 다음에 source 한다.
#
# 이 파일은 클러스터를 바꾸지 않고 읽기만 한다. 대상 식별(VM, context, 노드 1대, k3s 버전)은 common/lib.sh의
# require_context가 맡고, 여기서는 에이전트 상태와 정책 집행 모드, 이미지 고정값, 공유용 로그 경고를 더한다.
# 소유 표시(cilium-w12)는 common/ownership.sh의 owned_require가 읽는 주석 study-labs.dev/owner 이다.

# nicolaka/netshoot v0.14 digest는 week05/extra/manifests/pods.yaml에서 가져온 값이다.
# 이번에 레지스트리에서 다시 확인하지 않았고, arm64 VM에서 받아지는지도 실행 전에는 미확인이다.
W12_NETSHOOT_IMAGE='nicolaka/netshoot:v0.14@sha256:7f08c4aff13ff61a35d30e30c5c1ea8396eac6ab4ce19fd02d5a4b3b5d0d09a2'
# busybox는 태그만 고정한다(digest 미확인). 서버 Pod의 httpd 두 개가 이 이미지를 쓴다.
W12_BUSYBOX_IMAGE='busybox:1.36'

# 에이전트가 하나 이상 Ready이고 정책 집행 모드가 default인지 본다(본문은 default 모드를 전제한다).
# enable-policy 키가 설정 맵에 없으면 에이전트 기본값(default)으로 보고 통과한다. 키 이름은 v1.20.5 문서의 플래그 이름에서 읽었고 실행으로 확인하지 않았다.
require_agent() {
  local ready mode
  ready="$(lab_kube -n kube-system get ds cilium -o jsonpath='{.status.numberReady}')" ||
    die "kube-system의 ds/cilium을 읽지 못했다. Cilium이 설치된 cilium-lab인지 확인한다"
  [[ "${ready:-0}" -ge 1 ]] || die "Ready인 cilium 에이전트가 없다(numberReady=${ready:-0}). cilium status --wait 로 확인한다"
  mode="$(lab_kube -n kube-system get cm cilium-config -o jsonpath='{.data.enable-policy}')" ||
    die "cilium-config를 읽지 못했다"
  case "${mode:-default}" in
    default) ;;
    *) die "정책 집행 모드가 default가 아니다(현재 '$mode'). 이 실습의 표는 default 모드 기준이다" ;;
  esac
}

# 증적 로그는 record가 출력을 그대로 저장한다(common/evidence.sh). 그대로 글, 이슈, 외부 도구에 붙이지 않는다.
# 이 줄은 record가 다시 실행한 안쪽 실행에서만 찍혀 로그 첫머리에 남는다.
evidence_notice() {
  [[ -n "${LAB_RECORDING:-}" ]] || return 0
  echo "# 주의: 이 로그에는 Pod IP, 노드 이름, identity 라벨, Hubble 이벤트가 그대로 들어간다. 공유 전 week12/redact.sh 로 가리고 직접 훑어 본다" >&2
}
