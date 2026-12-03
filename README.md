# xb

一个接近 V2bX 使用体验的 Xboard-Node 管理脚本。

它复用 Xboard-Node 官方安装器和 `xbctl`，提供菜单式操作、配置保存、节点绑定、服务状态、日志、重启、升级和卸载。

## 一键安装

直接从 GitHub 安装最新版管理脚本：

```bash
curl -fsSL https://raw.githubusercontent.com/olamadan/xbnode/main/install.sh | sudo bash
```

一键安装先安装 `xb`、`xboard-node` 和 `xbctl`，再检查是否已有节点配置。已有配置时保留原配置。缺少配置时，选择 `Y` 或回车进入向导，选 `N` 可以稍后从 `xb` 菜单选 `1` 继续。完成首次配置后，脚本创建并启动服务。

向导先让你用数字选择节点类型，然后填写 Xboard 面板地址、节点 ID 和通信 Token。Hysteria 2（Hy2）自动使用 sing-box。TCP/RAW 和 XHTTP 都选「2. VLESS」，内核回车默认 Xray。传输方式、安全性和流控在 Xboard 设置。XHTTP 请选择 Xray。使用 XHTTP + REALITY 且 VLESS 加密关闭时，面板中的流控选「无」。两个内核都支持的类型可以按数字选择，回车采用屏幕上的默认值。以后可从菜单 `15` 或使用 `xb update-script` 更新管理脚本。

主菜单 `0` 退出，端口菜单 `0` 返回。卸载和防火墙变更输入 `1` 确认，回车取消。Hy2 监听端口和跳跃范围由你手动填写，回车取消当前设置。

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
xb install             # 安装或继续首次配置
xb add-node            # 连续添加节点
xb rebuild-config      # 重新生成全部节点配置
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
xb uninstall --purge  # 删除节点及 xb 配置
xb uninstall --all    # 完整卸载节点、配置和 xb 命令
```

## 同一台服务器添加多个节点

在 Xboard 建好需要绑定的节点，再打开 `xb` 菜单 `12 → 1`。同一个面板直接回车使用保存的地址和 Token。每个节点先按数字选类型，再填写节点 ID，最后按回车确认，输入 `0` 跳过当前节点。首次配置成功后也可以直接继续添加，同一面板无需重复填写地址和 Token。每次添加后服务会短暂重启。看到「继续添加节点」时，回车或输入 `Y` 继续，输入 `N` 完成。

## 重新生成全部节点配置

在 `xb` 主菜单选 `12. 节点配置` → `2. 重新生成全部节点配置`。按数字选择节点类型和内核，再选面板并输入节点 ID。输入 `Y` 或回车继续添加，输入 `N` 查看本次要应用的节点清单。请把同一台服务器上要保留的节点都加进去。

确认时回车应用，输入 `0` 取消。脚本将备份旧配置至 `/etc/xbnode/rebuild-backup.*`，替换本机节点绑定并重新启动服务。服务启动检查失败时尝试恢复旧配置和原服务状态。完成后用客户端逐个测试节点连接。

## 完整卸载

在主菜单选 `3`，再选 `2`，或运行 `sudo xb uninstall --all`。输入 `1` 才执行。此操作删除节点服务、自启、节点程序、`xbctl`、本机配置、凭据和备份，以及 `xb` 命令。若在 `xb ports` 中添加过跳跃或放行规则，请先在同一菜单撤销相应规则。

## 节点诊断

客户端连不上时，运行 `sudo xb doctor` 或在主菜单选 `17`。诊断先显示服务状态、已绑定节点和日志提示。服务刚自动重启时，也会查看前次启动，报告日志中的失败节点 ID、证书重试时间及下一步检查。选择面板里的节点类型，输入实际服务端口，可检查本机监听。Shadowsocks、Naive、SOCKS 和 Mieru 可以选查 TCP、UDP 或两者。公网连通性请用另一条网络测试。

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

## HTTP 证书重试

节点使用 HTTP 证书模式时，在 `xb` 菜单选 `18`，或运行 `sudo xb cert-http`。请先确认域名解析到本机，公网 TCP 80 可以访问。脚本会以北京时间显示近期日志中的 Let’s Encrypt 限流期限和剩余等待时间，并检查本机 TCP 80。

在重试确认提示按回车或 `1` 继续，输入 `0` 取消。TCP 80 空闲时，确认后重启一次 Xboard-Node。只有 Nginx 监听 TCP 80 且系统的 `nginx.service` 正在运行时，才提供停止 Nginx 的选项。停止会影响该机器上的 Nginx 网站。若宝塔管理的 Nginx 占用了 TCP 80，请在宝塔「软件商店 → 已安装 → Nginx → 设置」停止 Nginx，再回到菜单 `18` 重试。脚本最多等待约 30 秒检查本次启动的证书日志，未确认时尝试恢复 Nginx。确认成功后 Nginx 保持停止。若需要恢复网站，可以在宝塔重新启动 Nginx，但需要重新安排后续证书验证和续签。

本次重试明确遇到证书限流、证书加载错误或内核启动错误时，脚本停止整个 Xboard-Node 服务以暂停循环，并尝试恢复本次停用的 Nginx。处理错误或等到重试时间后，再选 `18` 启动服务。若进入菜单时已经限流，可先选 `5` 手动停止正在反复重启的服务。
