#!/usr/bin/env bash
# LAB-03-E3 (쓰기): 파드 IP, ClusterIP, 서비스 DNS 이름 접근. 선행: Cilium 설치
source "$(dirname "$0")/../common/lib.sh"
record "$0" "$@"
LAB_OWNER=cilium-w03
require_context
step() { printf '\n== %s\n' "$*"; }
M="$(cd "$(dirname "$0")" && pwd)/manifests"

step "샘플 앱 배포 (재실행해도 같은 결과)"
owned_apply -n default -f "$M/nginx-deployment.yaml" -f "$M/netshoot-client-pod.yaml" -f "$M/nginx-service.yaml"
lab_kube -n default rollout status deployment/nginx-deployment --timeout=180s
lab_kube -n default wait --for=condition=Ready pod/netshoot-client --timeout=180s
lab_kube -n default get pods,endpointslices -o wide
# [예상 - 미검증] 두 파드가 같은 노드에 있고 IP 는 10.42.0.0/16 안이다

step "세 경로 접근"
pod_ip="$(lab_kube -n default get pod -l app.kubernetes.io/name=nginx -o jsonpath='{.items[0].status.podIP}')"
cluster_ip="$(lab_kube -n default get service nginx-service -o jsonpath='{.spec.clusterIP}')"
for target in "$pod_ip" "$cluster_ip" nginx-service; do
  printf '%s -> ' "$target"
  lab_kube -n default exec netshoot-client -- curl --max-time 3 -s -o /dev/null -w '%{http_code}\n' "http://$target"
done
# [예상 - 미검증] 셋 다 200
