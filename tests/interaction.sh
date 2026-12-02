#!/usr/bin/env bash
set -euo pipefail
cd -- "$(dirname -- "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
# Rebase every installation path into a temporary directory before sourcing.
source <(sed -e '$d' -e 's@"/etc/@"$tmp/etc/@g' -e 's@"/usr/@"$tmp/usr/@g' xb)
require_root() { :; }
require_base_commands() { :; }
if [[ $OSTYPE == msys* || -n ${MSYSTEM:-} ]]; then
    # MSYS cannot apply POSIX modes to temporary Windows files.
    ensure_config_dir() { mkdir -p -- "$CONFIG_DIR"; }
    chmod() { [[ $1 == 600 && $2 == "$CONFIG_FILE".tmp.* ]]; }
fi
show_menu_status() { :; }
run_official_installer() {
    printf '%s|%s|%s|%s\n' "$1" "$2" "$4" "$5" >> "$tmp/installs"
    return "${mock_install_status:-0}"
}

# First install retries invalid input. The menu selects sing-box on Enter.
menu > "$tmp/screen" 2>&1 <<< $'1\nwrong\n\ninvalid\nhttps://panel.example.com\n0invalid\n17\nfixture-token\n\n0'
grep -Fxq 'install|https://panel.example.com|17|singbox' "$tmp/installs"
if grep -q 'fixture-token' "$tmp/screen"; then exit 1; fi
load_config
[[ $DEFAULT_KERNEL == singbox && $PANEL_TOKEN == fixture-token ]]

# Select Xray, then keep all saved values on a subsequent run.
install_node <<< $'2\n\n\n\n' >/dev/null 2>&1
install_node <<< $'\n\n\n\n' >/dev/null 2>&1
[[ $(grep -Fxc 'install|https://panel.example.com|17|xray' "$tmp/installs") == 2 ]]
cp -- "$CONFIG_FILE" "$tmp/before"
: > "$tmp/installs"
if install_node <<< $'0' >/dev/null 2>&1; then exit 1; fi
if install_node <<< $'1\nhttps://panel.example.org\n33' >/dev/null 2>&1; then exit 1; fi
[[ ! -s $tmp/installs ]]
if mock_install_status=1 install_node <<< $'1\nhttps://panel.example.org\n33\nnew-token' >/dev/null 2>&1; then exit 1; fi
cmp -- "$CONFIG_FILE" "$tmp/before"
install_node --panel https://panel.example.net --node-id 99 --kernel singbox --token another-token >/dev/null
load_config
[[ $DEFAULT_NODE_ID == 99 && $DEFAULT_KERNEL == singbox ]]

systemctl() {
    printf '%s\n' "$*" >> "$tmp/systemctl"
    case "$1" in
        show) printf '%s\n' "${mock_fragment:-}" ;;
        stop) return "${mock_stop_status:-0}" ;;
    esac
}
mkdir -p -- "$(dirname "$NODE_UNIT")" "$(dirname "$NODE_BIN")" "$NODE_DIR/backups"
touch -- "$NODE_UNIT" "$NODE_BIN" "$NODE_CTL" "$NODE_DIR/backups/fixture" "$XB_BIN"
# Default confirmation cancels. Failed or custom service stop preserves files.
uninstall_menu <<< $'2\n\n' >/dev/null 2>&1
[[ ! -e $tmp/systemctl && -f $NODE_UNIT && -f $XB_BIN ]]
if mock_fragment=/custom/xboard-node.service uninstall_node --all <<< $'1' >/dev/null 2>&1; then exit 1; fi
if mock_stop_status=1 uninstall_node --all <<< $'1' >/dev/null 2>&1; then exit 1; fi
[[ -f $NODE_UNIT && -f $XB_BIN && -f $CONFIG_FILE ]]
: > "$tmp/systemctl"
( uninstall_menu <<< $'2\n1' ) >/dev/null 2>&1
[[ ! -e $NODE_DIR && ! -e $CONFIG_DIR && ! -e $NODE_UNIT && ! -e $XB_BIN && ! -e $NODE_BIN && ! -e $NODE_CTL ]]
grep -Fxq 'stop xboard-node.service' "$tmp/systemctl"
grep -Fxq 'disable xboard-node.service' "$tmp/systemctl"
grep -Fxq 'daemon-reload' "$tmp/systemctl"
( uninstall_node --all <<< $'1' ) >/dev/null 2>&1
printf '交互和卸载模拟测试通过\n'
