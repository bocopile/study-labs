#!/usr/bin/env bash
# LAB-03-E3 (쓰기): 파드 IP, ClusterIP, 서비스 DNS 이름 접근. 선행: common/kind/up.sh week03/extra
source "$(dirname "$0")/../../common/kind/lib.sh"
LAB_OWNER=cilium-w03-kind
record "$0" "$@"
require_context
M="$(cd "$(dirname "$0")" && pwd)/manifests"

step "샘플 앱 배포 (재실행해도 같은 결과)"
owned_apply -n default -f "$M/nginx-deployment.yaml" -f "$M/netshoot-client-pod.yaml" -f "$M/nginx-service.yaml"
kubectl -n default rollout status deployment/nginx-deployment --timeout=180s
kubectl -n default wait --for=condition=Ready pod/netshoot-client --timeout=180s
kubectl -n default get pods,endpoints -o wide
# [예상 - 미검증] 클라이언트는 kind-worker, nginx 는 kind-worker2. 책과 같이 노드 간 경로다(블로그의 단일 노드 전제와 다름)

step "세 경로 접근"
pod_ip="$(kubectl get pod -l app.kubernetes.io/name=nginx -o jsonpath='{.items[0].status.podIP}')"
cluster_ip="$(kubectl get service nginx-service -o jsonpath='{.spec.clusterIP}')"
for target in "$pod_ip" "$cluster_ip" nginx-service; do
  printf '%s -> ' "$target"
  kubectl exec netshoot-client -- curl --max-time 3 -s -o /dev/null -w '%{http_code}\n' "http://$target"
done
# [예상 - 미검증] 셋 다 200. 틀리면: cilium status, endpoints, DNS 순으로 본다
