#!/bin/bash
# Mac 入口只访问本机 Docker Desktop，使用端口区分独立项目与配置卷。
set -euo pipefail
cd -P "$(dirname "$0")/.."
root=$PWD
fail() { echo "cage: $*" >&2; exit 1; }
valid_port() { [[ $1 =~ ^[1-9][0-9]{0,4}$ ]] && (( $1 >= 1024 && $1 <= 65535 )); }
export CAGE_PORT=${CAGE_PORT:-4000}
valid_port "$CAGE_PORT" && [[ $CAGE_PORT != 3000 ]] || fail "请用 1024–65535 的端口，3000 保留。"
project=cage
if [[ $CAGE_PORT != 4000 ]]; then project="cage-$CAGE_PORT"; fi
url="http://127.0.0.1:$CAGE_PORT/"
profile="${project}_personal_config"
node="$HOME/.config/$project/node.json"
image="$project-desktop"
gateway="$project-gateway-1"
desktop="$project-desktop-1"
export PATH="/Applications/Docker.app/Contents/Resources/bin:/usr/bin:/bin:/usr/sbin:/sbin:$HOME/.docker/bin:/usr/local/bin:/opt/homebrew/bin"
unset DOCKER_CONTEXT DOCKER_TLS_VERIFY DOCKER_CERT_PATH COMPOSE_FILE COMPOSE_PROJECT_NAME COMPOSE_PROFILES COMPOSE_ENV_FILES
export DOCKER_HOST="unix://$HOME/.docker/run/docker.sock" COMPOSE_DISABLE_ENV_FILE=1
[[ -S "$HOME/.docker/run/docker.sock" ]] || fail "请先打开 Docker Desktop，等引擎就绪。"
docker info >/dev/null 2>&1 && docker compose version >/dev/null || fail "需要 Docker Desktop 和新版 Docker Compose。"
files=(-f compose.yaml)
if [[ -f .work.local ]]; then files+=(-f compose.work.yaml); fi
dc() { docker compose -p "$project" "${files[@]}" "$@"; }

# 同端口有另一份安装时，不能误停、替换或把节点交给它。
ids=$(docker ps -aq --filter "label=com.docker.compose.project=$project")
for id in $ids; do
  owner=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$id")
  [[ $owner -ef $root ]] || fail "此端口已有其他目录的实例。请回原目录操作。"
done
running() { [[ $(docker inspect --format '{{.State.Running}}' "$1" 2>/dev/null || :) == true ]]; }

# 下载代理只用于构建，不写入镜像参数文件或桌面进程。
build() {
  local port=${CAGE_BUILD_PROXY_PORT:-} proxy
  if [[ -n $port ]]; then
    valid_port "$port" || fail "构建代理端口不正确。"
    proxy="http://host.docker.internal:$port"
    docker build --build-arg "HTTPS_PROXY=$proxy" --build-arg "HTTP_PROXY=$proxy" \
      --build-arg "https_proxy=$proxy" --build-arg "http_proxy=$proxy" "$@"
  else
    docker build "$@"
  fi
}

build_apps() {
  echo "构建并检查 Claude Code 和 Chrome；不会重启正在运行的桌面。"
  build "$@" -t "$image:pending" ./desktop
  docker run --rm --network none --user abc -e HOME=/tmp --entrypoint /bin/bash "$image:pending" -ec '
    test -r /opt/cage/assets/canary.png
    test -x /usr/bin/claude
    test -x /usr/bin/google-chrome-stable
    if command -v claude-desktop >/dev/null; then exit 1; fi
    /usr/bin/claude --version
    /usr/bin/google-chrome-stable --version
  '
  if docker image inspect "$image:cli" >/dev/null 2>&1; then docker tag "$image:cli" "$image:previous"; fi
  docker tag "$image:pending" "$image:cli"
}

# 同时验证命名空间、串流端口和实际防火墙，不能只看容器状态。
verify_stack() {
  local gid mode published
  running "$gateway" && running "$desktop" || fail "桌面或网关未启动。"
  local container owner
  for container in "$gateway" "$desktop"; do
    owner=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project.working_dir"}}' "$container")
    [[ $owner -ef $root ]] || fail "实例不是当前目录启动的。"
  done
  gid=$(docker inspect --format '{{.Id}}' "$gateway")
  mode=$(docker inspect --format '{{.HostConfig.NetworkMode}}' "$desktop")
  [[ $mode == "container:$gid" ]] || fail "桌面没有使用本实例网关。"
  published=$(docker port "$gateway" 3000/tcp)
  [[ $published == "127.0.0.1:$CAGE_PORT" ]] || fail "网页端口不是预期的本机地址。"
  docker exec -u abc "$desktop" sh -ec '
    test ! -e /var/run/docker.sock
    grep -qE "^CapEff:[[:space:]]+0+$" /proc/self/status
    grep -qE "^NoNewPrivs:[[:space:]]+1$" /proc/self/status
  ' || fail "普通用户的权限边界不符合预期。"
  guard=$(docker exec -i "$gateway" sh -se < mac/guard-check.sh) || fail "防火墙或隧道状态异常。"
  curl -q --noproxy "*" --fail --silent --max-time 5 -o /dev/null "$url" || fail "本地桌面没有响应。"
}
