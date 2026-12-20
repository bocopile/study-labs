#!/usr/bin/env bash
# LAB-12-E3. identity와 IP cache 항목이 서로 맞는가? (환경 A, 읽기 전용. 선행: E1)
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
require_setup

# 명령 목적: Pod의 identity 번호, CiliumIdentity의 라벨, IP cache의 해당 IP 항목을 한 번에 읽기
lab_kube -n "$NS_LAB" get ciliumendpoint
lab_kube get ciliumidentity -l 'io.kubernetes.pod.namespace=w12-lab' -o yaml
agent cilium-dbg bpf ipcache list | grep -F "$WEB_IP"
