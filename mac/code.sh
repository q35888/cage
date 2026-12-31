#!/bin/bash
# 只连接这份安装正在运行的桌面。保留调用位置，不用同名的宿主命令。
set -euo pipefail
unset CDPATH
here=$(pwd -P)
source "$(dirname "$0")/common.sh"
desktop=$(docker inspect -f '{{.Id}}' "$desktop" 2>/dev/null) || fail "桌面未启动。请先在安装目录运行 ./start.command。"
verify_stack

# 版本与帮助不需要联网。其他调用不得在离线时悄悄切回宿主。
if [[ $# == 1 ]]; then
  case $1 in
    --version|-v|--help|-h) exec docker exec -u abc -e HOME=/config -w /config "$desktop" /usr/bin/claude "$1" ;;
  esac
fi
[[ $guard =~ ^[a-f0-9]{64}$ ]] || fail "桌面当前离线。请先配置节点，运行 ./start.command 和 ./checkcage。"

# 以实际挂载为准，而不是用本地开关推断容器已经重建。
mounts=$(docker inspect -f '{{range .Mounts}}{{if and (eq .Type "bind") .RW}}{{println .Destination .Source}}{{end}}{{end}}' "$desktop")
mounted() {
  local pair
  while IFS= read -r pair; do
    if [[ $pair == "$2 $1" || $pair == "$2 /host_mnt$1" ]]; then return 0; fi
  done <<< "$mounts"
  return 1
}

if [[ $here -ef $root || $here -ef $HOME ]]; then
  work=/config/Projects
  if mounted "$HOME/code" /workspace/code; then work=/workspace/code; fi
else
  # Shared 也是 Desktop 的子目录，优先映射到稳定的专用路径。
  case $here in
    "$HOME/Desktop/Shared"|"$HOME/Desktop/Shared/"*) src=$HOME/Desktop/Shared; dest=/workspace/shared ;;
    "$HOME/Desktop"|"$HOME/Desktop/"*) src=$HOME/Desktop; dest=/workspace/Desktop ;;
    "$HOME/Downloads"|"$HOME/Downloads/"*) src=$HOME/Downloads; dest=/workspace/Downloads ;;
    "$HOME/code"|"$HOME/code/"*) src=$HOME/code; dest=/workspace/code ;;
    "$HOME/.local/share/agent-skills"|"$HOME/.local/share/agent-skills/"*) src=$HOME/.local/share/agent-skills; dest=/skills ;;
    *) fail "当前目录不在可共享范围。请从安装目录运行 ./cage，或转到已共享的项目。" ;;
  esac
  mounted "$src" "$dest" || fail "当前目录没有挂载到这个桌面。请检查共享设置；不会自动共享文件。"
  work="$dest${here#"$src"}"
fi

opts=(-i -u abc -e HOME=/config -e TERM="${TERM:-xterm-256color}" -w "$work")
if [[ -t 0 && -t 1 ]]; then
  # 关闭终端时只回收这个标签页的 CLI，不能按程序名批量结束其他会话。
  sid=$(/usr/bin/uuidgen)
  opts+=(-t -e "CAGE_TERMINAL_ID=$sid")
  cleanup() {
    docker exec -u abc "$desktop" /bin/bash -c '
      for p in $(pgrep -u abc -x claude); do
        if grep -zFxq "CAGE_TERMINAL_ID=$1" "/proc/$p/environ" 2>/dev/null; then
          kill -TERM "$p" 2>/dev/null || continue
          # 终端关闭后等待当前进程实际退出，避免连续开关时积压。
          timeout 4 pidwait -F /dev/stdin -x claude <<< "$p" || :
          if grep -zFxq "CAGE_TERMINAL_ID=$1" "/proc/$p/environ" 2>/dev/null; then
            kill -KILL "$p" 2>/dev/null || :
          fi
        fi
      done
    ' cleanup "$sid" </dev/null >/dev/null 2>&1 || :
  }
  trap cleanup EXIT
  trap "exit 129" HUP
  trap "exit 143" TERM
fi

# 只从同一桌面获取图形会话必需的变量，授权在来宾 Chrome 内完成。
docker exec "${opts[@]}" "$desktop" /bin/bash -ec '
  [[ -x /usr/bin/claude ]] || { echo "容器内没有 Claude Code，请检查镜像。" >&2; exit 1; }
  pid=$(pgrep -u abc -xo xfdesktop) || { echo "桌面尚未就绪。" >&2; exit 1; }
  while IFS= read -r -d "" kv; do
    case $kv in DBUS_SESSION_BUS_ADDRESS=*|DISPLAY=*|XAUTHORITY=*|XDG_RUNTIME_DIR=*) export "$kv" ;; esac
  done < "/proc/$pid/environ"
  export BROWSER=/usr/local/bin/cage-browser
  exec /usr/bin/claude "$@"
' cage "$@"
