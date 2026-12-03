#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
source <(sed '$d' xb)
require_root() { :; }

systemctl() {
    if [[ $1 == show ]]; then
        case "$3" in
            NRestarts) printf '%s\n' "${mock_restarts:-0}"; return 0 ;;
            ActiveEnterTimestamp) date -R; return 0 ;;
            InvocationID)
                if [[ -n ${mock_restart_marker:-} && -s $mock_restart_marker ]]; then
                    printf '%s\n' fedcba9876543210fedcba9876543210
                    return 0
                fi
                ;;
        esac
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
        if [[ -n ${mock_restart_marker:-} ]]; then printf 'restarted\n' > "$mock_restart_marker"; fi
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
[[ $report == *'ACME HTTP-01'* ]]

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
# A fresh invocation in a restart loop must include the preceding failed attempt.
mock_logs=$'ERROR failed to apply runtime cert config mode=http error=HTTP 429 urn:ietf:params:acme:error:rateLimited - retry after 2026-12-02 23:34:07 UTC\nWARN hysteria requires TLS certificate files on disk\nERROR failed to start kernel error=TLS required\nERROR node service exited with error instance=fixture node_id=25 error=initial setup\nScheduled restart job, restart counter is at 38.'
report=$(mock_restarts=38 mock_current_logs='INFO config watcher started' node_doctor 2>&1 <<< 0)
[[ $report == *'以下包含前次启动'*'节点 ID：25'*'服务自动重启'*'HTTP 429'*'本机 TCP 80 监听'*nginx*'TLS required'*'本机端口检查'* ]]
[[ $report == *'2026-12-03 07:34:07'*'菜单 18'* && $report != *'所查日志未发现常见错误'* ]]
marker=$(mktemp)
trap 'rm -f -- "$marker"' EXIT
report=$(mock_restart_marker="$marker" mock_current_logs='INFO panel starting' node_doctor 2>&1 <<< 0)
[[ $report == *'查询期间发生重启'*'节点 ID：25'*'HTTP 429'* ]]
mock_logs=$'ERROR failed to apply runtime cert config mode=dns error=no such host\nERROR out of memory\nERROR failed to load config: yaml: unmarshal errors\nERROR connect: connection refused'
report=$(mock_state=failed node_doctor 2>&1 <<< 0)
[[ $report == *'DNS 证书验证失败'*'域名解析失败'*'连接超时、拒绝或不可达'*'内存不足'*'配置读取或解析失败'* ]]
report=$(mock_logs='ERROR panic: fixture-secret' node_doctor 2>&1 <<< 0)
[[ $report == *'菜单 8 查看完整报错'* && $report != *fixture-secret* && $report != *'所查日志未发现常见错误'* ]]

# Exercise the same menu numbers on both the installer and diagnostics.
for node_type in {1..12}; do
    selected_kernel=$(prompt_protocol_kernel "$node_type" singbox 2>/dev/null <<< '')
    if [[ $node_type == 2 ]]; then
        [[ $selected_kernel == xray ]]
    else
        [[ $selected_kernel == singbox ]]
    fi
    case "$node_type" in
        2)
            report=$(node_doctor 2>&1 <<< $'2\n443')
            [[ $report == *'1. Hysteria 2（Hy2）'*'2. VLESS'*'未监听 443/TCP'* ]]
            [[ $report != *'VLESS 传输方式'* && $report != *'13. VLESS'* ]]
            ;;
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
[[ $(prompt_node_type '退出' 2>/dev/null <<< $'13\n2') == 2 ]]
[[ $(prompt_protocol_kernel 2 xray 2>/dev/null <<< 1) == singbox ]]
printf '节点诊断模拟测试通过\n'
