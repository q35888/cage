# 给 Agent 的操作指南

只适用于 [q35888/cage](https://github.com/q35888/cage)。[项目使用说明](../../../README.md) · [技能入口](../SKILL.md)

## 一、确认是在管哪一套

先问清是查看、安装、更新、切换还是排障。明确说“不要换”时，不要把测试新版理解为获准替换现用环境。用户只让检查就不要顺手重建。不要在已有工作目录里解压覆盖。

下面是默认实例的只读核对方式。Docker 命令应限定本机套接字，避免误操作远程上下文。只输出用途所需的字段。

```bash
cd ~/cage || exit 1
test -f mac/manage.sh && test -f gateway/guard && test -x ./checkcage || exit 1
(
  unset DOCKER_CONTEXT DOCKER_TLS_VERIFY DOCKER_CERT_PATH
  export PATH="/Applications/Docker.app/Contents/Resources/bin:$PATH"
  export DOCKER_HOST="unix://$HOME/.docker/run/docker.sock"
  docker compose version
  docker ps -a --filter label=com.docker.compose.project=cage --format "{{.Names}} {{.Status}} {{.Ports}}"
)
```

| 默认对象 | 作用 |
|---|---|
| `cage-gateway-1` | 绑定 `127.0.0.1:4000`，先加载默认拒绝规则，再接收单个节点 |
| `cage-desktop-1` | 共享网关网络，来宾用户 `abc`。不单独发布端口 |
| `cage_personal_config` | 保存 `/config` 下的桌面、浏览器、CC 和个人文件，不能当缓存清理 |
| `~/.config/cage/node.json` | 用户在 Mac 上自行准备的私有节点，不能打印内容 |
| `.work.local` | 可选共享开关。存在即启用，不解析内容 |

非默认端口例如 14027 的项目名是 `cage-14027`，网关、桌面、数据卷、镜像和私有配置目录均随之改变。不得只改网页端口而复用原卷。

## 二、新机部署

1. 确认用户允许创建项目、下载镜像和安装依赖。使用 Docker Desktop，不要求其他项目、宿主 Python 或 Mac 原生 Claude。
2. 目标目录不存在时，从可信版本获取源码。不要在聊天中请求令牌。仓库公开时可直接执行：

   ```bash
   git clone https://github.com/q35888/cage.git "$HOME/cage"
   ```

3. 阅读下载版本的 README、启动器和网关配置。检查 4000 是否空闲。首次用 `./start.command --offline --no-open`，随后 `./checkcage`。确认看到“离线网络自检”且所有项目通过。没有 `.work.local` 时 Shared 存在个人卷内。
4. 需要接入网络时，邀请用户按说明在 Mac 上自行填写外部节点文件，权限为 600。确认允许联网后再运行 `./start.command --no-open` 与 `./checkcage`。只从标准输入导入，不把真实节点写入仓库、脚本、镜像、命令行参数或桌面卷。
5. 让用户自己在本机浏览器打开桌面。确认只有 Claude Code、Chrome 和 Shared。首次设置密钥环和授权时由用户接手，不截取账号页面。不要在用户使用期间打开第二个串流客户端。

### 从 Mac 终端进入 CC

参照 [用户指南](../../../docs/usage.md)。在目标项目根目录运行 `./cage --version` 检查 CLI，在线后用户可直接用 `./cage`、`./cage -c` 或 `./cage -r`。私有模式默认进入 `/config/Projects`，共享模式按已挂载的项目路径定位。未共享目录会拒绝，不能为求通过自动添加共享。不要滥用全局 `cage`，不要替用户改写 shell 配置。

## 三、解读自检

- 自检第一行验证本机端口、网关命名空间、默认拒绝规则、Docker DNS 拦截和桌面权限。失败先核对实例、网关和目录，不要改成直连。
- 离线六项是公网 TCP、指定 DNS 两种协议、Docker 内置 DNS 两种协议和 IPv6 路由。全部通过表示没有从这些路径连出去，不代表能够访问服务。
- 在线六项是系统 IPv4 解析、内置 DNS 的 UDP 和 TCP、IPv6、出口与预期一致、递归 DNS 归属 Cloudflare。检测使用 `example.com`、Cloudflare 和 `edns.ip-api.com`。检测站不可用和结果不匹配分开处理。
- 出口不符时先请用户确认是否使用多出口节点。内置 DNS 能响应或离线仍可出网时停止联网验收，告知风险，请用户保存工作并确认是否停机。不要用账号登录验证安全性。
- 只检查当前时刻和这些路径。无法据此证明所有应用绝不泄露、账号安全或任何平台放行。Chrome 的进程沙箱未启用；不应打开不受信任页面或程序。

## 四、更新与恢复

`./upcage` 在 Mac 构建，使用厂商签名源，候选镜像在无网络临时容器内复核程序和版本。成功后新标签用于下次启动，现有会话仍在原镜像。构建失败不切换，不要为求通过而关签名校验。

确实需要切换时，先核对工作是否已保存。获得授权后，依次运行 `./stop.command`、`./start.command --no-open` 和 `./checkcage`。如果新镜像无法工作，先确认有无同项目的 `previous` 镜像，说明影响并取得回退授权，再恢复该项目的镜像标签和启动。不要删卷或覆盖用户配置来回退程序。

**验收报告只写**：操作的项目和端口、是否重启、实际运行版本与候选版本、自检结果、未验证项目。不要把“构建完成”写成“已切换”，也不要把“测试通过”写成“已登录”。
