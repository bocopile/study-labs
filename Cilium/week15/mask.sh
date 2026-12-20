# 15주차 플로우 출력 마스킹. 부작용이 없는 함수만 둔다(source 해도 셸 옵션을 바꾸지 않는다).
# 스크립트(lib-week.sh)와 블로그의 수동 명령(source week15/mask.sh)이 같은 파일을 쓴다.
# 목적은 공유 로그와 결과 화면에 값이 남지 않게 하는 것이다. 완전한 비식별화는 보장하지 않으므로 공유 전에 눈으로 한 번 더 확인한다.
# Flow 필드 이름은 Cilium v1.20.5 api/v1/flow/flow.proto 기준이다(2026-12-19 확인, 요약 도구 경유).

# 한 줄에 JSON 하나(hubble observe -o json, Exporter 파일의 한 줄)를 읽어 값을 지운 JSON을 한 줄씩 낸다.
# 지우는 것: IP, MAC(ethernet), 노드 이름과 라벨, uuid, 시각, 요약 문장, 터널과 인터페이스 정보, DNS 응답 IP.
# 바꾸는 것: HTTP 헤더 값은 <masked>(이미 HUBBLE_REDACTED이면 그대로), URL의 쿼리와 fragment는 제거.
# 남기는 것: verdict, 이유, 관측 지점, 네임스페이스, 파드 이름, 라벨, 포트, HTTP 메서드와 상태 코드, 헤더 이름, DNS 질의 이름.
# 파드 이름과 DNS 질의 이름은 실습 값(합성, example.com)이라 남긴다. 실제 클러스터의 출력이면 이 값도 바꾼다.
mask_flows() {
  jq -c '
    (.flow // .)
    | del(.IP, .ethernet, .node_name, .node_labels, .uuid, .time, .source_names, .Summary,
          .interface, .trace_context, .socket_cookie, .cgroup_id, .file, .ip_trace_id, .tunnel)
    | if (.l7.http? // null) then
        .l7.http |= (
          (if .url then .url |= sub("[?#].*$"; "") else . end)
          | (if .headers then .headers |= map(if .value == "HUBBLE_REDACTED" then . else .value = "<masked>" end) else . end)
        )
      else . end
    | if (.l7.dns? // null) then .l7.dns |= del(.ips) else . end
  '
}

# 텍스트 출력(hubble observe, 메트릭)에서 IPv4와 IPv6 주소, MAC으로 보이는 문자열을 가린다. 패턴 기반이라 놓치는 형식이 있을 수 있다.
mask_text() {
  sed -E 's/([0-9]{1,3}\.){3}[0-9]{1,3}/<ip>/g; s/[0-9a-fA-F:]*::[0-9a-fA-F:]*/<ip6>/g; s/([0-9a-fA-F]{1,4}:){3,7}[0-9a-fA-F]{1,4}/<ip6>/g'
}
