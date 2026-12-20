#!/usr/bin/env bash
# LAB-12-E1. 두 포트를 따로 여는 웹 서버와 테스트 Pod는 어떻게 만드나? (환경 A, 쓰기: w12-lab 네임스페이스와 Pod 2개)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
require_agent

# w12-lab과 두 포트를 각각 여는 Pod를 만든다.
create_lab_namespace "$NS_LAB" cilium-w12
owned_apply -n "$NS_LAB" -f - <<'EOF'
apiVersion: v1
kind: Pod
metadata:
  name: webserver
  labels:
    app.kubernetes.io/name: webserver
spec:
  containers:
    - name: web-8080
      image: busybox:1.36
      command: ["sh", "-c", "mkdir -p /www && echo body-8080 > /www/index.html && exec httpd -f -p 8080 -h /www"]
    - name: web-9113
      image: busybox:1.36
      command: ["sh", "-c", "mkdir -p /www && echo body-9113 > /www/index.html && exec httpd -f -p 9113 -h /www"]
EOF
owned_run -n "$NS_LAB" test --image="$W12_NETSHOOT_IMAGE" --restart=Never --command -- sleep 3600
lab_kube -n "$NS_LAB" wait --for=condition=Ready pod/webserver pod/test --timeout=120s ||
  die "Pod 준비 실패: kubectl -n w12-lab describe pod로 ImagePullBackOff와 httpd 기동을 확인한다"
lab_kube annotate ns "$NS_LAB" study-labs.dev/w12-ready=true
# [중지 조건 - 판정 기준이며 예상 결과가 아니다] ImagePullBackOff 또는 120초 시간 초과
