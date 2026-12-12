#!/usr/bin/env bash
# LAB-16-E3 (쓰기): 서버와 요청 루프 Pod. 선행: common/kind/up.sh week16 (1.19.11 이든 1.20.5 든)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context

owned_namespace "$NS"
owned_apply -n "$NS" -f "$M/probe-servers.yaml"
for d in web web-x web-l7; do kubectl -n "$NS" rollout status "deploy/$d" --timeout=180s; done
for pair in client:web client-x:web-x client-l7:web-l7; do
  name="${pair%:*}"; svc="${pair#*:}"
  ip="$(kubectl -n "$NS" get svc "$svc" -o jsonpath='{.spec.clusterIP}')"
  kubectl -n "$NS" get pod "$name" >/dev/null 2>&1 \
    || sed -e "s/__NAME__/$name/" -e "s/__IP__/$ip/" "$M/probe-client.yaml" | owned_apply -n "$NS" -f -
done
kubectl -n "$NS" wait --for=condition=Ready pod -l probe=true --timeout=180s
kubectl -n "$NS" get pod -o wide
baseline
for p in "${PROBES[@]}"; do echo "== $p"; kubectl -n "$NS" logs "$p" --tail=3; done
# [예상 - 미검증] 셋 다 200. client->web 은 같은 노드, client-x, client-l7 은 노드 간(블로그의 단일 노드 전제와 다름)
