#!/usr/bin/env bash
# LAB-11-E4 (쓰기: echo 컨테이너와 Pod 1개): 서버 로그에서 Pod 의 출발지는? 선행: common/kind/up.sh week11
source "$(dirname "$0")/../common/kind/lib.sh"
source "$(dirname "$0")/helpers.sh"
record "$0" "$@"
require_context

step "클러스터 밖 echo 서버와 client Pod"
ensure_echo cilium-echo
server="$(ip_of cilium-echo)"
ensure_client
masq_line
pod_ip="$(kubectl get pod client -o jsonpath='{.status.podIP}')"
echo "server=$server pod=$pod_ip node=$(node_ip kind-worker)"

step "접속과 서버 로그"
start="$(since)"
rc=0
kubectl exec client -- curl -s -m 5 -o /dev/null -w '%{http_code}\n' "http://$server:8080" || rc=$?
echo "curl 종료 코드: $rc"
sleep 1
docker logs --since "$start" cilium-echo
