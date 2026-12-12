#!/usr/bin/env bash
# LAB-12-E3. identity와 IP cache 항목이 서로 맞는가?
source "$(dirname "$0")/lib-week.sh"
record "$0" "$@"
require_context
require_setup

# 명령 목적: Pod의 identity 번호, CiliumIdentity의 라벨, IP cache의 해당 IP 항목을 한 번에 읽기
lab_kube -n "$NS_LAB" get ciliumendpoint
lab_kube get ciliumidentity -l 'io.kubernetes.pod.namespace=w12-lab' -o yaml
agent cilium-dbg bpf ipcache list | grep -F "$WEB_IP"
# [예상 - 미검증] ciliumendpoint에 webserver와 test 두 행이 있고 SECURITY IDENTITY 번호가 서로 다르다. 근거: 라벨 집합이 다르면 identity가 다르다(책 p251). 틀리면: 두 Pod의 라벨 집합이 이 글의 가정과 다르거나 identity 할당이 아직 끝나지 않았다(crd 할당 모드와 IPv4를 전제한다)
# [예상 - 미검증] CiliumIdentity 두 개가 위 번호와 같은 이름으로 보이고 security-labels에 네임스페이스 라벨과 Pod 라벨이 들어 있다. 근거: 책 p251 출력 형식. 틀리면: 1.20.5에서 필드 이름이나 라벨 표기가 책과 다르다
# [예상 - 미검증] IP cache에서 WEB_IP의 /32 항목이 나오고 identity 번호가 webserver의 SECURITY IDENTITY와 같다. 근거: 책 p249~250(Pod IP는 /32 항목)과 v1.20.5 소스(`bpf_ipcache_list.go`의 열 `IP PREFIX/ADDRESS`, `IDENTITY`, 값 문자열 `identity=N encryptkey=K tunnelendpoint=IP flags=...`). 틀리면: 출력 형식이 소스 읽기와 다르거나 이 IP가 /32 항목으로 보이지 않는다
