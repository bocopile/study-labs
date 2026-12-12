# 12주차 Network Policy

실습과 2편의 실행 로그는 VM의 `$HOME/cilium-lab-evidence/`에 저장된다. `LAB_EVIDENCE_DIR`로 VM 내부의 다른 절대 경로를 지정할 수 있다.

`cilium-lab` VM의 `/mnt/study-labs/Cilium`에서 아래 순서로 하나씩 실행한다. 2편을 이어서 실행할 때는 E6 전체 정리를 2편 뒤로 미룬다.

| 순서 | 실행 | 확인 |
| --- | --- | --- |
| E1 | `bash week12/e1-setup.sh` | `w12-lab`이 이미 있으면 중지한다. 이미지 pull과 httpd 기동을 포함해 120초 안에 준비되지 않으면 `kubectl -n w12-lab describe pod`로 원인을 보고 E6으로 정리한다. |
| E2 | `bash week12/e2-port-policy.sh` | 기존 정책을 확인하고 정책 적용 전 8080과 9113의 응답을 확인한다. 적용 후 9113 정책 drop과 8080 응답을 대조한다. |
| E3 | `bash week12/e3-identity.sh` | E1의 Pod IP, identity, IP cache를 대조한다. |
| E4 | `bash week12/e4-policymap.sh` | E2 정책이 필요하다. 출력에서 webserver의 endpoint 번호를 읽어 입력한다. 스크립트의 첫 인자로 번호를 줄 수도 있다. |
| E5 | `bash week12/e5-drop.sh` | E2 정책이 필요하다. monitor 출력에서 이번 9113 요청의 Pod IP, 목적 포트, endpoint 번호를 확인한다. |
| E6 | `bash week12/cleanup.sh` | E1의 네임스페이스와 잔여 정책을 정리한다. E2 정책만 되돌리려면 `bash week12/cleanup.sh --policy-only`를 실행한다. |
| E7 | `bash week12/e7-identity-count.sh` 후 `bash week12/e7-identity-count.sh --cleanup` | 독립 실습이다. crd 모드와 초기 identity 0개가 필요하다. 실패했을 때도 `--cleanup`을 사용한다. identity가 남으면 Operator가 정리한 뒤 다시 실행한다. |

## 원고와 다른 점

- 각 파일을 독립 셸에서 실행하므로 `W12_STOP` 대신 E1의 Ready 대기가 성공하면 완료 표식을 남긴다. 이후 단계는 완료 표식과 Pod 소유권·Ready 상태를 확인하고 `WEB_IP`를 다시 읽는다. 네임스페이스 삭제에는 원고의 라벨과 공통 소유권을 모두 요구한다.
- E2는 `w12-lab`의 CNP 또는 NetworkPolicy, 클러스터 범위 CCNP가 있으면 멈춘다. E2·E5와 2편의 차단 판정은 curl 시간 초과와 같은 시도의 Hubble `POLICY_DENIED` 이벤트를 함께 요구한다. Pod IP, 출발·목적 TCP 포트, 시작 시각을 대조한다. 일치하는 이벤트가 없으면 미판정이다.
- E5는 충돌을 피하기 위해 임시 파일 경로를 매번 생성한다. monitor 출력은 화면에 표시하며 임시 파일은 종료할 때 지운다.
- E7은 별도 `--cleanup`으로 원고의 삭제 블록을 실행한다. 네임스페이스가 이미 있으면 그대로 중지한다. `run-id`가 identity에 포함되는지와 두 시점의 identity 수 및 번호는 출력으로 확인한다.

## 2편 실행 순서

1. E1의 Pod를 유지한다. E2까지 실행했다면 `bash week12/cleanup.sh --policy-only`로 E2 정책을 지운다. 전체 E6을 이미 실행했다면 E1을 다시 실행한다.
2. `bash week12/part2/hyphen.sh`로 원고의 AND/OR 네 단계를 실행한다.
3. `bash week12/part2/invalid.sh`로 무효 정책의 `VALID`와 메시지를 확인한다.
4. `bash week12/part2/cleanup.sh`로 두 정책과 테스트 라벨을 정리한다. 도중에 멈췄을 때도 이 명령을 먼저 실행한다. `bash week12/cleanup.sh`로 네임스페이스를 삭제한다.

2편은 원고의 대기 시간과 두 정책 이름을 유지한다. 시작 전에 기존 NetworkPolicy와 test 라벨을 추가 확인하고, 무효 정책을 넣기 전에 해당 선택자의 Pod가 없는지 확인한다. 라벨 복구에는 원래 값과 Pod UID를 기록해 사용한다. 응답 표가 어긋나면 `kubectl get cnp,ccnp -A`와 Pod 라벨을 확인한다.

실행 상태는 전체 NOT RUN이다. 별도의 다중 노드 예제는 [extra](extra/README.md)에 있다.
