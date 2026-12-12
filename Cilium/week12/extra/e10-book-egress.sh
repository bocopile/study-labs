#!/usr/bin/env bash
# LAB-12-E10 (쓰기, 책 p246~248): egress default deny, 응답은 통과, enableDefaultDeny. 선행: e8
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
owned_delete -n "$NS_BOOK" cnp
pod="$(kubectl -n "$NS_BOOK" get pod -l app.kubernetes.io/name=webserver -o jsonpath='{.items[0].metadata.name}')"
ip="$(kubectl -n "$NS_BOOK" get pod "$pod" -o jsonpath='{.status.podIP}')"
# webserver 안에서 밖으로: 책은 kubectl debug 를 쓰고 여기서는 nginx 컨테이너의 curl 을 쓴다(이미지에 curl 이 있다는 것은 미확인)
apiserver="https://$(kubectl get svc kubernetes -o jsonpath='{.spec.clusterIP}')/version"

step "정책 전"
expect allow "webserver -> apiserver" http "$NS_BOOK" "$pod" "$apiserver" -c nginx

step "egress 빈 규칙"
owned_apply -n "$NS_BOOK" -f "$M/webserver-no-egress.yaml"
expect deny  "webserver -> apiserver" http "$NS_BOOK" "$pod" "$apiserver" -c nginx
expect allow "test -> webserver:8080 (응답은 나간다)" http "$NS_BOOK" test "http://$ip:8080/"
# [예상 - 미검증] 밖으로는 시간 초과, 들어온 연결의 응답은 정상(책 p248). 틀리면: error(127) 이면 curl 이 이미지에 없다

step "enableDefaultDeny: false 는 그 정책만 면제한다"
owned_delete -n "$NS_BOOK" cnp webserver-no-egress
owned_apply -n "$NS_BOOK" -f - <<'YAML'
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: no-default-deny
spec:
  endpointSelector:
    matchLabels:
      app.kubernetes.io/name: webserver
  enableDefaultDeny:
    egress: false
  egress:
    - {}
YAML
expect allow "webserver -> apiserver" http "$NS_BOOK" "$pod" "$apiserver" -c nginx
owned_apply -n "$NS_BOOK" -f "$M/webserver-no-egress.yaml"
expect deny  "webserver -> apiserver (다른 정책이 default deny)" http "$NS_BOOK" "$pod" "$apiserver" -c nginx
# [예상 - 미검증] 표와 같다(책 p247). 틀리면: cnp 의 VALID 열을 본다
owned_delete -n "$NS_BOOK" cnp
verdict
