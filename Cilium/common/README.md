# 기본 환경 만들기

Apple Silicon Mac에서 Lima 2.x와 `study-labs` 체크아웃을 준비한다. 아래 명령은 독자가 실행한다.

```bash
# Mac의 study-labs 루트에서
limactl validate Cilium/vm/cilium-lab.yaml
limactl start --name=cilium-lab --tty=false Cilium/vm/cilium-lab.yaml
limactl shell cilium-lab
```

정의의 기본 체크아웃 경로는 `~/IdeaProjects/study-labs`다. 다른 위치에 받은 경우 시작 명령에 아래 옵션을 추가한다. `jq`로 경로를 문자열로 인코딩하므로 공백이 있는 경로도 쓸 수 있다.

```bash
# Mac의 study-labs 루트에서
limactl start --name=cilium-lab --tty=false \
  --set ".mounts[0].location = $(pwd -P | jq -Rs 'rtrimstr("\n")')" \
  Cilium/vm/cilium-lab.yaml
```

Cilium 설치 전 상태를 보려면 `limactl start`에 `--param installCilium=false`를 더하고, VM 안에서 `bash common/install-cilium.sh`로 설치한다. 순서는 [3주차 안내](../week03/README.md)에 있다.

```bash
# VM 안에서
cd /mnt/study-labs/Cilium
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
bash common/doctor.sh
```

`doctor.sh`는 이름, kubeconfig/context, 노드 구성을 확인한 뒤 k3s 옵션, 기동 로그, Cilium의 KPR, iptables, Cilium 상태와 연결 테스트를 점검한다. 마지막 검사는 Cilium CLI 연결 테스트 객체를 생성한다. 실패 시 `sudo journalctl -u k3s`, `/var/log/cloud-init-output.log`, doctor 로그를 확인한다. kubeconfig 모드 644와 containerd AppArmor 해제는 이 단일 노드 실습 VM을 전제로 한다.

VM 초기 설정은 Cilium이 준비되면 완료 표식을 기록한다. 이후 부팅은 provision에서 설치 작업을 건너뛴다. 첫 설치가 중단되면 다음 부팅에서 미완료 단계를 이어 간다. 설치 도중 남은 Helm 초기 릴리스는 이 provision의 설치 시도 기록이 있을 때만 자동으로 정리한 뒤 다시 설치한다. 이전 정의에서 중단되어 그 기록이 없는 초기 릴리스는 로그와 Helm 상태를 확인한다.

## Grafana 대시보드

`installCilium=true`(기본)로 만든 VM은 생성 때 Cilium 공식 Prometheus + Grafana 예제(`cilium-monitoring` 네임스페이스)도 함께 설치한다. 별도 로그인 없이 Mac 브라우저에서 연다.

| 주소 | 내용 |
|---|---|
| http://localhost:3000 | Grafana. Cilium Metrics, Cilium Operator, Hubble, Hubble L7 HTTP 대시보드 |
| http://localhost:9090 | Prometheus |

- 한 번에 하나의 VM만 켠다(3000, 9090 포트 충돌). `create-vm.sh`는 다른 cilium-lab* VM을 멈춘다.
- `installCilium=false`로 만든 VM은 Cilium을 설치한 뒤 `bash common/install-monitoring.sh`를 실행한다. week04 `e3-install-multipool.sh`는 설치 끝에 이를 자동 호출한다. `e2-install-small-pool.sh`로 만든 VM에는 설치하지 않는다. 노드 몫이 `/29`라 Grafana와 Prometheus 파드가 실습에 쓸 IP를 차지한다.
- 이미 만든 VM에는 `install-monitoring.sh` 머리말의 `helm upgrade`로 지표를 켠 뒤 같은 스크립트를 실행한다. Cilium 에이전트가 재시작한다.
- 매니페스트는 v1.20.5 태그에서 받아 sha256으로 검증한다. 설치 실패는 VM 생성을 막지 않으며 위 스크립트를 다시 실행하면 된다.
- Pod IP 사용률 같은 IPAM 지표는 Prometheus 화면에서 `cilium_ip_addresses`, `cilium_ipam_capacity`로 조회한다(week04 E11 참고).

증적은 VM의 `$HOME/cilium-lab-evidence`에 남는다. `LAB_EVIDENCE_DIR`로 VM 내부의 다른 쓰기 가능한 절대 경로를 지정할 수 있다. 코드 마운트는 읽기 전용이다. 변경 전 설정과 복구 정보는 VM 사용자 홈의 `~/.local/state/cilium-lab`에 별도로 저장한다.

새 실습은 `common/lib.sh`를 source하고 쓰기 전에 `require_context`를 호출한다. `LAB_OWNER`를 실습 소유자로 지정한 뒤 `owned_apply`와 `owned_delete`를 사용한다. 실습 네임스페이스는 해당 실습 전용으로 사용한다. 정리 시 이전 버전에서 만든 소유 표시 없는 객체는 남긴다. Helm 값은 `lab_change_helm`과 `lab_restore_helm`으로 이전 값을 저장하고 복구한다. 변경 이후 다른 설정이 감지되면 저장 파일을 보존하고 복구를 멈춘다.
