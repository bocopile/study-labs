# 3주차: Cilium 시작하기 (책 3장)

Lima VM의 k3s 단일 노드에 Cilium 1.20.5를 설치하고 샘플 앱, L3/L4와 L7 정책, Hubble을 확인한다.

## 1. VM 만들기 (Mac, `study-labs` 루트)

설치 전 상태를 보려면 Cilium 자동 설치를 끄고 만든다.

```bash
limactl start --name=cilium-lab --tty=false --param installCilium=false Cilium/vm/cilium-lab.yaml
limactl shell cilium-lab
```

clone 위치가 `~/IdeaProjects/study-labs`가 아니면 [기본 환경 안내](../common/README.md)의 마운트 옵션을 함께 준다. 같은 이름의 VM이 있으면 먼저 `limactl delete -f cilium-lab`으로 지운다. VM 안의 상태와 증적이 함께 없어진다.

## 2. 실습 (VM 안)

```bash
cd /mnt/study-labs/Cilium
week03/e0-before-install.sh      # 설치 전 NotReady
bash common/install-cilium.sh    # Cilium 설치
cilium status --wait
week03/e1-status.sh
week03/e2-kpr.sh
week03/e3-sample-app.sh
week03/e4-policy.sh
week03/e5-hubble.sh
week03/cleanup.sh
```

출력은 VM의 `$HOME/cilium-lab-evidence/`에 남는다. 설치까지 자동으로 마친 VM에서는 `e0`를 건너뛰고 `e1`부터 실행한다.

## 블로그 결과 이미지 자리

| 번호 | 스크립트 | 담을 화면 |
| --- | --- | --- |
| 1 | `week03/e0-before-install.sh` | kubectl get nodes, describe node의 Ready 조건, get pods -A |
| 2 | `common/install-cilium.sh` | helm 설치 출력, cilium status --wait, kubectl get nodes |
| 3 | `week03/e1-status.sh` | cilium status와 DaemonSet, Deployment |
| 4 | `week03/e2-kpr.sh` | KubeProxyReplacement 줄과 KUBE-SERVICES 행 수 |
| 5 | `week03/e3-sample-app.sh` | kubectl get pods,endpointslices -o wide |
| 6 | `week03/e3-sample-app.sh` | Pod IP, ClusterIP, DNS 이름 세 요청의 상태 코드 |
| 7 | `week03/e4-policy.sh` | 정책 적용 전 unauthorized-client 요청 |
| 8 | `week03/e4-policy.sh` | L3/L4 정책 적용 뒤 두 클라이언트 |
| 9 | `week03/e4-policy.sh` | L7 정책 적용 뒤 두 경로의 상태 코드 |
| 10 | `week03/e5-hubble.sh` | Relay 켠 뒤 hubble status |
| 11 | `week03/e5-hubble.sh` | hubble observe 세 조회 결과 |

## 검증 상태

| 실습 | 상태 |
| --- | --- |
| `--param installCilium=false` VM 생성, `install-cilium.sh` | NOT RUN |
| E0~E5, cleanup | NOT RUN |

`[예상 - 미검증]` 주석은 실행 결과가 아니다.

책과 같은 kind 3노드 시연은 [extra/](extra/README.md)에 있다.
