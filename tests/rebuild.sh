#!/usr/bin/env bash
set -euo pipefail
trap 'printf "Test failed at line %s\n" "$LINENO" >&2' ERR
cd -- "$(dirname -- "$0")/.."
tmp=$(mktemp -d)
# Keep filesystem cleanup within the temporary test sandbox.
trap '[[ -n $tmp && $tmp == */tmp.* ]] && rm -rf -- "$tmp"' EXIT
source <(sed -e '$d' -e 's@"/etc/@"$tmp/etc/@g' -e 's@"/usr/@"$tmp/usr/@g' xb)
require_root() { :; }
require_command() { :; }
ensure_config_dir() { mkdir -p -- "$CONFIG_DIR"; }
flock() { return "${LOCK_RESULT:-0}"; }
sleep() { :; }
show_menu_status() { :; }
systemctl() {
    case "$1:$2" in
        show:--property=FragmentPath) printf '%s\n' "$NODE_UNIT" ;;
        show:--property=InvocationID) cat "$tmp/running" ;;
        is-active:--quiet) [[ -f $tmp/running ]] ;;
        stop:*) printf 'stop\n' >> "$tmp/actions"; rm -f -- "$tmp/running" ;;
        start:*)
            printf 'start\n' >> "$tmp/actions"
            if [[ ${FAIL_START:-0} == 1 ]] && ! cmp -s "$tmp/original" "$NODE_CONFIG"; then return 1; fi
            wc -l < "$tmp/actions" > "$tmp/running"
            ;;
        *) return 2 ;;
    esac
}
curl() {
    [[ ${*: -1} == http://127.0.0.1:65530/healthz ]]
    return "${FAIL_HEALTH:-0}"
}
mkdir -p -- "$NODE_DIR" "$(dirname "$NODE_CTL")" "$(dirname "$NODE_UNIT")"
touch -- "$NODE_UNIT"
cat > "$NODE_CTL" <<'MOCK'
#!/usr/bin/env bash
set -eu
case "$1 $2" in
    'config health-port') echo 65530; exit ;;
    'config init') shift 2 ;;
    *) exit 2 ;;
esac
output='' config='' credentials_in=''
while (( $# )); do
    case "$1" in
        --panel-url) panel=$2 ;; --node-id) id=$2 ;; --node-type) type=$2 ;; --kernel) kernel=$2 ;;
        --output) output=$2 ;; --config) config=$2 ;;
        --credentials-out) credentials_out=$2 ;; --credentials-in) credentials_in=$2 ;;
        --meta) meta=$2 ;; --token) token=$2 ;; --health-port) health=$2 ;; --version) version=$2 ;;
        --mode) [[ $2 == node ]] ;; --install-root) [[ $2 != */.xb-rebuild.* ]] ;;
        *) exit 2 ;;
    esac
    shift 2
done
if [[ ${FAIL_GENERATE:-} == "$id" ]]; then echo "$token" >&2; exit 1; fi
if [[ -n $config ]]; then
    [[ $config == "$output" && $credentials_in == "$credentials_out" && -s $output && -s $credentials_out ]]
else
    [[ ! -e $output && ! -e $credentials_out && $health == 65530 && $version == v1.2.3 ]]
fi
printf '%s|%s|%s|%s\n' "$id" "$type" "$kernel" "$panel" >> "$output"
printf 'INSTANCE_%s_API_KEY=%s\n' "$id" "$token" >> "$credentials_out"
printf 'new-metadata\n' > "$meta"
printf 'INSTANCE_ID=fixture-node-%s-abcdef\n' "$id"
MOCK
chmod +x "$NODE_CTL"
PANEL_URL=https://panel.example.com PANEL_TOKEN=fixture-old-secret DEFAULT_NODE_ID=7 DEFAULT_KERNEL=singbox
save_config
cp -- "$CONFIG_FILE" "$tmp/manager-before"
printf 'old-node-7\n' > "$NODE_CONFIG"
cp -- "$NODE_CONFIG" "$tmp/original"
printf 'old-credentials\n' > "$NODE_DIR/credentials.env"
printf '{\n  "version": "v1.2.3"\n}\n' > "$NODE_DIR/install-meta.json"
cp -- "$NODE_DIR/install-meta.json" "$tmp/meta-before"
printf 'original\n' > "$tmp/running"

assert_old() {
    cmp -- "$tmp/original" "$NODE_CONFIG"
    cmp -- "$tmp/manager-before" "$CONFIG_FILE"
    cmp -- "$tmp/meta-before" "$NODE_DIR/install-meta.json"
    grep -Fxq 'old-credentials' "$NODE_DIR/credentials.env"
    [[ -z $(find "$NODE_DIR" -maxdepth 1 -name '.xb-rebuild.*' -print) ]]
}
# Menu entry, cancellation after a first node, confirmation cancellation, and EOF.
menu > "$tmp/screen" 2>&1 <<< $'12\n2\n1\n\n10\ny\n0\n\n0'
grep -Fq '2. 重新生成全部节点配置' "$tmp/screen"
assert_old
rebuild_config > "$tmp/screen" 2>&1 <<< $'1\n\n10\nn\n0'
assert_old
rebuild_config > "$tmp/screen" 2>&1 <<< $'1\n\n10\nn'
assert_old
[[ ! -e $tmp/actions ]]
# A later generation error discards the tentative config and redacts tool stderr.
if FAIL_GENERATE=11 rebuild_config > "$tmp/screen" 2>&1 <<< $'1\n\n10\ny\n1\n\n11\nn\n'; then exit 1; fi
grep -Fq '节点配置生成失败' "$tmp/screen"
if grep -Fq "$PANEL_TOKEN" "$tmp/screen"; then exit 1; fi
assert_old
[[ ! -e $tmp/actions ]]
if LOCK_RESULT=1 rebuild_config > "$tmp/screen" 2>&1 <<< ''; then exit 1; fi
assert_old
# Immediate startup failure restarts the old service.
if FAIL_START=1 rebuild_config > "$tmp/screen" 2>&1 <<< $'1\n\n10\nn\n'; then exit 1; fi
grep -Fq '已恢复旧配置' "$tmp/screen"
assert_old
[[ -f $tmp/running ]]
cmp <(printf 'stop\nstart\nstop\nstart\n') "$tmp/actions"
# A service with failed health never supersedes the old files or earlier stopped state.
rm -- "$tmp/running"
: > "$tmp/actions"
if FAIL_HEALTH=1 rebuild_config > "$tmp/screen" 2>&1 <<< $'1\n\n10\nn\n'; then exit 1; fi
assert_old
[[ ! -e $tmp/running ]]
cmp <(printf 'stop\nstart\nstop\n') "$tmp/actions"

# Successful replacement handles duplicates and can switch panels mid-wizard.
: > "$tmp/actions"
rebuild_config > "$tmp/screen" 2>&1 <<< $'1\n\n10\n\n1\n\n10\n2\n2\n2\nhttps://other.example.com\nfixture-new-secret\n11\nn\n'
grep -Fq '已加入本次配置' "$tmp/screen"
grep -Fq '该面板的节点 10 已加入本次配置' "$tmp/screen"
grep -Fq '已生成全部节点配置' "$tmp/screen"
if grep -Eq 'fixture-(old|new)-secret' "$tmp/screen"; then exit 1; fi
cmp <(printf '10|hysteria|singbox|https://panel.example.com\n11|vless|xray|https://other.example.com\n') "$NODE_CONFIG"
cmp <(printf 'INSTANCE_10_API_KEY=fixture-old-secret\nINSTANCE_11_API_KEY=fixture-new-secret\n') "$NODE_DIR/credentials.env"
load_config
[[ $DEFAULT_NODE_ID == 10 && $PANEL_URL == https://panel.example.com && -f $tmp/running ]]
backup=$(sed -n 's/.*旧配置备份：//p' "$tmp/screen")
cmp -- "$tmp/original" "$backup/config.yml"
cmp -- "$tmp/manager-before" "$backup/config.env"
cmp <(printf 'stop\nstart\n') "$tmp/actions"
if [[ $(uname -s) == Linux ]]; then
    [[ $(stat -c %a "$backup") == 700 ]]
    for file in "$NODE_CONFIG" "$NODE_DIR/credentials.env" "$NODE_DIR/install-meta.json" "$CONFIG_FILE"; do
        [[ $(stat -c %a "$file") == 600 ]]
    done
fi
[[ -z $(find "$NODE_DIR" -maxdepth 1 -name '.xb-rebuild.*' -print) ]]
echo '配置重建模拟测试通过'
