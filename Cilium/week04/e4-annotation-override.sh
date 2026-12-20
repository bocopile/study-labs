#!/usr/bin/env bash
# LAB-04-E4 (쓰기): 파드 어노테이션이 네임스페이스 어노테이션을 이기나? 두 파드의 차이는 파드 어노테이션 하나뿐이다.
# 선행: e3-install-multipool.sh를 끝낸 일회용 VM lima-cilium-lab-mpool(E3 실행은 필요 없다). 기본 cilium-lab에서는 실행을 거부한다.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
LAB_OWNER=cilium-w04
require_isolated_context mpool deny multi-pool
step() { printf '\n== %s\n' "$*"; }
M="$(cd "$(dirname "$0")" && pwd)/manifests"
NS=acme-corp

step "준비: 두 풀과 acme-pool을 가리키는 네임스페이스(E3에서 이미 만들었다면 같은 소유자라 그대로 쓴다)"
owned_apply -f "$M/acme-pool.yaml" -f "$M/foobar-pool.yaml" -f "$M/acme-namespace.yaml"
lab_kube get ciliumpodippool
echo "네임스페이스 어노테이션: $(lab_kube get namespace $NS -o jsonpath='{.metadata.annotations.ipam\.cilium\.io/ip-pool}')"

step "대조군 control(파드 어노테이션 없음)과 실험군 override(파드 어노테이션 foobar-pool)"
for p in control override; do
  [[ -z "$(lab_kube -n $NS get pod $p --ignore-not-found -o name)" ]] ||
    die "파드 $p 가 이미 있다. IP는 파드를 만들 때만 정해지므로 week04/cleanup.sh 뒤 다시 실행한다"
done
owned_apply -n $NS -f "$M/pod-control.yaml" -f "$M/pod-override.yaml"
lab_kube -n $NS wait --for=condition=Ready pod/control pod/override --timeout=300s || {
  echo "Ready 대기가 실패했다. 이벤트를 읽고 풀 블록 배정이 늦은 것인지 먼저 본다"
  lab_kube -n $NS get events --sort-by=.lastTimestamp | tail -n 10
}

step "관찰: 두 파드의 IP와 풀의 CIDR"
lab_kube -n $NS get pods control override -o wide
acme="$(lab_kube get ciliumpodippool acme-pool -o jsonpath='{.spec.ipv4.cidrs[0]}')"
foobar="$(lab_kube get ciliumpodippool foobar-pool -o jsonpath='{.spec.ipv4.cidrs[0]}')"
c_ip="$(lab_kube -n $NS get pod control -o jsonpath='{.status.podIP}')"
o_ip="$(lab_kube -n $NS get pod override -o jsonpath='{.status.podIP}')"
echo "OBSERVED: control=$c_ip override=$o_ip, acme-pool=$acme foobar-pool=$foobar"

step "관측 요약: 각 IP가 어느 풀 CIDR 안에 있나"
in_pool() { # $1 IP $2 CIDR
  if [[ -z "$1" ]] || ! valid_cidr "$2"; then echo "알 수 없음"; elif ip_in_cidr "$1" "$2"; then echo "안"; else echo "밖"; fi
}
echo "control=${c_ip:-(비어 있음)}: acme-pool $(in_pool "$c_ip" "$acme"), foobar-pool $(in_pool "$c_ip" "$foobar")"
echo "override=${o_ip:-(비어 있음)}: acme-pool $(in_pool "$o_ip" "$acme"), foobar-pool $(in_pool "$o_ip" "$foobar")"
[[ -n "$c_ip" && -n "$o_ip" ]] || echo "IP가 비어 있다. 이벤트를 읽고 몇 분 뒤 다시 본다"
echo "참고: 이 결과는 풀 선택이 격리 장치가 아님을 보이는 것이지 통신 허용을 정하는 것이 아니다(정책은 12주차)"
echo "정리: bash week04/cleanup.sh"
