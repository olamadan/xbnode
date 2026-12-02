#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
source <(sed -e '$d' -e 's@"/etc/@"$tmp/etc/@g' xb)
require_root() { :; }
ensure_config_dir() { mkdir -p "$CONFIG_DIR"; }
flock() { return "${mock_lock:-0}"; }
sleep() { :; }
date() {
    if [[ $* == +%s ]]; then command date -d '2026-12-02 22:20:00 UTC' +%s;
    else command date "$@"; fi
}
mkdir -p "$NODE_DIR"
printf 'fixture\n' > "$NODE_CONFIG"
fixture_invocation=0123456789abcdef0123456789abcdef
systemctl() {
    case "$1" in
        is-active)
            if [[ ${*: -1} == nginx.service ]]; then return "${mock_nginx_unit:-0}"; fi
            return 0
            ;;
        show) printf '%s\n' "$fixture_invocation" ;;
        stop)
            if [[ $2 == "$NODE_SERVICE" ]]; then printf 'stop node\n' >> "$tmp/actions";
            else printf 'stop nginx\n' >> "$tmp/actions"; touch "$tmp/stopped"; fi
            ;;
        start) printf 'start nginx\n' >> "$tmp/actions"; rm -f "$tmp/stopped" ;;
        restart) printf 'restart node\n' >> "$tmp/actions"; return "${mock_restart:-0}" ;;
        *) return 1 ;;
    esac
}
ss() {
    if [[ ${mock_owner:-nginx} != free && ! -f $tmp/stopped ]]; then
        printf 'LISTEN 0 511 [::]:80 [::]:* users:(("%s",pid=11,fd=9))\n' "${mock_owner:-nginx}"
    fi
}
journalctl() {
    if [[ $* == *"_SYSTEMD_INVOCATION_ID=$fixture_invocation" ]]; then
        printf '%s\n' "${mock_current_logs:-}"
    elif [[ $* == *'_SYSTEMD_INVOCATION_ID='* ]]; then
        return 1
    else
        printf '%s\n' "${mock_recent_logs:-}"
    fi
}
: > "$tmp/actions"
cert_http_retry > "$tmp/screen" 2>&1 <<< 0
[[ ! -s $tmp/actions ]]
cert_http_retry > "$tmp/screen" 2>&1 </dev/null
[[ ! -s $tmp/actions ]]
if mock_owner=apache2 cert_http_retry > "$tmp/screen" 2>&1 <<< 1; then exit 1; fi
[[ ! -s $tmp/actions ]]
if mock_nginx_unit=3 cert_http_retry > "$tmp/screen" 2>&1 <<< 1; then exit 1; fi
[[ ! -s $tmp/actions ]]
report=$(cat "$tmp/screen")
[[ $report == *'宝塔'*'软件商店 → 已安装 → Nginx → 设置'*'重新选 18'* ]]
if mock_lock=1 cert_http_retry > "$tmp/screen" 2>&1 <<< 1; then exit 1; fi
[[ ! -s $tmp/actions ]]
mock_limit='HTTP 429 urn:ietf:params:acme:error:rateLimited, retry after 2026-12-02 22:22:39 UTC'
if mock_recent_logs=$mock_limit cert_http_retry > "$tmp/screen" 2>&1 <<< 1; then exit 1; fi
[[ ! -s $tmp/actions && $(cat "$tmp/screen") == *'2026-12-03 06:22:39（北京时间），还需 2 分 39 秒'* ]]
report=$(mock_recent_logs=$mock_limit doctor_logs)
[[ $report == *'Let’s Encrypt 拒绝签发（HTTP 429）'*'06:22:39（北京时间）'* ]]
for cert_error in "$mock_limit" 'ERROR failed to apply runtime cert config'; do
    : > "$tmp/actions"
    if mock_current_logs=$cert_error cert_http_retry > "$tmp/screen" 2>&1 <<< ''; then exit 1; fi
    [[ ! -f $tmp/stopped && $(cat "$tmp/actions") == $'stop nginx\nrestart node\nstop node\nstart nginx' ]]
    [[ $(cat "$tmp/screen") == *'已暂停 Xboard-Node 自动重试'* ]]
done
# Failed restart and missing confirmation must both restore Nginx.
for mock_restart in 1 0; do
    : > "$tmp/actions"
    if cert_http_retry > "$tmp/screen" 2>&1 <<< 1; then exit 1; fi
    [[ ! -f $tmp/stopped && $(cat "$tmp/actions") == $'stop nginx\nrestart node\nstart nginx' ]]
done
: > "$tmp/actions"
mock_current_logs=$'cert: material updated, has_cert=true\nINFO [hysteria2:21564] started, 5 users' cert_http_retry > "$tmp/screen" 2>&1 <<< ''
[[ -f $tmp/stopped && $(cat "$tmp/actions") == $'stop nginx\nrestart node' ]]
: > "$tmp/actions"
mock_owner=free mock_recent_logs="${mock_limit/22:22:39/22:19:59}" mock_current_logs=$'certificate obtained successfully\nINFO [hysteria2:21564] started, 5 users' cert_http_retry > "$tmp/screen" 2>&1 <<< ''
[[ $(cat "$tmp/actions") == 'restart node' ]]
printf 'HTTP 证书重试模拟测试通过\n'
