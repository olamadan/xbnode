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


# Multi-node menu runs the upstream CLI with the correct flags for each node.
mkdir -p -- "$(dirname "$NODE_CTL")"
export XB_TEST_DIR="$tmp"
cat > "$NODE_CTL" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
case "$1" in
    list)
        printf 'ID  MODE  PANEL  TARGET  SERVICE  HEALTH\n'
        cat "$XB_TEST_DIR/bindings"
        ;;
    bind)
        [[ $# == 10 && $2 == add-node && $3 == --panel-url && $5 == --token && $7 == --node-id && $9 == --kernel ]]
        printf '%s|%s|%s\n' "$4" "$8" "${10}" >> "$XB_TEST_DIR/binds"
        if [[ $8 == 88 ]]; then exit 1; fi
        [[ $6 == another-token || $6 == other-token ]]
        printf 'id-%s  node  %s  node_id=%s  active  ok\n' "$8" "$4" "$8" >> "$XB_TEST_DIR/bindings"
        ;;
    *) exit 1 ;;
esac
MOCK
command chmod +x "$NODE_CTL" 2>/dev/null || [[ -x $NODE_CTL ]]
flock() { return "${mock_node_lock_status:-0}"; }
printf 'existing  node  https://PANEL.example.net/  node_id=99  active  ok\n' > "$tmp/bindings"
cp -- "$CONFIG_FILE" "$tmp/old-config"
menu > "$tmp/screen" 2>&1 <<< $'12\n\n99\n2\n1\n21\n1\n1\n\n22\n2\n1\nY\n23\n2\n1\nN\n\n0'
printf '%s\n' 'https://panel.example.net|21|singbox' 'https://panel.example.net|22|xray' 'https://panel.example.net|23|xray' > "$tmp/expected-binds"
cmp -- "$tmp/expected-binds" "$tmp/binds"
cmp -- "$tmp/old-config" "$CONFIG_FILE"
grep -Fq '本次成功添加 3 个节点' "$tmp/screen"
if grep -Fq 'another-token' "$tmp/screen"; then exit 1; fi
add_node <<< $'2\nhttps://other.example.net\nother-token\n21\n1\n1\nn' >/dev/null 2>&1
grep -Fxq 'https://other.example.net|21|singbox' "$tmp/binds"
cp -- "$tmp/binds" "$tmp/before-binds"
add_node <<< $'\n24\n1\n0' >/dev/null 2>&1
if mock_node_lock_status=1 add_node <<< $'\n24\n1\n1' >/dev/null 2>&1; then exit 1; fi
cmp -- "$tmp/before-binds" "$tmp/binds"
if add_node <<< $'\n88\n1\n1\ny\n89\n1\n1' >/dev/null 2>&1; then exit 1; fi
if grep -Fq '|89|' "$tmp/binds"; then exit 1; fi
cmp -- "$tmp/old-config" "$CONFIG_FILE"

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
