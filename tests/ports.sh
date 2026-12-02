#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
source <(sed '$d' xb)
require_root() { :; }

log=$(mktemp)
trap 'rm -f -- "$log"' EXIT
ufw() {
    if [[ $* == status ]]; then printf 'Status: active\n'; return 0; fi
    printf '%s\n' "$*" >> "$log"
}
firewall-cmd() {
    printf '%s\n' "$*" >> "$log"
    case "$*" in
        --state) return "${mock_state:-1}" ;;
        --get-default-zone) printf 'public\n' ;;
        *--list-forward-ports) printf '%s\n' "${mock_existing:-}" ;;
        *--query-*) return "${mock_query:-1}" ;;
        '--permanent '*--add-forward-port=*) return "${mock_persist_rc:-0}" ;;
    esac
}

ports_menu <<< $'2\n2\n0\n65536\n20020-20000\n20000-20020\ny\n0'
grep -Fxq 'allow 20000:20020/udp' "$log"
ports_menu <<< $'3\n1\n443\ny\n0'
grep -Fxq -- '--force delete allow 443/tcp' "$log"
: > "$log"
ports_menu <<< $'2\n1\n22\nn\n0'
if grep -q 'allow' "$log"; then exit 1; fi
if mock_state=0 ports_menu </dev/null; then exit 1; fi
unset -f ufw
: > "$log"
mock_state=0 ports_menu <<< $'4\n41866\n20000-20020\n\ny\n0'
grep -Fxq -- '--zone=public --add-forward-port=port=20000-20020:proto=udp:toport=41866' "$log"
grep -Fxq -- '--permanent --zone=public --add-forward-port=port=20000-20020:proto=udp:toport=41866' "$log"
: > "$log"
mock_state=0 mock_query=0 ports_menu <<< $'5\n41866\n20000-20020\n\ny\n0'
grep -Fxq -- '--permanent --zone=public --remove-forward-port=port=20000-20020:proto=udp:toport=41866' "$log"
: > "$log"
mock_state=0 mock_existing='port=20010-20030:proto=udp:toport=4443:toaddr=' ports_menu <<< $'4\n41866\n20000-20020\n\n0'
if grep -q -- '--add-forward-port' "$log"; then exit 1; fi
: > "$log"
mock_state=0 mock_persist_rc=1 ports_menu <<< $'4\n41866\n20000-20020\n\ny\n0'
grep -Fxq -- '--zone=public --remove-forward-port=port=20000-20020:proto=udp:toport=41866' "$log"
printf '端口管理模拟测试通过\n'
