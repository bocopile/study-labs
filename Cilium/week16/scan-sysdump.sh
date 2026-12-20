#!/usr/bin/env bash
# sysdump zip 의 공유 전 점검(로컬, 읽기 전용). 클러스터와 네트워크를 쓰지 않는다. 내용을 화면에 내지 않고 파일별 의심 패턴의 줄 수만 낸다.
# 사용(VM 안): bash week16/scan-sysdump.sh cilium-sysdump-<시각>.zip
# 동작: 700 권한의 임시 폴더에 풀고, 파일마다 줄 수를 세고, 끝날 때 임시 폴더를 지운다. zip 자체는 바꾸지 않는다.
# 세는 것: PEM 시작 줄, 비밀 이름(token, secret, password, authorization, api key, cookie) 뒤의 값, IPv4 주소, 40자 넘는 긴 문자열.
# 한계: 패턴 기반이라 값이 없다는 증명이 아니다. 이 점검을 통과해도 공유 전에 helm 값 파일, Hubble 플로우 파일, 로그를 직접 열어 본다.
# 점검 결과의 파일 이름에는 노드와 Pod 이름이 들어 있다. 이 출력을 공유하려면 mask.sh 를 거친다.
set -euo pipefail
zip="${1:?사용: bash week16/scan-sysdump.sh <sysdump zip>}"
[[ -f "$zip" ]] || { echo "파일이 없다: $zip" >&2; exit 2; }
command -v unzip >/dev/null || { echo "unzip 이 없다" >&2; exit 2; }
umask 077
d="$(mktemp -d)"
trap 'rm -rf "$d"' EXIT
unzip -q -o "$zip" -d "$d"

P_PEM='-----BEGIN [A-Z ]+-----'
P_KEY='(token|secret|passw[a-z]*|authorization|api[-_ ]?key|cookie)[a-z_-]*["'"'"']? *[:=] *"?[^[:space:],;"]+'
P_IP='([0-9]{1,3}\.){3}[0-9]{1,3}'
P_LONG='[A-Za-z0-9+/=]{40,}'
count() { grep -a -c -i -E -- "$1" "$2" || true; }

printf '%6s %6s %6s %6s  %s\n' PEM 비밀값 IPv4 긴값 파일
while IFS= read -r f; do
  printf '%6s %6s %6s %6s  %s\n' "$(count "$P_PEM" "$f")" "$(count "$P_KEY" "$f")" "$(count "$P_IP" "$f")" "$(count "$P_LONG" "$f")" "${f#"$d"/}"
done < <(find "$d" -type f | LC_ALL=C sort)

echo
echo "공유 전에 직접 열어 볼 파일(이름 기준): helm 값, Hubble 플로우, ConfigMap, 로그"
find "$d" -type f | LC_ALL=C sort | grep -i -E 'helm-values|hubble-flows|configmap' | sed "s#^$d/##" || echo "(해당 이름의 파일 없음)"
