#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
source <(sed '$d' xb)
require_root() { :; }

systemctl() {
    if [[ $1 == show ]]; then
        printf '%s\n' "${mock_invocation:-0123456789abcdef0123456789abcdef}"
        return 0
    fi
    printf '%s\n' "${mock_state:-active}"
    [[ ${mock_state:-active} == active ]]
}

ss() {
    case "$*" in
        *'-t sport = :80') printf 'LISTEN 0 511 0.0.0.0:80 0.0.0.0:* users:(("nginx",pid=11,fd=9))\n' ;;
        *'-u sport = :11645') printf 'UNCONN 0 0 *:11645 *:* users:(("xboard-node",pid=42,fd=11))\n' ;;
        *'-'[tu]' sport = :443') return 0 ;;
        *) return 1 ;;
    esac
}

journalctl() {
    [[ ${mock_journal_failed:-0} == 0 ]] || return 1
    if [[ $* == *'_SYSTEMD_INVOCATION_ID=0123456789abcdef0123456789abcdef'* ]]; then
        printf '%s\n' "${mock_current_logs-${mock_logs:-}}"
    else
        printf '%s\n' "${mock_logs:-}"
    fi
}

mock_logs=$'ERROR failed to apply runtime cert config error=obtain certificate: HTTP 403 - Invalid response from http://node.example.com/.well-known/acme-challenge/fixture-secret: 400\nINFO config updated'
report=$(mock_state=failed node_doctor 2>&1 <<< $'1\n11645')
[[ $report == *'正在监听 11645/UDP'* && $report == *'ACME HTTP-01 验证收到了错误响应'* && $report == *nginx* ]]
[[ $report != *fixture-secret* && $report != *'面板鉴权'* ]]

mock_logs+=$'\nINFO cert: material updated, has_cert=true'
report=$(node_doctor 2>&1 <<< $'0')
[[ $report != *'ACME HTTP-01'* && $report == *'所查日志未发现常见错误'* ]]

mock_logs='WARN hysteria requires TLS certificate files on disk'
report=$(mock_current_logs='INFO [hysteria2:11645] started, 5 users' node_doctor 2>&1 <<< 0)
[[ $report == *'本次启动的日志'* && $report == *'所查日志未发现常见错误'* ]]
[[ $report != *'证书缺失'* && $report != *'菜单 18'* && $report != *'tls insecure'* ]]
report=$(node_doctor 2>&1 <<< 0)
[[ $report == *'证书缺失或加载失败'* && $report != *'菜单 18'* ]]
report=$(mock_current_logs='ERROR failed to apply runtime cert config mode=http error=obtain certificate: Invalid response from http://node.example.com/.well-known/acme-challenge/fixture-secret: 400' node_doctor 2>&1 <<< 0)
[[ $report == *'ACME HTTP-01 验证收到了错误响应'* && $report == *'菜单 18'* && $report != *fixture-secret* ]]
report=$(mock_invocation=invalid node_doctor 2>&1 <<< 0)
[[ $report == *'无法确认本次启动的日志范围'* && $report != *'缺少或加载证书失败'* ]]

mock_logs=$'ERROR transport "xhttp" is not supported by sing-box kernel; use xray kernel instead\nERROR bind: address already in use\nERROR failed to fetch config: status 401: invalid token'
report=$(mock_state=failed node_doctor 2>&1 <<< $'2\n100-200\n443')
[[ $report == *'服务状态为 failed'* && $report == *'请输入单个服务端口'* && $report == *'未监听 443/TCP'* ]]
[[ $report == *'VLESS XHTTP 请核对是否选了 Xray'* && $report == *'端口被占用'* && $report == *'面板鉴权'* ]]
report=$(mock_journal_failed=1 node_doctor 2>&1 </dev/null)
[[ $report == *'无法读取日志'* ]]
# Exercise the same menu numbers on both the installer and diagnostics.
for node_type in {1..13}; do
    selected_kernel=$(prompt_protocol_kernel "$node_type" singbox 2>/dev/null <<< '')
    if [[ $node_type == 13 ]]; then
        [[ $selected_kernel == xray ]]
    else
        [[ $selected_kernel == singbox ]]
    fi
    case "$node_type" in
        1|6|7)
            report=$(node_doctor 2>&1 <<< "$node_type"$'\n11645')
            [[ $report == *'正在监听 11645/UDP'* ]]
            ;;
        5|8|9|12)
            report=$(node_doctor 2>&1 <<< "$node_type"$'\n\n443')
            [[ $report == *'未监听 443/TCP'* && $report == *'未监听 443/UDP'* ]]
            ;;
        *)
            report=$(node_doctor 2>&1 <<< "$node_type"$'\n443')
            [[ $report == *'未监听 443/TCP'* ]]
            ;;
    esac
    if [[ $node_type != 1 ]]; then [[ $report != *'启用了 Hy2 跳跃'* ]]; fi
done
[[ $(prompt_protocol_kernel 2 xray 2>/dev/null <<< '') == xray ]]
printf '节点诊断模拟测试通过\n'
