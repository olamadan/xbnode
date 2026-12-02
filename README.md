# xbnode

一个接近 V2bX 使用体验的 Xboard-Node 管理脚本。

它复用 Xboard-Node 官方安装器和 `xbctl`，提供菜单式操作、配置保存、节点绑定、服务状态、日志、重启、升级和卸载。

## 一键安装

发布到 GitHub 后，把 `install.sh` 中的 `SCRIPT_URL` 改成仓库里 `xbnode` 文件的 Raw 地址，然后在 Linux 节点服务器上执行：

```bash
curl -fsSL https://raw.githubusercontent.com/olamadan/xbnode/main/install.sh | sudo bash
```

脚本会安装 `/usr/local/bin/xbnode` 并进入菜单。首次安装选择“安装或重新配置节点”，填写：

- Xboard 面板地址
- 节点通信 Token
- 节点 ID
- 内核，默认使用 sing-box

也可以直接使用非交互模式：

```bash
curl -fsSL https://raw.githubusercontent.com/你的用户名/xbnode/main/install.sh | \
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
xbnode                    # 进入菜单
xbnode install            # 安装或重新配置
xbnode add-node           # 添加节点
xbnode list               # 查看节点列表
xbnode status             # 查看服务状态
xbnode logs               # 查看实时日志
xbnode start              # 启动服务
xbnode stop               # 停止服务
xbnode restart            # 重启服务
xbnode update             # 升级 Xboard-Node
xbnode config             # 查看保存的配置提示
xbnode uninstall          # 卸载并保留配置
xbnode uninstall --purge  # 卸载并删除本工具配置
```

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
