#!/bin/bash
set -euo pipefail
action=${1:?}; shift
case ${1:-} in
  --help|-h)
    echo "start.command [--offline] [--no-open]  启动或打开本机桌面"
    echo "stop.command                         停止本目录实例，保留数据"
    echo "checkcage                            核验隔离、解析与连通性"
    echo "upcage                               构建新版 CC 和 Chrome，不重启"
    exit 0 ;;
esac
source "$(dirname "$0")/common.sh"
if [[ $action != start && $# -ne 0 ]]; then fail "多余的参数，请用 --help 查看用法。"; fi
case $action in
  update)
    build_apps --no-cache
    echo "候选镜像已通过基础检查。保存工作后，用 stop.command 再用 start.command 生效。" ;;
  check)
    verify_stack
    echo "[通过] 本机端口、网关、防火墙及桌面权限"
    if [[ $guard == offline ]]; then
      echo "当前离线，检查能否意外直连。"
      docker exec -i -u abc "$desktop" python3 - offline < mac/check.py
    else
      [[ $guard =~ ^[a-f0-9]{64}$ ]] || fail "节点状态不明确。"
      echo "隧道已启动，正在查询外部检测服务。"
      docker exec -i -u abc -e CAGE_EXPECTED_SHA256="$guard" "$desktop" python3 - online < mac/check.py
    fi ;;
  stop)
    if [[ -z $ids ]]; then echo "当前未运行。"; exit 0; fi
    dc down
    echo "cage 已停止，个人数据卷保留。" ;;
  start)
    offline=0; show=1
    for arg in "$@"; do
      case $arg in
        --offline) offline=1 ;;
        --no-open) show=0 ;;
        *) fail "不支持的参数，请用 --help 查看用法。" ;;
      esac
    done
    if running "$desktop" || running "$gateway"; then
      running "$desktop" && running "$gateway" || fail "只有一个服务运行，请确认保存工作后先用 stop.command。"
      echo "保留当前桌面，不重新创建。"
    else
      if [[ -f .work.local ]]; then
        for d in "$HOME/Desktop" "$HOME/Downloads" "$HOME/code" "$HOME/Desktop/Shared" "$HOME/.local/share/agent-skills"; do
          [[ -d $d && ! -L $d ]] || fail "工作目录缺失或为符号链接：$d"
          case "$root/" in "$d/"*) fail "请将安装目录移到工作共享范围以外。" ;; esac
        done
      fi
      docker image inspect "$project-gateway:local" >/dev/null 2>&1 || build -t "$project-gateway:local" ./gateway
      if ! docker image inspect "$image:cli" >/dev/null 2>&1; then build_apps; fi
      docker volume create --label app=cage "$profile" >/dev/null
      [[ $(docker volume inspect --format '{{index .Labels "app"}}' "$profile") == cage ]] || fail "同名数据卷不属于 cage。"
      dc up -d --no-build --pull never --wait --wait-timeout 240
    fi
    verify_stack
    if [[ $guard != offline && $offline == 1 ]]; then fail "现有桌面已联网。未中断，请先保存并停止。"; fi
    if [[ $guard == offline && $offline == 0 && -e $node ]]; then
      [[ -f $node && ! -L $node && -O $node && $(stat -f %Lp "$node") == 600 ]] || fail "私有节点须为本人持有的 600 权限普通文件，未导入。"
      docker exec -i "$gateway" /opt/cage/connect < "$node" || fail "未完成连接，请运行 ./checkcage。"
      verify_stack
      [[ $guard != offline ]] || fail "未连接，请检查节点。"
    fi
    echo "cage  $url"
    if [[ $guard == offline ]]; then echo "离线桌面：没有开启外网。"; else echo "隧道运行中。可用 ./checkcage 验证出口。"; fi
    if [[ $show == 1 ]]; then open "$url"; fi ;;
  *) fail "请使用项目入口。" ;;
esac
