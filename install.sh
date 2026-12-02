#!/usr/bin/env bash
set -Eeuo pipefail

# 从 GitHub 安装仓库中的 xb 管理脚本。
readonly SCRIPT_URL="https://raw.githubusercontent.com/olamadan/xbnode/main/xb"
readonly TARGET="/usr/local/bin/xb"

if [ "${EUID:-$(id -u)}" -ne 0 ]; then
    echo "请使用 root 运行，例如: curl -fsSL <此脚本地址> | sudo bash" >&2
    exit 1
fi

command -v curl >/dev/null 2>&1 || { echo "缺少 curl" >&2; exit 1; }
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 "$SCRIPT_URL" -o "$tmp"
install -m 755 "$tmp" "$TARGET"
rm -f -- "$tmp"
trap - EXIT

# With curl | bash, stdin carries the installer rather than keyboard input.
if [[ $# -eq 0 || ( $# -eq 1 && $1 == menu ) ]]; then
    if [[ ! -t 0 ]]; then
        if ( : </dev/tty ) 2>/dev/null; then
            exec "$TARGET" "$@" </dev/tty
        fi
        printf '%s\n' 'xb 已安装。登录 SSH 后输入 xb 打开菜单。'
        exit 0
    fi
fi
exec "$TARGET" "$@"