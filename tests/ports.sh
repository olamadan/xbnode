#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
log=$(mktemp)
mock_lock_file=$(mktemp)
trap 'rm -f -- "$log" "$mock_lock_file"' EXIT
source <(sed -e '$d' -e 's@/run/lock/xb-iptables.lock@"$mock_lock_file"@' xb)
require_root() { :; }
ufw() {
    if [[ $* == status ]]; then printf 'Status: active\n'; return 0; fi
    printf '%s\n' "$*" >> "$log"
}
firewall-cmd() {
    printf '%s\n' "$*" >> "$log"
    case "$*" in
        --state) return "${mock_state:-1}" ;;
        --get-default-zone) printf 'public\n' ;;
        --get-zones) printf 'internal public\n' ;;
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
ufw() { [[ $* == status ]] && printf 'Status: active\n'; }
flock() { return "${mock_lock_status:-0}"; }
iptables() {
    printf '%s\n' "$*" >> "$log"
    case "$*" in
        *'-S PREROUTING') return "${mock_nat_status:-0}" ;;
        *'-C PREROUTING'*) return "${mock_check_status:-1}" ;;
        *'-A PREROUTING'*) return "${mock_add_status:-0}" ;;
    esac
}
rule='PREROUTING -p udp --dport 50000:51000 -j REDIRECT --to-ports 50000'
: > "$log"
ports_menu <<< $'4\n50000\n50000:51000\ny\n0'
grep -Fxq -- "-w 5 -t nat -A $rule" "$log"
: > "$log"
mock_check_status=0 ports_menu <<< $'4\n50000\n50000-51000\ny\n0'
if grep -q -- ' -A ' "$log"; then exit 1; fi
: > "$log"
ports_menu <<< $'4\n50000\n50000:51000\nn\n0'
if grep -q -- ' -A ' "$log"; then exit 1; fi
mock_check_status=0 ports_menu <<< $'5\n50000\n50000:51000\ny\n0'
grep -Fxq -- "-w 5 -t nat -D $rule" "$log"
unset -f ufw
: > "$log"
ports_menu <<< $'4\n50000\n50000-51000\ny\n0'
grep -Fxq -- "-w 5 -t nat -A $rule" "$log"
: > "$log"
mock_check_status=4 ports_menu <<< $'4\n50000\n50000-51000\ny\n0'
if grep -q -- ' -A ' "$log"; then exit 1; fi
: > "$log"
mock_lock_status=1 ports_menu <<< $'4\n50000\n50000-51000\ny\n0'
if grep -q -- ' -C ' "$log"; then exit 1; fi
if mock_add_status=1 FIREWALL=iptables firewall_hop add <<< $'50000\n50000:51000\ny'; then exit 1; fi
: > "$log"
ports_menu <<< $'4\n47999\n48000:48251\n\n0'
if grep -q -- ' -A ' "$log"; then exit 1; fi
ports_menu <<< $'4\n47999\n48000:48251\n1\n0'
grep -Fxq -- '-w 5 -t nat -A PREROUTING -p udp --dport 48000:48251 -j REDIRECT --to-ports 47999' "$log"
: > "$log"
mock_state=0 ports_menu <<< $'4\n47999\n48000-48251\n2\n1\n0'
grep -Fxq -- '--zone=internal --add-forward-port=port=48000-48251:proto=udp:toport=47999' "$log"
printf '端口管理模拟测试通过\n'
