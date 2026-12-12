#!/usr/bin/env bash
# LAB-05-E8 (읽기 전용, ping 만 만든다): 같은 노드 ping 의 관측점. 선행: e1
source "$(dirname "$0")/lib.sh"
record "$0" "$@"
require_context
require_pods
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

step "monitor-aggregation 설정과 endpoint ID"
kubectl -n kube-system get cm cilium-config -o yaml | grep -E '^  monitor-aggregation' || true
kubectl get ciliumendpoint pod-a pod-b -o jsonpath='{range .items[*]}{.metadata.name}{" endpoint ID "}{.status.id}{"\n"}{end}'

step "monitor 를 20초 켜고 ping"
agent timeout 20 cilium-dbg monitor --type trace >"$tmp/mon" 2>&1 &
mon=$!
wait_line "$tmp/mon" 'Ctrl-C' || echo "monitor 시작 줄을 확인하지 못했다"
kubectl exec pod-a -- ping -c 3 "$(pod_ip pod-b)"
wait "$mon" || true   # timeout 이 끝내므로 종료 코드 124 가 정상
ids="$(kubectl get ciliumendpoint pod-a pod-b -o jsonpath='{.items[0].status.id}|{.items[1].status.id}')"
grep -E "endpoint ($ids)([^0-9]|$)" "$tmp/mon" || { echo "(해당 endpoint 줄 없음. 원본 앞부분)"; head -n 40 "$tmp/mon"; }
# [예상 - 미검증] '<- endpoint <pod-a ID>' 와 '-> endpoint <pod-b ID>' 줄(from-endpoint, to-endpoint). 근거: datapath_trace.go traceSummary, bpf_lxc.c.
# 틀리면: monitor-aggregation(기본 medium) 때문에 일부 줄이 안 나올 수 있다
