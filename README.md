# xb

一个接近 V2bX 使用体验的 Xboard-Node 管理脚本。

它复用 Xboard-Node 官方安装器和 `xbctl`，提供菜单式操作、配置保存、节点绑定、服务状态、日志、重启、升级和卸载。

## 一键安装

直接从 GitHub 安装最新版管理脚本：

```bash
curl -fsSL https://raw.githubusercontent.com/olamadan/xbnode/main/install.sh | sudo bash
```

脚本会安装 `/usr/local/bin/xb` 并进入菜单。以后更新管理脚本可执行 `xb update-script`。首次安装选择“安装或重新配置节点”，填写：

- Xboard 面板地址
- 节点通信 Token
- 节点 ID
- 内核，默认使用 sing-box

也可以直接使用非交互模式：

```bash
curl -fsSL https://raw.githubusercontent.com/olamadan/xbnode/main/install.sh | \
  sudo bash -s -- install \
  --panel https://panel.example.com \
  --token '你的节点通信Token' \
  --node-id 1 \
  --kernel singbox
```

当前脚本会把面板地址、Token、默认节点 ID 和内核保存到：

```text
/etc/xbnode/config.env
```

Token 文件权限为 `600`。脚本不会把 Token 写入终端日志。

## 命令

```bash
xb                       # 进入菜单
xb install             # 安装或重新配置
xb add-node            # 添加节点
xb list                # 查看节点列表
xb status              # 查看服务状态
xb logs                # 查看实时日志
xb start               # 启动服务
xb stop                # 停止服务
xb restart             # 重启服务
xb update              # 升级 Xboard-Node
xb update-script       # 从 GitHub 更新 xb 管理脚本
xb config              # 查看保存的配置提示
xb uninstall          # 卸载并保留配置
xb uninstall --purge  # 卸载并删除本工具配置
```

## 端口管理

运行 `sudo xb ports`，或在主菜单选 **16. 端口管理**。运行 UFW 或 firewalld 时，可以查看规则并放行或撤销单个 TCP/UDP 端口或连续范围。操作前会显示范围并要求确认。只有 iptables 时，菜单提供 IPv4 NAT 规则查看和 Hy2 跳跃。

- VLESS XHTTP/Reality：放行节点对外使用的 TCP 端口。
- Hy2：放行节点的 UDP 端口。
- Hy2 跳跃使用 IPv4 UDP 转发。firewalld 模式请输入监听端口、独立的跳跃范围和入口区域。UFW 模式或仅有 iptables 时，脚本使用 `iptables` 的 `PREROUTING` / `REDIRECT`。例如选择「添加 Hy2 端口跳跃」，输入监听端口 `50000` 和范围 `50000:51000`（也支持 `50000-51000`）。脚本检测完全相同的规则，避免重复添加。「撤销」按相同参数删除一条匹配规则。iptables 模式仅修改运行规则，重启或防火墙重载后以系统原有的加载配置为准。
- 把相同跳跃范围填到 Xboard 节点的对外端口字段，实际监听端口保留在服务端口字段。刷新订阅，确认支持 Hy2 跳跃的客户端收到端口范围。云服务器有安全组时，还需允许相同 UDP 范围。

## 证书说明

脚本不代替 Xboard-Node 管理协议参数。VLESS Reality 不需要节点证书。Hysteria2 需要证书，域名解析、证书模式和证书路径请在 Xboard 节点配置中完成。

## 依赖

- Linux
- root 权限
- systemd
- curl
- bash
- 可访问 GitHub 的网络

脚本下载的 Xboard-Node 安装器来自官方仓库：

```text
https://github.com/cedar2025/xboard-node
```
