#!/usr/bin/env bash
# 쓰기: Cilium 공식 Prometheus + Grafana 예제를 cilium-monitoring 네임스페이스에 설치한다.
# VM 생성 때(provision)와 installCilium=false 로 만든 VM에서 Cilium 을 설치한 뒤 함께 쓴다.
# 사용(VM 안): bash common/install-monitoring.sh
# 접속: Mac 브라우저에서 http://localhost:3000 (Grafana, 로그인 없음), http://localhost:9090 (Prometheus)
#   VM 안의 systemd 서비스(cilium-lab-*-forward)가 두 포트를 0.0.0.0 으로 열면 Lima 가 Mac 으로 전달한다.
# 전제: Cilium 이 vm/cilium-lab-values.yaml 의 prometheus/hubble.metrics 값으로 설치되어 있다.
#   기존 VM 은 'helm upgrade cilium cilium --repo https://helm.cilium.io --version 1.20.5 -n kube-system --reuse-values --set prometheus.enabled=true --set operator.prometheus.enabled=true --set hubble.metrics.enabled="{dns,drop,tcp,flow,port-distribution,icmp,http}"' 로 켠다.
set -euo pipefail
[[ "$(hostname -s)" == lima-* ]] || { echo "중단: Lima VM 안에서 실행한다" >&2; exit 1; }
[[ $EUID -eq 0 ]] || exec sudo bash "$0" "$@"   # systemd 서비스 등록에 root 가 필요하다(provision 은 이미 root)
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
# helm/curl 이 cwd 의 파일에 끌려가지 않도록 임시 디렉터리에서 실행한다.
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
cd "$work"

version=1.20.5
url="https://raw.githubusercontent.com/cilium/cilium/v$version/examples/kubernetes/addons/prometheus/monitoring-example.yaml"
sha256=9389ff939fe101b309c6c885d258fa8afb80edf3094ff460e07c88c2d731f7e7

kubectl -n kube-system get daemonset cilium >/dev/null 2>&1 || { echo "중단: Cilium 이 먼저 설치되어 있어야 한다" >&2; exit 1; }
if [[ "$(kubectl -n kube-system get configmap cilium-config -o jsonpath='{.data.prometheus-serve-addr}')" == "" ]]; then
  echo "중단: Cilium 지표(prometheus.enabled)가 꺼져 있다. 이 파일 머리말의 helm upgrade 를 먼저 실행한다" >&2
  exit 1
fi

curl -fsSL -o monitoring.yaml "$url"
printf '%s  %s\n' "$sha256" monitoring.yaml | sha256sum --check
# 대시보드 ConfigMap 이 client-side apply 의 어노테이션 한도(256KiB)에 걸리므로 server-side 로 적용한다.
kubectl apply --server-side --force-conflicts -f monitoring.yaml
kubectl -n cilium-monitoring rollout status deployment/prometheus --timeout=300s
kubectl -n cilium-monitoring rollout status deployment/grafana --timeout=300s

# Mac 에서 열 수 있게 두 서비스를 VM 의 0.0.0.0 포트로 연다. Lima 가 VM 에서 새로 열린 포트를 Mac 으로 전달한다.
# kubectl port-forward 는 서비스 하나만 받으므로 서비스마다 유닛을 만든다.
forward() { # 이름 포트
  cat > "/etc/systemd/system/cilium-lab-$1-forward.service" <<UNIT
[Unit]
Description=Cilium lab $1 port-forward
After=k3s.service network-online.target
Wants=k3s.service

[Service]
Environment=KUBECONFIG=/etc/rancher/k3s/k3s.yaml
ExecStart=/usr/local/bin/kubectl -n cilium-monitoring port-forward --address 0.0.0.0 svc/$1 $2:$2
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT
}
rm -f /etc/systemd/system/cilium-lab-portforward.service
forward grafana 3000
forward prometheus 9090
systemctl daemon-reload
systemctl enable --now cilium-lab-grafana-forward.service cilium-lab-prometheus-forward.service
echo "Grafana    http://localhost:3000  (Mac 브라우저, 로그인 없음)"
echo "Prometheus http://localhost:9090"
