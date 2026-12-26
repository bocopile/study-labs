#!/usr/bin/env bash
# 쓰기(Mac 호스트에서 실행): 4주차 일회용 VM을 만든다. VM 안이 아니라 Mac의 터미널에서 쓴다.
# 사용: bash Cilium/vm/create-vm.sh fault|ipam29|mpool
#   fault  cilium-lab-fault  기본 설치 값 그대로(Cilium 설치됨). E6, E8, E9, E7, E10, E11
#   ipam29 cilium-lab-ipam29 installCilium=false. E2는 e2-install-small-pool.sh 로 설치한다
#   mpool  cilium-lab-mpool  installCilium=false. E3, E4는 e3-install-multipool.sh 로 설치한다
# VM을 지우지 않는다. 같은 이름이 있으면 멈춘다. 메모리 때문에 켜져 있는 다른 cilium-lab* VM은 멈춘다(디스크는 남는다).
set -euo pipefail
die() { echo "중단: $*" >&2; exit 1; }

[[ "$(uname -s)" == Darwin ]] || die "Mac 호스트에서 실행한다(VM 안에서는 실행하지 않는다)"
command -v limactl >/dev/null || die "limactl 이 없다"
[[ $# -eq 1 ]] || die "사용: bash Cilium/vm/create-vm.sh fault|ipam29|mpool"

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
yaml="$repo/Cilium/vm/cilium-lab.yaml"
[[ -r "$yaml" ]] || die "VM 정의를 읽을 수 없다: $yaml"

case "$1" in
  fault)  name=cilium-lab-fault;  params=();                                next="bash week04/e6-pod-release.sh" ;;
  ipam29) name=cilium-lab-ipam29; params=(--param installCilium=false);     next="bash week04/e2-install-small-pool.sh" ;;
  mpool)  name=cilium-lab-mpool;  params=(--param installCilium=false);     next="bash week04/e3-install-multipool.sh" ;;
  *) die "알 수 없는 종류: $1 (fault, ipam29, mpool 중 하나)" ;;
esac

if limactl list -q | grep -qx "$name"; then
  echo "이미 있는 VM: $name" >&2
  limactl list "$name" >&2
  die "지우지 않는다. 쓰던 VM이면 'limactl start $name'. 새로 만들려면 직접 'limactl delete -f $name' 뒤 다시 실행한다(VM 안의 상태와 증적이 함께 없어진다)"
fi

# 메모리 때문에 켜져 있는 다른 실습 VM은 멈춘다.
while read -r other status; do
  [[ "$other" == cilium-lab* && "$status" == Running ]] || continue
  echo "멈춤: $other (메모리 확보. 'limactl start $other' 로 다시 켠다)"
  limactl stop "$other"
done < <(limactl list --format '{{.Name}} {{.Status}}')

cd "$repo"
echo "생성: $name ${params[*]:-}"
limactl start --name="$name" --tty=false ${params[@]+"${params[@]}"} Cilium/vm/cilium-lab.yaml

cat <<EOF

다음(Mac):
  limactl shell $name
VM 안:
  cd /mnt/study-labs/Cilium
  export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
  $next
Grafana(Cilium이 설치된 VM): http://localhost:3000   (installCilium=false 는 Cilium 설치 뒤 bash common/install-monitoring.sh)
EOF
