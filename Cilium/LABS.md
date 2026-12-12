# 블로그 실습 대응표

환경의 k3s는 Lima `cilium-lab`의 단일 노드이며 Cilium 1.20.5를 사용한다. 상태는 실습 명령의 실행 여부를 나타낸다.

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
| LAB-04-E1 | k3s | 기본 VM | [week04/e1-podcidr.sh](week04/e1-podcidr.sh) | `9bed3cf` | NOT RUN |
| LAB-12-E1 | k3s | 기본 VM, 이미지 다운로드, 빈 `w12-lab` 이름 | [week12/e1-setup.sh](week12/e1-setup.sh) | `9bed3cf` | NOT RUN |
| LAB-12-E2 | k3s | E1, 정책 적용 전 두 포트 응답 | [week12/e2-port-policy.sh](week12/e2-port-policy.sh) | `9bed3cf` | NOT RUN |
| LAB-12-E3 | k3s | E1 | [week12/e3-identity.sh](week12/e3-identity.sh) | `9bed3cf` | NOT RUN |
| LAB-12-E4 | k3s | E2 정책, webserver endpoint 번호 | [week12/e4-policymap.sh](week12/e4-policymap.sh) | `9bed3cf` | NOT RUN |
| LAB-12-E5 | k3s | E2 정책 | [week12/e5-drop.sh](week12/e5-drop.sh) | `9bed3cf` | NOT RUN |
| LAB-12-E6 | k3s | E1 또는 부분 생성된 실습 네임스페이스 | [week12/cleanup.sh](week12/cleanup.sh) | `9bed3cf` | NOT RUN |
| LAB-12-E7 | k3s | 기본 VM, crd 모드, 초기 identity 0개 | [week12/e7-identity-count.sh](week12/e7-identity-count.sh), 정리는 `--cleanup` | `9bed3cf` | NOT RUN |
| LAB-05-E1 | k3s | 기본 VM, 이미지 다운로드, 빈 Pod 이름 | [week05/e1-pods.sh](week05/e1-pods.sh) | `9bed3cf` | NOT RUN |
| LAB-05-E2 | k3s | E1의 두 Pod가 Running | [week05/e2-veth.sh](week05/e2-veth.sh) | `9bed3cf` | NOT RUN |
| LAB-05-E1 정리 | k3s | E1의 Pod, 이어서 관찰할 때 원고 E8 이후 | [week05/cleanup.sh](week05/cleanup.sh) | `9bed3cf` | NOT RUN |
| 하이픈 하나가 응답을 바꾸는가? | k3s | 12주차 E1, 앞 글 정책 제거 | [week12/part2/hyphen.sh](week12/part2/hyphen.sh) | `9bed3cf` | NOT RUN |
| 무효한 조합은 `VALID`에 어떻게 보이나? | k3s | 12주차 E1, 무효 정책의 선택자에 해당하는 Pod 없음 | [week12/part2/invalid.sh](week12/part2/invalid.sh) | `9bed3cf` | NOT RUN |
| 2편 공통 정리 | k3s | 2편에서 만든 정책 또는 라벨 | [week12/part2/cleanup.sh](week12/part2/cleanup.sh) | `9bed3cf` | NOT RUN |
