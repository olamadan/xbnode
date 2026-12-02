#!/usr/bin/env bash
set -Eeuo pipefail

# 发布到 GitHub 后，将此地址改成仓库中的 xbnode 文件地址。
readonly SCRIPT_URL="https://raw.githubusercontent.com/你的用户名/xbnode/main/xbnode"
readonly TARGET="/usr/local/bin/xbnode"

if [ "${EUID:-$(id -u)}" -ne 0 ]; then
    echo "请使用 root 运行，例如: curl -fsSL <此脚本地址> | sudo bash" >&2
    exit 1
fi

command -v curl >/dev/null 2>&1 || { echo "缺少 curl" >&2; exit 1; }
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 "$SCRIPT_URL" -o "$tmp"
install -m 755 "$tmp" "$TARGET"
exec "$TARGET" "$@"