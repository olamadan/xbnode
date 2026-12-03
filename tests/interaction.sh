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
    ensure_config_dir() { mkdir -p -- "$CONFIG_DIR"; }
fi
show_menu_status() { :; }
require_command() { :; }
flock() { return "${mock_node_lock_status:-0}"; }
systemctl() { return 1; }
run_official_installer() {
    if [[ $1 == upgrade ]]; then
        printf 'upgrade\n' >> "$tmp/upgrades"
        return "${mock_install_status:-0}"
    fi
    printf '%s|%s|%s|%s|%s|%s\n' "$1" "$2" "$4" "$5" "$6" "$7" >> "$tmp/installs"
    [[ ${mock_install_status:-0} == 0 ]] || return 1
    mkdir -p "$NODE_DIR" "$(dirname "$NODE_UNIT")"
    printf 'fixture config\n' > "$NODE_CONFIG"
    touch "$NODE_UNIT"
}
curl() {
    local url="${@: -3:1}" dest="${@: -1}"
    printf '%s\n' "$url" >> "$tmp/downloads"
    if [[ $url == */xbctl-linux-* && ${mock_download_failure:-0} == 1 ]]; then return 1; fi
    cat > "$dest" <<'MOCK'
#!/usr/bin/env bash
case "$1" in
    -v|version) echo fixture ;;
    *) exit 1 ;;
esac
MOCK
}
mkdir -p "$(dirname "$NODE_BIN")"
chmod() {
    if [[ $1 == 755 ]]; then command chmod +x "$2" 2>/dev/null || [[ -x $2 ]];
    elif [[ $OSTYPE != msys* && -z ${MSYSTEM:-} ]]; then command chmod "$@";
    else [[ $1 == 600 && $2 == "$CONFIG_FILE".tmp.* ]]; fi
}
# A failed download cannot reach the wizard or leave a partial installation.
if mock_download_failure=1 install_node > "$tmp/screen" 2>&1 <<< y; then exit 1; fi
[[ ! -e $NODE_BIN && ! -e $NODE_CTL && ! -e $NODE_CONFIG ]]
if grep -Fq '是否现在配置' "$tmp/screen"; then exit 1; fi
: > "$tmp/downloads"
install_node <<< n > "$tmp/screen" 2>&1
if update_node >/dev/null 2>&1; then exit 1; fi
[[ ! -e $tmp/upgrades ]]
[[ -x $NODE_BIN && -x $NODE_CTL && ! -e $NODE_CONFIG && ! -e $NODE_UNIT && ! -e $tmp/installs ]]
[[ $(wc -l < "$tmp/downloads") -eq 2 ]]
if grep -Fq '面板地址' "$tmp/screen"; then exit 1; fi
install_node <<< $'y\n0' >/dev/null 2>&1
[[ ! -e $NODE_CONFIG && ! -e $tmp/installs ]]
if mock_install_status=1 install_node <<< $'y\n2\n\nhttps://panel.example.org\n33\nnew-token' >/dev/null 2>&1; then exit 1; fi
grep -Fxq 'install|https://panel.example.org|33|xray|vless|reuse-binaries' "$tmp/installs"
[[ ! -e $NODE_CONFIG && ! -e $CONFIG_FILE ]]
menu > "$tmp/screen" 2>&1 <<< $'1\n\nwrong\n1\ninvalid\nhttps://panel.example.com\n0invalid\n17\nfixture-token\nn\n\n0'
grep -Fxq 'install|https://panel.example.com|17|singbox|hysteria|reuse-binaries' "$tmp/installs"
[[ $(wc -l < "$tmp/downloads") -eq 2 ]]
[[ $(cat "$tmp/screen") == *'程序已安装'*'请选择节点类型'*'Xboard 面板地址'* ]]
if grep -Fq 'fixture-token' "$tmp/screen"; then exit 1; fi
load_config
[[ $DEFAULT_KERNEL == singbox && $PANEL_TOKEN == fixture-token ]]
cp "$NODE_CONFIG" "$tmp/before"
if install_node <<< y >/dev/null 2>&1; then exit 1; fi
cmp "$NODE_CONFIG" "$tmp/before"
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
        [[ $# == 12 && $2 == add-node && $3 == --panel-url && $5 == --token && $7 == --node-id && $9 == --kernel && ${11} == --node-type ]]
        printf '%s|%s|%s|%s\n' "$4" "$8" "${10}" "${12}" >> "$XB_TEST_DIR/binds"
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
cp -- "$tmp/installs" "$tmp/before-installs"
install_node <<< y > "$tmp/screen" 2>&1
grep -Fq '已检测到节点配置' "$tmp/screen"
cmp "$tmp/installs" "$tmp/before-installs"
cmp "$NODE_CONFIG" "$tmp/before"
if mock_install_status=1 update_node >/dev/null 2>&1; then exit 1; fi
update_node >/dev/null
[[ $(wc -l < "$tmp/upgrades") -eq 2 ]]
menu > "$tmp/screen" 2>&1 <<< $'12\n1\n\n2\n\n99\n1\n1\n21\n\n\n2\n\n22\n1\nY\n2\n\n23\n1\nN\n\n0'
printf '%s\n' 'https://panel.example.net|21|singbox|hysteria' 'https://panel.example.net|22|xray|vless' 'https://panel.example.net|23|xray|vless' > "$tmp/expected-binds"
cmp -- "$tmp/expected-binds" "$tmp/binds"
cmp -- "$tmp/old-config" "$CONFIG_FILE"
grep -Fq '本次成功添加 3 个节点' "$tmp/screen"
if grep -Fq 'another-token' "$tmp/screen"; then exit 1; fi
add_node <<< $'2\nhttps://other.example.net\nother-token\n1\n21\n1\nn' >/dev/null 2>&1
grep -Fxq 'https://other.example.net|21|singbox|hysteria' "$tmp/binds"
cp -- "$tmp/binds" "$tmp/before-binds"
add_node <<< $'\n1\n24\n0' >/dev/null 2>&1
if mock_node_lock_status=1 add_node <<< $'\n1\n24\n1' >/dev/null 2>&1; then exit 1; fi
cmp -- "$tmp/before-binds" "$tmp/binds"
if add_node <<< $'\n1\n88\n1\ny\n1\n89\n1' >/dev/null 2>&1; then exit 1; fi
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
