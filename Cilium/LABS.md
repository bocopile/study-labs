# 블로그 실습 대응표

환경의 k3s는 Lima `cilium-lab`의 단일 노드이며 Cilium 1.20.5를 사용한다. 환경 열이 kind인 행은 `cilium-book` VM의 kind 클러스터다. 상태는 실습 명령의 실행 여부를 나타낸다.

| LAB ID 또는 블록 제목 | 환경 | 선행 | 코드 경로 | 원고 커밋 | 상태 |
| --- | --- | --- | --- | --- | --- |
| LAB-02-E3 | k3s | 기본 VM, sudo | [week02/e3-cni-config.sh](week02/e3-cni-config.sh) | `9bed3cf` | NOT RUN |
| LAB-03-E0 | k3s | `installCilium=false` VM | [week03/e0-before-install.sh](week03/e0-before-install.sh) | 3주차 재작성판(미커밋) | NOT RUN |
| LAB-03-E1 | k3s | Cilium 설치 | [week03/e1-status.sh](week03/e1-status.sh) | 3주차 재작성판(미커밋) | NOT RUN |
| LAB-03-E2 | k3s | Cilium 설치 | [week03/e2-kpr.sh](week03/e2-kpr.sh) | 3주차 재작성판(미커밋) | NOT RUN |
| LAB-03-E3 | k3s | Cilium 설치 | [week03/e3-sample-app.sh](week03/e3-sample-app.sh) | 3주차 재작성판(미커밋) | NOT RUN |
| LAB-03-E4 | k3s | E3 | [week03/e4-policy.sh](week03/e4-policy.sh) | 3주차 재작성판(미커밋) | NOT RUN |
| LAB-03-E5 | k3s | E4 | [week03/e5-hubble.sh](week03/e5-hubble.sh) | 3주차 재작성판(미커밋) | NOT RUN |
| LAB-03-E6 | k3s | E3~E5 | [week03/cleanup.sh](week03/cleanup.sh) | 3주차 재작성판(미커밋) | NOT RUN |
| LAB-04-E1 | k3s | 기본 VM(지시서 LAB 01, 02) | [week04/e1-podcidr.sh](week04/e1-podcidr.sh) | 4주차 IPAM 보강판(미커밋) | NOT RUN |
| LAB-04-W | 없음(계산만) | 없음 | [week04/cidr-worksheet.sh](week04/cidr-worksheet.sh) | 4주차 개편판(미커밋) | STATIC ONLY |
| LAB-04-E2 | k3s | 일회용 VM `cilium-lab-ipam29`(`installCilium=false`), 기본 VM은 대조군만 | [week04/e2-install-small-pool.sh](week04/e2-install-small-pool.sh), [week04/e2-pool-exhaustion.sh](week04/e2-pool-exhaustion.sh) | 4주차 개편판(미커밋) | NOT RUN |
| LAB-04-E3 | k3s | 일회용 VM `cilium-lab-mpool`(`installCilium=false`) | [week04/e3-install-multipool.sh](week04/e3-install-multipool.sh), [week04/e3-multipool-needed.sh](week04/e3-multipool-needed.sh) | 4주차 개편판(미커밋) | NOT RUN |
| LAB-04-E4 | k3s | 일회용 VM `cilium-lab-mpool`, E3 설치 | [week04/e4-annotation-override.sh](week04/e4-annotation-override.sh) | 4주차 개편판(미커밋) | NOT RUN |
| LAB-04-E5 | k3s | 격리 VM과 기본 VM(노드 수 무관). E8/E9 복구 기록이 있으면 UID 확인 뒤 먼저 복구 | [week04/cleanup.sh](week04/cleanup.sh) | 4주차 개편판(미커밋) | NOT RUN |
| LAB-04-E6 | k3s | 일회용 VM `cilium-lab-fault`(기본 설치 값. 2026-12-20에 사용자가 처음 만들었고 가드가 Cilium 설치 여부를 먼저 검사한다) | [week04/e6-pod-release.sh](week04/e6-pod-release.sh) | 4주차 IPAM 보강판(미커밋) | NOT RUN |
| LAB-04-E7 | k3s | 서버 노드 VM, Worker는 사용자가 추가(읽기 전용 골격) | [week04/e7-worker-cidr.sh](week04/e7-worker-cidr.sh) | 4주차 IPAM 보강판(미커밋) | NOT RUN |
| LAB-04-E8 | k3s | 일회용 VM `cilium-lab-fault`. 오퍼레이터 복제본과 UID를 상태 파일에 기록하고 `--restore`로 복구 | [week04/e8-operator-down.sh](week04/e8-operator-down.sh) | 4주차 IPAM 보강판(미커밋) | NOT RUN |
| LAB-04-E9 | k3s | 일회용 VM `cilium-lab-fault`. DaemonSet nodeSelector와 UID를 상태 파일에 기록하고 `--restore`로 복구 | [week04/e9-agent-down.sh](week04/e9-agent-down.sh) | 4주차 IPAM 보강판(미커밋) | NOT RUN |
| LAB-04-E10 | k3s | 격리 VM(읽기 전용, Cilium 자신의 인터페이스는 비교에서 제외) | [week04/e10-cidr-conflict.sh](week04/e10-cidr-conflict.sh) | 4주차 IPAM 보강판(미커밋) | NOT RUN |
| LAB-04-E11 | k3s | 격리 VM(읽기 전용, 노드 1대 전제) | [week04/e11-monitoring.sh](week04/e11-monitoring.sh) | 4주차 IPAM 보강판(미커밋) | NOT RUN |
| LAB-09-E0 | kind 3클러스터 red·green·blue(`cilium-book`, 환경 C), 클러스터당 3노드 | 다른 주차 클러스터 삭제, 메모리 24GiB VM | [week09/up.sh](week09/up.sh) | 9주차 개편판(미커밋) | NOT RUN |
| LAB-09-E1 | kind 3클러스터 red·green·blue(`cilium-book`, 환경 C) | E0 | [week09/e1-identity.sh](week09/e1-identity.sh) | 9주차 개편판(미커밋) | NOT RUN |
| LAB-09-E2 | kind 3클러스터 red·green·blue(`cilium-book`, 환경 C) | E0 | [week09/e2-mesh-defaults.sh](week09/e2-mesh-defaults.sh) | 9주차 개편판(미커밋) | NOT RUN |
| LAB-09-E3 | kind 3클러스터 red·green·blue(`cilium-book`, 환경 C) | E0, Helm 값 변경(메시 설정, 되돌리지 않음) | [week09/e3-mesh-connect.sh](week09/e3-mesh-connect.sh) | 9주차 개편판(미커밋) | NOT RUN |
| LAB-09-E4 | kind 3클러스터 red·green·blue(`cilium-book`, 환경 C) | E3, Helm 값 변경(CA 번들, 되돌리지 않음), `CONNECTIVITY=1`이면 connectivity test | [week09/e4-ca-bundle.sh](week09/e4-ca-bundle.sh) | 9주차 개편판(미커밋) | NOT RUN |
| LAB-09-E5 | kind 3클러스터 red·green·blue(`cilium-book`, 환경 C) | E4, 이미지 다운로드, 어노테이션 변경과 복구 | [week09/e5-global-service.sh](week09/e5-global-service.sh) | 9주차 개편판(미커밋) | NOT RUN |
| LAB-09-E6 | kind 3클러스터 red·green·blue(`cilium-book`, 환경 C) | E5 | [week09/e6-state-propagation.sh](week09/e6-state-propagation.sh) | 9주차 개편판(미커밋) | NOT RUN |
| LAB-09-E8 | kind 3클러스터 red·green·blue(`cilium-book`, 환경 C) | E5, 본문 순서는 E7보다 먼저, Helm 값 변경과 복구, 상대 apiserver 중지와 복구 | [week09/e8-cache-ttl.sh](week09/e8-cache-ttl.sh) | 9주차 개편판(미커밋) | NOT RUN |
| LAB-09-E7 | kind 3클러스터 red·green·blue(`cilium-book`, 환경 C) | E5, red의 nginx Deployment 삭제(E5를 다시 하면 복구) | [week09/e7-global-policy.sh](week09/e7-global-policy.sh) | 9주차 개편판(미커밋) | NOT RUN |
| LAB-09-E9 | kind 3클러스터 red·green·blue(`cilium-book`, 환경 C) | E5 또는 E7 뒤. cleanup.sh는 소유 표시와 UID가 맞는 리소스만, down.sh는 생성 기록의 노드 ID가 맞을 때만 클러스터 삭제 | [week09/cleanup.sh](week09/cleanup.sh), [week09/down.sh](week09/down.sh) | 9주차 개편판(미커밋) | NOT RUN |
| LAB-12-E1 | k3s | 기본 VM, 이미지 다운로드(netshoot는 digest 고정, 재확인 안 함), 빈 `w12-lab` 이름, 에이전트 Ready와 집행 모드 default(`guard.sh`) | [week12/e1-setup.sh](week12/e1-setup.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E2 | k3s | E1, 정책 적용 전 두 포트 응답 | [week12/e2-port-policy.sh](week12/e2-port-policy.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E3 | k3s | E1 | [week12/e3-identity.sh](week12/e3-identity.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E4 | k3s | E2 정책, webserver endpoint 번호 | [week12/e4-policymap.sh](week12/e4-policymap.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E5 | k3s | E2 정책 | [week12/e5-drop.sh](week12/e5-drop.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E6 | k3s | E1 또는 부분 생성된 실습 네임스페이스. 소유 표시와 라벨이 모두 맞고 UID가 같은 `w12-lab`만 지움. `--policy-only`는 E2 정책만 | [week12/cleanup.sh](week12/cleanup.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E7 | k3s | 기본 VM, crd 모드, 초기 identity 0개 | [week12/e7-identity-count.sh](week12/e7-identity-count.sh), 정리는 `--cleanup` | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E8 | kind 3노드(`cilium-book`, 환경 B, 본문 밖 책 확장) | `common/kind/up.sh week12/extra`, 책의 webserver와 클라이언트 3종 | [week12/extra/e8-book-from-endpoints.sh](week12/extra/e8-book-from-endpoints.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E9 | kind 3노드(`cilium-book`, 환경 B, 본문 밖 책 확장) | E8, 정책 교체 | [week12/extra/e9-book-and-or.sh](week12/extra/e9-book-and-or.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E10 | kind 3노드(`cilium-book`, 환경 B, 본문 밖 책 확장) | E8, egress 빈 규칙 정책(종료 때 삭제) | [week12/extra/e10-book-egress.sh](week12/extra/e10-book-egress.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E11 | kind 3노드(`cilium-book`, 환경 B, 본문 밖 책 확장) | E8, 클러스터 전체 정책 `clusterwide-metrics`(종료 때 삭제) | [week12/extra/e11-book-clusterwide.sh](week12/extra/e11-book-clusterwide.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E12 | kind 3노드(`cilium-book`, 환경 B, 본문 밖 책 확장) | E8, kube-system의 CoreDNS 정책 잠시 적용, 클러스터 전체 deny `kube-api-deny`(종료 때 삭제) | [week12/extra/e12-book-entity.sh](week12/extra/e12-book-entity.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E13 | kind 3노드(`cilium-book`, 환경 B, 본문 밖 책 확장) | E8, 외부 접속(1.1.1.1, 1.0.0.1) | [week12/extra/e13-book-cidr.sh](week12/extra/e13-book-cidr.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E14 | kind 3노드(`cilium-book`, 환경 B, 본문 밖 책 확장) | E8 | [week12/extra/e14-book-deny.sh](week12/extra/e14-book-deny.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12-E15 | kind 3노드(`cilium-book`, 환경 B, 본문 밖 책 확장) | E8, 무효 정책과 ServiceAccount 선택 정책, Pod `sa-client` | [week12/extra/e15-book-invalid-sa.sh](week12/extra/e15-book-invalid-sa.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12 kind 정리 | kind 3노드(`cilium-book`) | E8~E15 뒤. 소유 표시(`cilium-w12`)와 UID가 맞는 객체만. 클러스터 전체는 `common/kind/down.sh` | [week12/extra/cleanup.sh](week12/extra/cleanup.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-13-E1 | kind 3노드(`cilium-book`) | `common/kind/up.sh week13`(읽기 전용) | [week13/e1-proxy.sh](week13/e1-proxy.sh) | 13주차 개편판(미커밋) | NOT RUN |
| LAB-13-E2 | kind 3노드(`cilium-book`) | 준비, 이미지 다운로드, 빈 `w13` 이름, 소유 표시 없는 정책 없음 | [week13/e2-http-403.sh](week13/e2-http-403.sh) | 13주차 개편판(미커밋) | NOT RUN |
| LAB-13-E6 | kind 3노드(`cilium-book`) | 준비, 이미지 다운로드, 빈 `w13-book` 이름, 후반은 외부 접속 | [week13/e6-book-http.sh](week13/e6-book-http.sh) | 13주차 개편판(미커밋) | NOT RUN |
| LAB-13-E3 | kind 3노드(`cilium-book`) | 준비, 외부 접속(없으면 BLOCKED) | [week13/e3-dns.sh](week13/e3-dns.sh) | 13주차 개편판(미커밋) | NOT RUN |
| LAB-13-E4 | kind 3노드(`cilium-book`) | E3 통과, 외부 접속, `docs.cilium.io`가 노드 FQDN 캐시에 없음 | [week13/e4-fqdn.sh](week13/e4-fqdn.sh) | 13주차 개편판(미커밋) | NOT RUN |
| LAB-13-E8 | kind 3노드(`cilium-book`) | E6의 `w13-book`과 `test` 파드(소유 표시), 외부 접속, 관찰만(판정 없음) | [week13/e8-book-cdn.sh](week13/e8-book-cdn.sh) | 13주차 개편판(미커밋) | NOT RUN |
| LAB-13-E7 | kind 3노드(`cilium-book`) | 준비(Helm 값 `tls.secretSync.enabled=false`), cert-manager와 trust-manager OCI 차트, 외부 접속, 시험 CA 생성(Secret 값 출력 금지) | [week13/e7-book-tls.sh](week13/e7-book-tls.sh) | 13주차 개편판(미커밋) | NOT RUN |
| LAB-13-E5 | kind 3노드(`cilium-book`) | 소유 표시가 있는 `w13`, `w13-book`, 시험 CA, 인증서, cert-manager, trust-manager 삭제. Helm 값은 그대로 | [week13/cleanup.sh](week13/cleanup.sh) | 13주차 개편판(미커밋) | NOT RUN |
| LAB-13 kind 정리 | kind 3노드(`cilium-book`) | 1편, 2편 끝(클러스터와 그 안의 Helm 값이 모두 사라짐) | [common/kind/down.sh](common/kind/down.sh) | 13주차 개편판(미커밋) | NOT RUN |
| LAB-05-E1 | k3s | 기본 VM, 이미지 다운로드(netshoot v0.14 digest 고정), 빈 Pod 이름 | [week05/e1-pods.sh](week05/e1-pods.sh) | 5주차 개편판(미커밋) | NOT RUN |
| LAB-05-E2 | k3s | E1의 두 Pod가 Running | [week05/e2-veth.sh](week05/e2-veth.sh) | 5주차 개편판(미커밋) | NOT RUN |
| LAB-05-E3 | k3s | E1 | [week05/e3-route.sh](week05/e3-route.sh) | 5주차 개편판(미커밋) | NOT RUN |
| LAB-05-E4 | k3s | Cilium 설치 | [week05/e4-mode.sh](week05/e4-mode.sh) | 5주차 개편판(미커밋) | NOT RUN |
| LAB-05-E5 | k3s | E1, 에이전트 또는 VM의 bpftool | [week05/e5-attach.sh](week05/e5-attach.sh) | 5주차 개편판(미커밋) | NOT RUN |
| LAB-05-E6 | k3s | E1, 터널 모드, VM의 sudo와 tcpdump | [week05/e6-ping-ttl.sh](week05/e6-ping-ttl.sh) | 5주차 개편판(미커밋) | NOT RUN |
| LAB-05-E7 | kind 3노드(`cilium-book`) | `common/kind/up.sh week05/extra` | [week05/extra/e7-ipcache.sh](week05/extra/e7-ipcache.sh) | 5주차 개편판(미커밋) | NOT RUN |
| LAB-05-E8 | k3s | E1 | [week05/e8-monitor.sh](week05/e8-monitor.sh) | 5주차 개편판(미커밋) | NOT RUN |
| LAB-05-E9 | kind 3노드(`cilium-book`) | E7과 같은 클러스터 | [week05/extra/e9-health.sh](week05/extra/e9-health.sh) | 5주차 개편판(미커밋) | NOT RUN |
| LAB-05-E1 정리 | k3s | E1의 Pod, 이어서 관찰할 때 E8 이후 | [week05/cleanup.sh](week05/cleanup.sh) | 5주차 개편판(미커밋) | NOT RUN |
| LAB-06-E1 | k3s | 기본 VM, Cilium 설치, sudo | [week06/e1-kpr-state.sh](week06/e1-kpr-state.sh) | 6주차 개편판(미커밋) | NOT RUN |
| LAB-06-E2 | k3s | 기본 VM, 이미지 다운로드, 빈 `w6` 이름 | [week06/e2-setup.sh](week06/e2-setup.sh) | 6주차 개편판(미커밋) | NOT RUN |
| LAB-06-E3 | k3s | E2 | [week06/e3-maps.sh](week06/e3-maps.sh) | 6주차 개편판(미커밋) | NOT RUN |
| LAB-06-E4~E7 | k3s | E2, sudo, 있으면 tcpdump와 bpftool(연결 하나를 한 스크립트가 읽는다) | [week06/e4-socket.sh](week06/e4-socket.sh) | 6주차 개편판(미커밋) | NOT RUN |
| LAB-06-E9 | k3s | 일회용 VM `cilium-lab-w06`(기본 VM은 `LAB06_ALLOW_CLUSTER_CHANGE=yes`), E2, KPR true. Cilium 설정 변경과 복구 | [week06/e9-kpr-off.sh](week06/e9-kpr-off.sh) | 6주차 개편판(미커밋) | NOT RUN |
| LAB-06-E10 | k3s | 일회용 VM `cilium-lab-w06`(기본 VM은 `LAB06_ALLOW_CLUSTER_CHANGE=yes`), E2, KPR true. agent 0개 시험과 복구 | [week06/e10-agent-down.sh](week06/e10-agent-down.sh) | 6주차 개편판(미커밋) | NOT RUN |
| LAB-06-E8 | k3s | E2. E9, E10 복구 기록이 없을 때 | [week06/cleanup.sh](week06/cleanup.sh) | 6주차 개편판(미커밋) | NOT RUN |
| LAB-06B-E1 | k3s | 기본 VM, 이미지 다운로드, 빈 `w6b` 이름 | [week06/part2/e1-affinity.sh](week06/part2/e1-affinity.sh) | 6주차 개편판(미커밋) | NOT RUN |
| LAB-06B-E2 | k3s | 일회용 VM `cilium-lab-w06`, 06B-E1, 다른 LB IPAM 풀 없음 | [week06/part2/e2-lbipam.sh](week06/part2/e2-lbipam.sh) | 6주차 개편판(미커밋) | NOT RUN |
| LAB-06B 정리 | k3s | 06B-E1, E2 | [week06/part2/cleanup.sh](week06/part2/cleanup.sh) | 6주차 개편판(미커밋) | NOT RUN |
| LAB-05 kind 정리 | kind 3노드(`cilium-book`) | E7, E9 뒤 | [common/kind/down.sh](common/kind/down.sh) | 5주차 개편판(미커밋) | NOT RUN |
| LAB-07-E1 | kind 3노드(`cilium-book`) | `common/kind/up.sh week07`, Helm 값 변경(되돌리지 않음), 이미지 다운로드, 빈 `w7` 이름 | [week07/e1-ingress.sh](week07/e1-ingress.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-07-E2 | kind 3노드(`cilium-book`) | E1 | [week07/e2-objects.sh](week07/e2-objects.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-07-E3 | kind 3노드(`cilium-book`) | E1, 풀 `lab-pool` 생성, 클러스터 밖 컨테이너 요청 | [week07/e3-pool.sh](week07/e3-pool.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-07-E4 | kind 3노드(`cilium-book`) | `common/kind/up.sh week07`(읽기 전용) | [week07/e4-l2policy.sh](week07/e4-l2policy.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-07-X1 | kind 3노드(`cilium-book`) | E3, L2 정책 `lab-l2` 생성, 클러스터 밖 컨테이너 요청 | [week07/x1-l2-external.sh](week07/x1-l2-external.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-07-E5 | kind 3노드(`cilium-book`) | `common/kind/up.sh week07`(1편 건너뛰어도 됨), CRD 7종과 Helm 값 변경(되돌리지 않음), `raw.githubusercontent.com` 접근 | [week07/e5-gateway-api.sh](week07/e5-gateway-api.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-07-E6 | kind 3노드(`cilium-book`) | E5, 풀 | [week07/e6-gateway.sh](week07/e6-gateway.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-07-E7 | kind 3노드(`cilium-book`) | E6, `openssl`(VM 설치 목록에 없음, 없으면 BLOCKED) | [week07/e7-tls.sh](week07/e7-tls.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-07-E8 | kind 3노드(`cilium-book`) | E6, `raw.githubusercontent.com` 접근, 요청 1000회 | [week07/e8-weight.sh](week07/e8-weight.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-07-E10 | kind 3노드(`cilium-book`) | E8(본문 순서는 E9 앞) | [week07/e10-source-ip.sh](week07/e10-source-ip.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-07-E9 | kind 3노드(`cilium-book`) | E6 | [week07/e9-redirect.sh](week07/e9-redirect.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-07-E11A | kind 3노드(`cilium-book`) | 소유 표시가 있는 `w7`, 풀, L2 정책 삭제(인자 없음) | [week07/cleanup.sh](week07/cleanup.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-07-E11B | kind 3노드(`cilium-book`) | 소유 표시가 있는 Gateway, Route, Secret, echo 앱만 삭제(`cleanup.sh gateway`), Helm 값과 CRD는 그대로 | [week07/cleanup.sh gateway](week07/cleanup.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-07 kind 정리 | kind 3노드(`cilium-book`) | 1편, 2편 끝(클러스터와 그 안의 Helm 값, CRD가 모두 사라짐) | [common/kind/down.sh](common/kind/down.sh) | 7주차 개편판(미커밋) | NOT RUN |
| LAB-08-E1 | kind 5노드(`cilium-book`) | `common/kind/up.sh week08`, 영역 라벨 2개씩 | [week08/e1-baseline.sh](week08/e1-baseline.sh) | 8주차 개편판(미커밋) | NOT RUN |
| LAB-08-X1 | kind 5노드(`cilium-book`) | E1, 같은 이름의 `echo` 없음 | [week08/x1-traffic-distribution.sh](week08/x1-traffic-distribution.sh) | 8주차 개편판(미커밋) | NOT RUN |
| LAB-08-E2 | kind 5노드(`cilium-book`) | E1, Helm 값 변경과 원복 | [week08/e2-lrp.sh](week08/e2-lrp.sh) | 8주차 개편판(미커밋) | NOT RUN |
| LAB-08-X2 | kind 5노드(`cilium-book`) | E1, 이미지 다운로드, 클라이언트 컨테이너, Helm 값 변경과 원복 | [week08/x2-dsr.sh](week08/x2-dsr.sh) | 8주차 개편판(미커밋) | NOT RUN |
| LAB-08-E3 | kind 5노드(`cilium-book`) | E1, 커널 5.10 이상, Helm 값 변경과 원복 | [week08/e3-xdp.sh](week08/e3-xdp.sh) | 8주차 개편판(미커밋) | NOT RUN |
| LAB-08-E4 | kind 5노드(`cilium-book`) | E1, Helm 값 변경과 원복 | [week08/e4-maglev.sh](week08/e4-maglev.sh) | 8주차 개편판(미커밋) | NOT RUN |
| LAB-08-X3 | kind 5노드(`cilium-book`)와 FRR 컨테이너 | E1, x1의 `echo` 없음, `docker run --privileged`(FRR), 노드 라벨과 Helm 값 변경과 원복 | [week08/x3-maglev-bgp.sh](week08/x3-maglev-bgp.sh) | 8주차 개편판(미커밋) | NOT RUN |
| LAB-08-X4 | kind 5노드 새 클러스터(`cilium-book`) | `common/kind/up.sh week08 kind.yaml values-netkit.yaml`, 커널 6.8 이상과 `CONFIG_NETKIT` | [week08/x4-netkit.sh](week08/x4-netkit.sh) | 8주차 개편판(미커밋) | NOT RUN |
| LAB-08 정리 | kind 5노드(`cilium-book`) | x3 중단 뒤 또는 값 변경 실습 뒤 | [week08/cleanup.sh](week08/cleanup.sh) | 8주차 개편판(미커밋) | NOT RUN |
| LAB-10-E1 | kind 3노드(`cilium-book`) | `common/kind/up.sh week10`, 가드(`guard.sh`)가 생성 기록·노드·차트를 확인 | [week10/e1-precheck.sh](week10/e1-precheck.sh) | 10주차 개편판(미커밋) | NOT RUN |
| LAB-10-E2 | kind 3노드(`cilium-book`), 외부 통신(이미지·차트 받기) | E1, Helm 값 변경(L2 켜기, `cleanup.sh`가 원복), 풀·httpd·Service 생성, BGP 자원 없음, kube-proxy-replacement true | [week10/e2-l2-enable.sh](week10/e2-l2-enable.sh) | 10주차 개편판(미커밋) | NOT RUN |
| LAB-10-E3 | kind 3노드(`cilium-book`), 외부 통신(클라이언트 컨테이너 `w10-client`) | E2, 이미지 다운로드. 컨테이너는 소유 라벨과 기록된 ID가 맞을 때만 지운다 | [week10/e3-before-announce.sh](week10/e3-before-announce.sh) | 10주차 개편판(미커밋) | NOT RUN |
| LAB-10-E4 | kind 3노드(`cilium-book`) | E2, 정책 `l2-policy` 1개 생성 | [week10/e4-l2policy.sh](week10/e4-l2policy.sh) | 10주차 개편판(미커밋) | NOT RUN |
| LAB-10-E5 | kind 3노드(`cilium-book`) | E4(읽기 전용) | [week10/e5-lease.sh](week10/e5-lease.sh) | 10주차 개편판(미커밋) | NOT RUN |
| LAB-10-E6 | kind 3노드(`cilium-book`), 외부 통신(클라이언트 컨테이너) | E4, 클라이언트의 ARP 항목 삭제와 캡처 | [week10/e6-client.sh](week10/e6-client.sh) | 10주차 개편판(미커밋) | NOT RUN |
| LAB-10-E7 | kind 3노드(`cilium-book`), 외부 통신(FRR 컨테이너 `w10-frr`) | L2 정책 없음(`cleanup.sh` 뒤), Helm 값 변경(BGP 켜기, 원복은 `cleanup.sh`), 이미지 다운로드, `--privileged` 컨테이너 | [week10/e7-bgp.sh](week10/e7-bgp.sh) | 10주차 개편판(미커밋) | NOT RUN |
| LAB-10-E8 | kind 3노드(`cilium-book`), 외부 통신(FRR 컨테이너) | E7(읽기 전용, 임시 컨테이너로 요청 한 번) | [week10/e8-bgp-peers.sh](week10/e8-bgp-peers.sh) | 10주차 개편판(미커밋) | NOT RUN |
| LAB-10-E9 | kind 3노드(`cilium-book`), 외부 통신(FRR 컨테이너) | E7, Advertisement 라벨 변경 뒤 원복(`trap`, 중단 시 `cleanup.sh`) | [week10/e9-label.sh](week10/e9-label.sh) | 10주차 개편판(미커밋) | NOT RUN |
| LAB-10 정리 | kind 3노드(`cilium-book`), 외부 통신(컨테이너 둘) | E6 뒤와 마지막. 소유 표시와 UID가 맞는 객체, 라벨과 ID가 맞는 컨테이너만 지우고 Helm을 원복 | [week10/cleanup.sh](week10/cleanup.sh) | 10주차 개편판(미커밋) | NOT RUN |
| LAB-10 kind 정리 | kind 3노드(`cilium-book`) | cleanup 뒤. 생성 기록과 노드 ID가 맞을 때만 | [common/kind/down.sh](common/kind/down.sh) | 10주차 개편판(미커밋) | NOT RUN |
| LAB-11-E4 | kind 5노드(`cilium-book`), 외부 통신(echo 컨테이너) | `common/kind/up.sh week11`, 이미지 다운로드, 빈 `client` 이름 | [week11/e4-source-ip.sh](week11/e4-source-ip.sh) | 11주차 개편판(미커밋) | NOT RUN |
| LAB-11-E1 | kind 5노드(`cilium-book`) | `common/kind/up.sh week11` | [week11/e1-masq-status.sh](week11/e1-masq-status.sh) | 11주차 개편판(미커밋) | NOT RUN |
| LAB-11-E2 | kind 5노드(`cilium-book`) | E4 뒤, ip-masq-agent ConfigMap 없음. Helm 값 변경과 복구 | [week11/e2-nonmasq-list.sh](week11/e2-nonmasq-list.sh) | 11주차 개편판(미커밋) | NOT RUN |
| LAB-11-E5 | kind 5노드(`cilium-book`), 외부 통신(캡처 컨테이너) | E4(`cilium-echo`). Helm 값 변경과 복구 | [week11/e5-nonmasq-hang.sh](week11/e5-nonmasq-hang.sh) | 11주차 개편판(미커밋) | NOT RUN |
| LAB-11-E6 | kind 5노드(`cilium-book`), 외부 통신(보조 IP) | 준비. Egress Gateway 설정, 노드 라벨, 보조 IP, 정책. 되돌리지 않음 | [week11/e6-egress-gateway.sh](week11/e6-egress-gateway.sh) | 11주차 개편판(미커밋) | NOT RUN |
| LAB-11-E3 | kind 5노드(`cilium-book`) | E6(CRD) | [week11/e3-field-name.sh](week11/e3-field-name.sh) | 11주차 개편판(미커밋) | NOT RUN |
| LAB-11-E7 | kind 5노드(`cilium-book`), 외부 통신(두 번째 echo 컨테이너) | E6(정책과 `hr-client`) | [week11/e7-outside-cidr.sh](week11/e7-outside-cidr.sh) | 11주차 개편판(미커밋) | NOT RUN |
| LAB-11-E8 | kind 5노드(`cilium-book`) | 준비. Helm 값 변경과 복구. kind에서는 BLOCKED(exit 3) 가능성이 높음 | [week11/e8-bandwidth.sh](week11/e8-bandwidth.sh) | 11주차 개편판(미커밋) | NOT RUN |
| LAB-11 정리 | kind 5노드(`cilium-book`) | E6, E7 뒤. 라벨과 생성 기록이 맞는 컨테이너만 지움 | [week11/cleanup.sh](week11/cleanup.sh) | 11주차 개편판(미커밋) | NOT RUN |
| LAB-11 kind 정리 | kind 5노드(`cilium-book`) | cleanup 뒤 | [common/kind/down.sh](common/kind/down.sh) | 11주차 개편판(미커밋) | NOT RUN |
| LAB-15-E1 | kind 3노드(`cilium-book`) | `common/kind/up.sh week15`, 가드(`guard.sh`)가 생성 기록·노드·차트를 확인. 읽기 전용. 출력의 IP는 `mask_text`로 가림 | [week15/e1-agent-hubble.sh](week15/e1-agent-hubble.sh) | 15주차 개편판(미커밋) | NOT RUN |
| LAB-15-E2 | kind 3노드(`cilium-book`) | E1, Helm 값 변경(Relay 켜기, `cleanup.sh`가 원복), port-forward는 끝에서 닫음 | [week15/e2-relay.sh](week15/e2-relay.sh) | 15주차 개편판(미커밋) | NOT RUN |
| LAB-15-E6 | kind 3노드(`cilium-book`), 외부 통신(이미지 받기) | 준비. `webshop` 네임스페이스와 busybox 대체 앱, Relay 켜기, 정책 `deny-all-ingress`(끝나거나 멈출 때 지움) | [week15/e6-book-webshop.sh](week15/e6-book-webshop.sh) | 15주차 개편판(미커밋) | NOT RUN |
| LAB-15-E3 | kind 3노드(`cilium-book`), 외부 통신(이미지 받기) | 준비. `hubble-drop` 네임스페이스와 정책(끝나거나 멈출 때 지움). JSON은 `mask_flows`로 가림 | [week15/e3-drop-json.sh](week15/e3-drop-json.sh) | 15주차 개편판(미커밋) | NOT RUN |
| LAB-15-E4 | kind 3노드(`cilium-book`), 외부 통신(`example.com`, 이미지 받기) | 준비. `hubble-l7` 네임스페이스와 client, 정책 둘(남김, E5와 E8의 선행) | [week15/e4-l7-stages.sh](week15/e4-l7-stages.sh) | 15주차 개편판(미커밋) | NOT RUN |
| LAB-15-E8 | kind 3노드(`cilium-book`), 외부 통신(`example.com`) | E4(소유 표시 확인). Helm 값 변경(가림과 정적 Exporter)과 에이전트 재시작 둘, 끝에서 원복 | [week15/e8-book-redact-export.sh](week15/e8-book-redact-export.sh) | 15주차 개편판(미커밋) | NOT RUN |
| LAB-15-E7 | kind 3노드(`cilium-book`) | 준비. Helm 값 변경(Relay와 UI, 끝나도 남음, `cleanup.sh`가 원복) | [week15/e7-book-ui.sh](week15/e7-book-ui.sh) | 15주차 개편판(미커밋) | NOT RUN |
| LAB-15-E5 | kind 3노드(`cilium-book`), 외부 통신(`example.com`) | E4(소유 표시 확인). Helm 값 변경(메트릭)과 에이전트 롤아웃, 끝에서 원복 | [week15/e5-metrics.sh](week15/e5-metrics.sh) | 15주차 개편판(미커밋) | NOT RUN |
| LAB-15 정리 | kind 3노드(`cilium-book`) | 마지막. 소유 표시와 UID가 맞는 네임스페이스만 지우고 Helm을 역순으로 원복 | [week15/cleanup.sh](week15/cleanup.sh) | 15주차 개편판(미커밋) | NOT RUN |
| LAB-15 kind 정리 | kind 3노드(`cilium-book`) | cleanup 뒤. 생성 기록과 노드 ID가 맞을 때만 | [common/kind/down.sh](common/kind/down.sh) | 15주차 개편판(미커밋) | NOT RUN |
| LAB-16-E5 | kind 3노드(`cilium-book`), 1.19.11 설치 | 첫 단계. 읽기 전용(버전이 1.19.11인지 확인) | [week16/e5-from-version.sh](week16/e5-from-version.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16-E1 | kind 3노드(`cilium-book`) | E5 뒤. 읽기 전용(Helm 릴리스, CRD, 교체 전략) | [week16/e1-release.sh](week16/e1-release.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16-E2 | kind 3노드(`cilium-book`), 외부 통신(차트 저장소) | 읽기 전용. 로컬 렌더(preflight, `upgradeCompatibility` 비교) | [week16/e2-preflight-render.sh](week16/e2-preflight-render.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16-E3 | kind 3노드(`cilium-book`) | 네임스페이스 `w16-restart`와 서버, 요청 루프 Pod 생성(소유 표시) | [week16/e3-probes.sh](week16/e3-probes.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16-E6 | kind 3노드(`cilium-book`), 외부 통신(차트, 이미지) | E3 뒤. 변경 전 값, 기록, CRD 스냅샷 저장 뒤 Helm 1.19.11에서 1.20.5로 업그레이드(`lab_change_helm`). 복구는 E8 또는 `recover.sh` | [week16/e6-upgrade.sh](week16/e6-upgrade.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16-E8 | kind 3노드(`cilium-book`) | E6 뒤. `helm rollback`과 롤백 전후 CRD 비교. 끝에서 변경 기록 정리 | [week16/e8-rollback.sh](week16/e8-rollback.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16-E4 | kind 3노드(`cilium-book`) | 1.20.5 상태에서. 에이전트 DaemonSet 재시작(리비전 기록, 복구 명령 출력) | [week16/e4-agent-restart.sh](week16/e4-agent-restart.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16-E7 | kind 3노드(`cilium-book`) | E4 뒤. 재시작 직후 Pod 6개 생성(소유 표시) | [week16/e7-new-pods.sh](week16/e7-new-pods.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16B-E1 | kind 3노드(`cilium-book`) | 1.20.5 상태. 읽기 전용(메트릭 포트 선언) | [week16/b-e1-metrics-decl.sh](week16/b-e1-metrics-decl.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16B-E2 | kind 3노드(`cilium-book`) | 읽기 전용(노드의 리스너) | [week16/b-e2-listeners.sh](week16/b-e2-listeners.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16B-E3 | kind 3노드(`cilium-book`) | 읽기 전용(맵 압력 메트릭, 진단 옵션, zip 이름만 출력) | [week16/b-e3-mapmetrics.sh](week16/b-e3-mapmetrics.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16C-E0 | kind 3노드(`cilium-book`) | 1.20.5 상태. 읽기 전용(사전 점검) | [week16/c-e0-precheck.sh](week16/c-e0-precheck.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16C-E1 | kind 3노드(`cilium-book`) | 읽기 전용(Envoy 배치) | [week16/c-e1-envoy.sh](week16/c-e1-envoy.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16C-E2 | kind 3노드(`cilium-book`) | 읽기 전용(DNS 프록시) | [week16/c-e2-dnsproxy.sh](week16/c-e2-dnsproxy.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16C-E3 | kind 3노드(`cilium-book`) | 읽기 전용(L2 광고) | [week16/c-e3-l2.sh](week16/c-e3-l2.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16C-E4 | kind 3노드(`cilium-book`) | 읽기 전용(BGP) | [week16/c-e4-bgp.sh](week16/c-e4-bgp.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16 정리 | kind 3노드(`cilium-book`) | 소유 표시와 UID가 맞는 네임스페이스와 preflight 객체만 지움. 상태 폴더와 증적은 지우지 않음 | [week16/cleanup.sh](week16/cleanup.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16 복구 | kind 3노드(`cilium-book`) | 저장한 변경 전 차트와 값으로 `helm upgrade`(`lab_restore_helm`) | [week16/recover.sh](week16/recover.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-16 kind 정리 | kind 3노드(`cilium-book`) | 마지막. 생성 기록과 노드 ID가 맞을 때만 | [common/kind/down.sh](common/kind/down.sh) | 16주차 개편판(미커밋) | NOT RUN |
| LAB-14-E1 | kind 3노드(`cilium-book`) | `common/kind/up.sh week14`(암호화 끈 설치) | [week14/e1-before.sh](week14/e1-before.sh) | 14주차 개편판(미커밋) | NOT RUN |
| LAB-14-E2 | kind 3노드(`cilium-book`) | E1의 중지 조건에 걸리지 않음. Helm 값 변경(스크립트가 이전 값을 기록, E5가 복구), 에이전트와 operator 재시작 | [week14/e2-enable.sh](week14/e2-enable.sh) | 14주차 개편판(미커밋) | NOT RUN |
| LAB-14-E3 | kind 3노드(`cilium-book`) | E2. 공개키는 앞 6자, peer는 요약만 출력 | [week14/e3-inspect.sh](week14/e3-inspect.sh) | 14주차 개편판(미커밋) | NOT RUN |
| LAB-14-E5 | kind 3노드(`cilium-book`) | E4 전(E2를 했을 때)과 마지막. 소유 표시와 UID가 맞는 Pod 3개, 라벨이 맞는 캡처 컨테이너만 삭제하고 기록된 Helm 값을 복구. pcap은 지우지 않음 | [week14/cleanup.sh](week14/cleanup.sh) | 14주차 개편판(미커밋) | NOT RUN |
| LAB-14-E4 | kind 3노드(`cilium-book`) | 암호화가 꺼진 상태, 이미지 다운로드, Pod 3개와 privileged 캡처 컨테이너, Helm 값 변경과 복구(E5). pcap과 hex 덤프는 증적 폴더에 남고 공유 금지(`week14/mask.sh`로 로그 마스킹) | [week14/e4-capture.sh](week14/e4-capture.sh) | 14주차 개편판(미커밋) | NOT RUN |
| LAB-14 kind 정리 | kind 3노드(`cilium-book`) | E4, E5 뒤 | [common/kind/down.sh](common/kind/down.sh) | 14주차 개편판(미커밋) | NOT RUN |
| LAB-12B-E1 | k3s | LAB-12-E1, 다른 정책 없음(E2 정책은 `week12/cleanup.sh --policy-only`로 먼저 지움). 같은 test Pod의 라벨을 뗀 상태와 붙인 상태를 비교(별도 Pod 아님) | [week12/part2/hyphen.sh](week12/part2/hyphen.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12B-E2 | k3s | LAB-12-E1, 무효 정책의 선택자에 해당하는 Pod 없음 | [week12/part2/invalid.sh](week12/part2/invalid.sh) | 12주차 개편판(미커밋) | NOT RUN |
| LAB-12B-E3 | k3s | 2편에서 만든 정책 또는 라벨. test 라벨은 기록된 원래 값과 Pod UID가 맞을 때만 복구 | [week12/part2/cleanup.sh](week12/part2/cleanup.sh) | 12주차 개편판(미커밋) | NOT RUN |
