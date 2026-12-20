#!/usr/bin/env bash
# LAB-04-E4 (쓰기): 파드 어노테이션이 네임스페이스 어노테이션을 이기나? 두 파드의 차이는 파드 어노테이션 하나뿐이다.
# 선행: e3-install-multipool.sh를 끝낸 일회용 VM lima-cilium-lab-mpool(E3 실행은 필요 없다). 기본 cilium-lab에서는 실행을 거부한다.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
LAB_OWNER=cilium-w04
require_isolated_context mpool deny
step() { printf '\n== %s\n' "$*"; }
M="$(cd "$(dirname "$0")" && pwd)/manifests"
NS=acme-corp

[[ "$(lab_kube -n kube-system get configmap cilium-config -o jsonpath='{.data.ipam}')" == multi-pool ]] ||
  die "IPAM 모드가 multi-pool이 아니다. e3-install-multipool.sh를 먼저 실행한다"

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
  echo "Ready 대기가 실패했다. 이벤트를 읽고 풀 블록 배정이 늦은 것인지 먼저 본다(판정 보류)"
  lab_kube -n $NS get events --sort-by=.lastTimestamp | tail -n 10
}

step "관찰: 두 파드의 IP와 풀의 CIDR"
lab_kube -n $NS get pods control override -o wide
acme="$(lab_kube get ciliumpodippool acme-pool -o jsonpath='{.spec.ipv4.cidrs[0]}')"
foobar="$(lab_kube get ciliumpodippool foobar-pool -o jsonpath='{.spec.ipv4.cidrs[0]}')"
c_ip="$(lab_kube -n $NS get pod control -o jsonpath='{.status.podIP}')"
o_ip="$(lab_kube -n $NS get pod override -o jsonpath='{.status.podIP}')"
echo "OBSERVED: control=$c_ip override=$o_ip, acme-pool=$acme foobar-pool=$foobar"
echo "EXPECTED(소스상 순서, 실행 결과 아님): control은 acme-pool 대역, override는 foobar-pool 대역"

step "판정 근거"
if [[ -z "$c_ip" || -z "$o_ip" ]]; then
  echo "판정 보류: IP가 비어 있다. 풀을 만든 직후라 에이전트가 foobar-pool 블록을 아직 받지 못했을 수 있다. 이벤트를 읽고 몇 분 뒤 다시 본다"
elif ip_in_cidr "$c_ip" "$acme" && ip_in_cidr "$o_ip" "$foobar"; then
  echo "판정: 파드 어노테이션이 네임스페이스 어노테이션보다 먼저 읽혔다(override만 foobar-pool 대역)"
elif ip_in_cidr "$o_ip" "$acme"; then
  echo "판정: override도 acme-pool 대역이다. 파드 어노테이션이 먼저라는 설명과 맞지 않는다. 어노테이션 철자와 요청 시점을 다시 본다"
else
  echo "판정 보류: 두 IP가 예상한 두 대역 어디에도 맞지 않는다. ipam-default-ip-pool, CiliumNodeConfig, 파드 이벤트를 읽는다"
fi
echo "참고: 이 결과는 풀 선택이 격리 장치가 아님을 보이는 것이지 통신 허용을 정하는 것이 아니다(정책은 12주차)"
echo "정리: bash week04/cleanup.sh"
