# cage · Mac 个人隔离桌面

[下载 Mac 安装包](https://github.com/q35888/cage/releases/download/v0.1.0/cage-Mac.zip) · [用户指南](docs/usage.md) · [Agent 操作指南](skills/cage-mac/references/agent-guide.md) · [cage-mac 技能](skills/cage-mac/SKILL.md)

在 Mac 上用浏览器进入独立的 Linux 桌面。桌面只放 Claude Code、Chrome 和 Shared。维护命令在本目录运行，不安装 Mac 原生 Claude，不改全局终端命令。

![cage 金丝雀壁纸](desktop/assets/canary.png)

**使用范围：** 个人可信设备。初次构建需要联网；未配置节点时桌面保持离线。当前 Chrome 未启用进程沙箱，不适合打开不受信的内容。安装包不包含节点、工作文件或登录状态。

## 在 Mac 终端直接用 Claude Code

[第一次安装和配置节点](#先打开再联网)后，启动桌面，确认 `./checkcage` 显示在线自检通过，再运行：

```zsh
cd ~/cage
./cage
```

想直接输入 `cage`？[用户指南](docs/usage.md) 说明如何检查重名、设置别名和从项目目录启动。已配置别名后，`cage -c` 续接当前项目上次会话，`cage -r` 选择历史。它不会启动容器，也不会在 Mac 上运行本地 Claude。

## 交给 Agent

请让 Agent 先读 [cage-mac](skills/cage-mac/SKILL.md) 和随附指南。可以只给它仓库链接，不需要安装技能。要单独使用时保留 `skills/cage-mac/` 整个目录；仓库不会自动注册技能。

> 先只读核对 Docker Desktop、安装路径、已有容器和端口。先说准备做什么，等我确认再动手。不要停止已有实例，不要把节点、令牌或登录资料发给我。

## 先打开，再联网

1. 安装并启动 [Docker Desktop for Mac](https://docs.docker.com/desktop/setup/install/mac-install/)。建议给 Docker 至少 8 GB 内存，预留 20 GB 磁盘做构建与更新。
2. 在新 Mac 上解压，把整个 `cage` 文件夹移到个人主目录，建议位置为 `~/cage`。不要与已有安装合并或覆盖。
3. 双击 `start.command`，从本机 http://127.0.0.1:4000/ 进入。第一次要联网下载通用基础镜像和软件，耗时取决于网络；以后复用本机镜像。系统要求许可时先核实来源。桌面只监听本机，不能把端口转发给其他人。
4. 不提供节点也能看桌面。此时启动 Claude Code 会提示离线。先完成下节，再打开 Chrome 和 Claude Code。

下列命令在 Mac 终端里执行。示例假定目录是 `~/cage`，Mac 无需另装 Python 或 Node。

```bash
cd ~/cage
./start.command --offline --no-open
./checkcage
```

`--offline` 禁止本次启动导入节点，不会主动断开已经联网的桌面。`--no-open` 不开浏览器。若解压工具丢了执行权限，先在项目目录运行 `chmod +x *.command cage upcage checkcage`。

## 配置自己的节点

需要一个已有的 VLESS Reality 节点：服务器为公网 IPv4、传输为 TCP、流控为 `xtls-rprx-vision`。本包没有服务器地址、账号或订阅，不依赖先前的项目和镜像。模板里的 8443 只是例子，请用服务端实际端口。

```bash
cd ~/cage
umask 077
mkdir -p "$HOME/.config/cage"
cp -n node.example "$HOME/.config/cage/node.json"
chmod 600 "$HOME/.config/cage/node.json"
open -e "$HOME/.config/cage/node.json"
```

用纯文本填写 `server`、`server_port`、`uuid`、`server_name`、`public_key` 和 `short_id`，保留 JSON 引号与结构，端口为数字。只填节点公钥，不填服务端私钥。不要把节点放进项目、共享目录、聊天或截图。保存后再次双击 `start.command`，再运行 `./checkcage`。

Mac 上这个文件由你保管。启动器把内容从标准输入交给网关，不挂到桌面、不写入镜像。网关只接受一个节点，使用临时内存目录。节点文件修改不会热切换，先保存工作，再停止、启动。没有节点、模板未填或隧道退出时，桌面不回退到普通网络。

首次登录只在容器内完成。Chrome 若弹出“Choose password for new keyring”，这是新桌面的本地密钥环，由你设密码并妥善保管。打开 Claude Code 后按提示使用容器内 Chrome 授权。不要把登录文件复制到 Mac 或其他实例。

## 在 Mac 上维护

| 要做什么 | 终端命令 | 双击入口 |
|---|---|---|
| 启动或打开现有桌面 | `./start.command` | `start.command` |
| 从终端直接进入 CC | `./cage` | 桌面内的 Claude Code |
| 检查隔离和联网 | `./checkcage` | `check.command` |
| 获取新的 CC 和 Chrome | `./upcage` | `update.command` |
| 保存工作后停止 | `./stop.command` | `stop.command` |

- `./upcage` 从签名软件源重新构建应用镜像，先在无网络的临时容器里检查版本与文件，再标为下次启动使用。不会自动重启或切换正在使用的桌面。看到成功提示后，方便时先停止再启动。只更新应用镜像，不会自动升级 Docker、网关或锁定的基础镜像。
- `./checkcage` 先验证本地端口、网络命名空间、防火墙和桌面权限。离线时全通过表示拦截有效，不代表已联网。在线时还会向 Cloudflare 和 `edns.ip-api.com` 查询出口与 DNS 归属，不打印地址。当前按服务器 IPv4 与实际出口相同来判断；多出口或中转节点需要单独核对。检测站不可用不等于发生泄露。
- 关闭网页不等于停止桌面。`stop.command` 结束本实例中的所有应用，但保留个人数据卷 `cage_personal_config`。停止前先保存文件。不要用 Docker 的清理功能删除数据卷。
- 这些入口只属于这份目录，不安装全局命令。重复启动已在运行的实例不会自动替换镜像。首次构建需要访问 LinuxServer、GHCR、Alpine、Debian、Google 和 Anthropic 的下载服务。

## 文件在哪里

新安装默认不挂载 Mac 工作目录。Shared 对应个人卷的 `/config/Shared`，Claude Code 默认打开 `/config/Projects`。这两处会随个人数据卷保留，容器内其他非挂载路径不保证重建后仍在。安装包不包含个人卷。

只在确实需要时启用双向共享。先把安装目录放在这些共享目录之外，再确认这五个目录都存在、不是符号链接。

| Mac | 桌面容器 |
|---|---|
| `~/Desktop` | `/workspace/Desktop` |
| `~/Downloads` | `/workspace/Downloads` |
| `~/code` | `/workspace/code` |
| `~/Desktop/Shared` | `/workspace/shared`，桌面 Shared 指向这里 |
| `~/.local/share/agent-skills` | `/skills` |

保存工作并停止桌面，在项目目录运行 `touch .work.local` 后重新启动。启用后，Claude Code 从 `/workspace/code` 打开。关闭共享时先停止，再移走 `.work.local`，然后启动。切换只改变共享入口，不搬运原来的文件。双向共享允许容器增删这些 Mac 文件，启用前先备份；不要在两套桌面里同时写同一个文件。

## 排查与边界

- 首次下载失败：先确认 Docker Desktop 能拉取镜像。若本机有可信的 HTTP 代理，可只让构建阶段用它，例如 `CAGE_BUILD_PROXY_PORT=7890 ./start.command` 或 `CAGE_BUILD_PROXY_PORT=7890 ./upcage`。替换为实际可用端口。此设置不改变桌面出口。
- 4000 被占用：如要并排装另一套，先在同一终端 `export CAGE_PORT=14027`，再调用项目命令。每个非默认端口都是独立实例，配置在 `~/.config/cage-14027/node.json`，使用单独的卷和镜像。后续命令必须带相同环境；Finder 双击默认使用 4000。3000 保留不使用。
- 如遇到同名项目或目录冲突，回到正在运行的那份安装目录操作。不要把两套桌面接到同一配置卷。
- 保护范围是桌面运行时。网关先加载默认拒绝规则，桌面才启动。网关接管常规 53 端口查询，经节点使用 Cloudflare 加密解析，另行阻断 Docker 内置 DNS。任意网页自己的 HTTPS 请求与普通 DNS 不同，不能仅凭自检保证所有应用绝无泄露，也不能据此判断服务风控。
- 该环境没有宿主执行通道、宿主凭据或 Docker 套接字。Chrome 在当前 Docker 环境里以普通用户配合 `--no-sandbox` 运行，浏览器进程沙箱未启用。只访问可信站点，不执行不可信下载；不要把此桌面当作恶意文件分析环境。本机端口没有额外登录口令，仅适合个人可信设备。
- 在 Apple 芯片 Mac 上实测。安装脚本也识别 amd64，但未在 Intel Mac 或另一台实体机验收。
