#!/usr/bin/env bash
# LAB-04-E6 (지시서 LAB 03, 쓰기, 파드 하나): 파드를 만들고 지우면 IP를 받고 돌려주나? 전후의 IPv4 줄 n과 점유 목록으로 본다.
# 선행: cluster-pool VM(cilium-lab-fault 또는 cilium-lab-ipam29). 기본 cilium-lab은 LAB04_BASE_VM_CONTROL=yes일 때 대조군으로만 쓴다.
# 상태: NOT RUN. 출력은 OBSERVED(관측한 값)와 명령 출력만 낸다. 해석은 읽는 사람이 한다.
source "$(dirname "$0")/../common/lib.sh"
source "$(dirname "$0")/guard.sh"
[[ "$(hostname -s)" == lima-* ]] || die "Lima VM 안에서 실행한다"
record "$0" "$@"
LAB_OWNER=cilium-w04
NGINX_IMAGE="${NGINX_IMAGE:-nginx:1.27.5}"
step() { printf '\n== %s\n' "$*"; }
require_cluster_pool_vm allow-control
NS=w04-ipam
POD=ip-release

alloc_list() { lab_kube -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg status --all-addresses | sed -n '/Allocated addresses/,$p'; }

step "기준선(변수를 바꾸기 전): 에이전트의 IPv4 줄과 점유 목록"
line="$(ipam_line)" || die "IPAM 줄을 읽지 못했다. 원인은 바로 위 메시지에 있다"
read -r n0 m cidr <<<"$line"
(( m - n0 >= 2 )) || die "남는 칸이 $(( m - n0 ))개라 파드 한 개 실험도 여유가 없다. 다른 VM을 쓴다"
echo "OBSERVED: IPv4: $n0/$m allocated from $cidr"
alloc_list

step "변수 1개: 파드 1개를 만든다(이름 $POD, 네임스페이스 $NS)"
[[ -z "$(lab_kube -n "$NS" get pod "$POD" --ignore-not-found -o name 2>/dev/null)" ]] ||
  die "파드 $POD 가 이미 있다. week04/cleanup.sh 뒤 다시 실행한다"
owned_namespace "$NS"
owned_run -n "$NS" "$POD" --image="$NGINX_IMAGE" --restart=Never
lab_kube -n "$NS" wait --for=condition=Ready "pod/$POD" --timeout=180s
ip="$(lab_kube -n "$NS" get pod "$POD" -o jsonpath='{.status.podIP}')"
n1="$(ipam_n)" || die "파드를 만든 뒤 IPAM 줄을 읽지 못했다"
echo "OBSERVED: podIP=$ip, IPv4 n=$n1 (기준선 n0=$n0)"
alloc_list
list="$(alloc_list)"
if grep -qF -- "$ip" <<<"$list"; then listed=있음; else listed=없음; fi
echo "관측: n0=$n0 n1=$n1, 점유 목록에 $ip $listed"

step "삭제: 파드 1개를 지우고 n이 기준선으로 돌아오는지 90초까지 본다"
w04_delete -n "$NS" pod "$POD" || echo "경고: 파드 $POD 삭제 요청이 실패했다. 아래 관측은 삭제 뒤의 값이 아니다. bash week04/cleanup.sh 로 지운다" >&2
n2=-1
for _ in $(seq 1 18); do
  n2="$(ipam_n)" || n2=-1   # 읽지 못한 회차는 -1(읽지 못함)로 두고 다시 읽는다
  (( n2 == n0 )) && break
  sleep 5
done
echo "OBSERVED: 삭제 뒤 IPv4 n=$([[ $n2 -ge 0 ]] && echo "$n2" || echo '읽지 못함') (n0=$n0)"
alloc_list
echo "관측: n0=$n0 n1=$n1 n2=$([[ $n2 -ge 0 ]] && echo "$n2" || echo '읽지 못함')"
echo "정리: bash week04/cleanup.sh"
