#!/usr/bin/env bash
# LAB-11-E5 (쓰기: 설정 변경과 재시작, 캡처 컨테이너. 끝에 되돌린다): 서버가 제외 목록 안이면 응답이 사라지나?
# 선행: e4 가 성공(대조군)
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_context
kubectl -n kube-system get configmap ip-masq-agent >/dev/null 2>&1 && die "사용자 지정 ip-masq-agent 설정이 있다"
docker inspect cilium-echo >/dev/null 2>&1 || die "echo 서버가 없다. e4 를 먼저 한다"

cap_id=
restore() {
  [[ -z "$cap_id" ]] || docker rm -f "$cap_id" >/dev/null
  step "복구"
  lab_restore_helm nonmasq-hang
  [[ "${created_client:-false}" == false ]] || owned_delete pod client
  masq_line
}
trap restore EXIT

step "설정 켜기와 목록 대조"
apply_cilium nonmasq-hang --set bpf.masquerade=true --set ipMasqAgent.enabled=true
list="$(kubectl -n kube-system exec ds/cilium -c cilium-agent -- cilium-dbg bpf ipmasq list)"
echo "$list"
server="$(ip_of cilium-echo)"
# [중지 조건] 서버 IP 가 어느 CIDR 에도 없으면 이 실습은 멈춤을 재현하지 못한다
printf '%s\n' "$list" | python3 -c '
import sys, ipaddress
ip = ipaddress.ip_address(sys.argv[1])
hit = [l.strip() for l in sys.stdin if "/" in l and l[0].isdigit() and ip in ipaddress.ip_network(l.strip())]
print(sys.argv[1], "포함 CIDR:", hit)
sys.exit(0 if hit else 1)' "$server" || die "서버 $server 가 제외 목록에 없다"

step "Pod 를 새로 만들고, 서버 쪽 캡처와 경로 확인"
owned_delete pod client
ensure_client
created_client=true
pod_ip="$(kubectl get pod client -o jsonpath='{.status.podIP}')"
cap_id="$(docker create --name cilium-echo-dump --label "$LABEL" --network container:cilium-echo "$NETSHOOT" \
  tcpdump -i eth0 -nn -l port 8080)"
docker start "$cap_id" >/dev/null
for _ in $(seq 20); do docker logs "$cap_id" 2>&1 | grep -q 'listening on' && break; sleep 1; done
docker run --rm --network container:cilium-echo "$NETSHOOT" ip route get "$pod_ip"
# 서버 쪽에 Pod 대역 경로가 따로 없고 기본 게이트웨이로 나가는지 본다

step "접속"
rc=0
kubectl exec client -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' "http://$server:8080" || rc=$?
echo "curl 종료 코드: $rc"
# [예상 - 미검증] 000, 종료 코드 28. 근거: 책 p228, ipmasq 기본 목록. 틀리면: 서버에 Pod 대역 경로가 있으면 연결이 정상이다
step "서버 캡처 (pod=$pod_ip)"
docker logs "$cap_id" 2>&1
# [예상 - 미검증] 출발지가 Pod IP 인 SYN 과 목적지가 Pod IP 인 SYN-ACK. 근거: 책 p228.
# 틀리면: SYN 없음 / SYN 만 / 둘 다 있고 curl 성공을 구별해 적는다. SYN 이 없으면 중지 조건이다

step "다른 Pod 의 이름 확인 (중지 조건)"
kubectl exec client -- nslookup -timeout=3 kubernetes.default.svc.cluster.local || echo "이름 확인 실패(exit=$?)"
