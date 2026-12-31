# cage 用户指南

**想从 Mac 终端进入 Claude Code？** 启动桌面并联网后，在安装目录输入 `./cage`。设好[可选别名](#直接输入-cage)后，只要输入 `cage`。程序和登录资料都留在容器里。

下文简称 Claude Code 为 CC。示例使用 Docker Desktop for Mac，假定项目放在 `~/cage`。首次安装请先按 [安装与节点配置](../README.md) 准备自己的节点。

## 第一次使用

在 Mac 终端启动并检查桌面：

```zsh
cd ~/cage
./start.command
./checkcage
```

看到“在线网络自检”和“结果：全部通过”后，就可以进入 CC。若显示“离线网络自检”，即使全部通过也只说明直连被拦截。按 [节点配置](../README.md#配置自己的节点) 填好自己的参数，重新运行 `./start.command` 和 `./checkcage`。

第一次使用时，推荐先到 [本机桌面](http://127.0.0.1:4000/) 双击 **Claude Code**，按提示在桌面内的 **Chrome** 完成登录。随后可在 Mac 终端直接进入同一份 CC 环境。不在 Mac 原生 Claude 上登录，不复制登录文件。Chrome 提示 `Choose password for new keyring` 时，给桌面的本地密钥环设置密码并妥善保管。

桌面运行时可用 `./cage --version` 或 `./cage --help`，这两项不要求联网。

## 直接输入 cage

项目内的 `./cage` 开箱可用。若想省掉 `./`，先在 Mac 的 zsh 里确认没有同名命令：

```zsh
type -a cage
```

- 如果已经有结果，**不要覆盖**。回到安装目录用 `./cage`，或从已共享的项目里用 `"$HOME/cage/cage"`。
- 只有提示找不到 `cage` 时，才在当前终端运行下面一行。安装在其他位置时，替换成实际路径。

```zsh
alias cage='"$HOME/cage/cage"'
```

现在可以在主目录或安装目录直接输入：

```zsh
cage
```

这个别名只对当前终端生效。想长期使用，可自行把同一条 `alias` 加到 `~/.zshrc`。无需把仓库加进 `PATH`。

## 日常命令

第一列在 `~/cage` 下执行，第二列用于已设置别名的终端。

| 安装目录内 | 设置别名后 | 作用 |
|---|---|---|
| `./cage` | `cage` | 进入 CC |
| `./cage -c` | `cage -c` | 继续当前目录上次会话 |
| `./cage -r` | `cage -r` | 从历史中选择会话 |
| `./cage --help` | `cage --help` | 查看 CC 参数 |
| `./cage --version` | `cage --version` | 查看容器里的 CC 版本 |

`./cage` 只连接已有桌面，不会启动、更新或重启它，也不会在离线或出错时改用 Mac 原生 Claude。连不上时，先回到 `./start.command` 和 `./checkcage` 检查。

在 CC 中保存工作后输入 `/exit` 正常退出，回到 Mac 终端。这只结束当前 CC 会话，浏览器和桌面仍在运行。`-c` 里的“当前目录”是 CC 启动时所在的项目目录，由下面的目录规则决定。

## 文件在哪里，哪些目录能启动

新安装默认不挂载 Mac 工作目录。在安装目录 `~/cage` 或家目录 `~` 启动时，CC 打开 `/config/Projects`，桌面上的 `Shared` 对应 `/config/Shared`。这两处随个人数据卷保留；容器内其他非挂载路径不保证重建后还在。把要保留的工作放在这里或明确启用的共享目录，不要依赖临时路径。

明确启用五处共享后，默认启动目录改为 `/workspace/code`。五处固定目录的对应关系是：

| Mac | 容器内 |
|---|---|
| `~/Desktop` | `/workspace/Desktop` |
| `~/Downloads` | `/workspace/Downloads` |
| `~/code` | `/workspace/code` |
| `~/Desktop/Shared` | `/workspace/shared`，桌面上的 `Shared` 指向这里 |
| `~/.local/share/agent-skills` | `/skills` |

已设置别名时，可从共享子目录直接续聊。没有设置别名，就把第二行改为 `"$HOME/cage/cage" -c`：

```zsh
cd ~/code/my-project
cage -c
```

这条命令在 `/workspace/code/my-project` 中续接该目录的会话。进入 CC 后请使用容器路径，不要输入 `~/code/my-project` 或其他 Mac 绝对路径。未共享的目录如 `~/Documents/my-project` 会被拒绝，`cage` 不会自动挂载它；请把项目放到已共享的目录，并按 README 确认共享已启用。

共享是可选的，启用和关闭方法见 README 的「文件在哪里」。切换前保存工作并停止桌面，重启后生效。共享是双向的，容器可以新增、修改或删除这些 Mac 文件；启用前请备份，避免 Mac 与容器同时编辑同一文件。安装目录必须位于共享范围之外。节点配置和登录资料不要放进项目或共享目录。

## 临时离开、退出会话与停止桌面

| 想做的事 | 操作 | 结果 |
|---|---|---|
| 暂时不用 | 关闭浏览器页面 | 只关闭页面；桌面和 CC 会话继续运行 |
| 结束当前会话 | 在 CC 内输入 `/exit` | 只结束当前 CC 会话；桌面和 Chrome 仍在运行 |
| 关闭终端标签页 | 先保存工作 | 启动器会尝试回收这次连接的 CC，不会让它在后台继续跑任务 |
| 停止这套桌面 | 在 Mac 终端运行 `cd ~/cage && ./stop.command` | 结束实例内所有应用，保留个人数据卷 |

停止前先保存工作并退出 CC。不要用 Docker 的清理功能删除个人卷。下次先运行 `./start.command` 和 `./checkcage`，再回到同一项目用 `cage -c` 续聊。

## 检查与更新

`./checkcage` 检查的是当前安装且正在运行的实例。桌面未启动时先启动；如果提示实例属于其他安装目录，回到原目录操作。

在线时它还会向外部检测服务查询出口与 DNS。外部服务不可用时自检可能失败，这不等于泄露；自检通过也不能保证所有应用绝无泄露，只应访问可信站点。

更新 CC 和 Chrome 应用镜像：

```zsh
cd ~/cage
./upcage
```

`./upcage` 构建并检查候选镜像，不自动重启或切换正在使用的桌面。看到成功提示后保存工作，运行 `./stop.command`，再运行 `./start.command`，新镜像才会在下次启动时使用；重启后再运行 `./checkcage`。它只更新应用镜像，不会更新 Docker Desktop、网关或锁定的基础镜像。

更完整的安装、节点、代理、端口冲突与安全边界见 [README](../README.md)。
