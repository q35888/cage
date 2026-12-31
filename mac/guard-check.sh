#!/bin/sh
# 由 Mac 通过标准输入交给网关，只返回状态或出口摘要，不输出节点。
set -eu
test -f /run/cage/protected
nft list chain inet cage egress | grep -q "policy drop"
nft list chain inet cage dns | grep -Eq "ip daddr 127[.]0[.]0[.]11 .*drop"
nft list chain inet cage ingress | grep -q "policy drop"
state=$(nft -j list set inet cage peer | jq -er '.nftables[] | .set? | select(.name=="peer") | (.elem // []) | if length==0 then "offline" elif length==1 then .[0].concat[0] else error("peer count") end' 2>/dev/null)
if [ "$state" = offline ]; then
  if pgrep -x sing-box >/dev/null || ip link show tun0 >/dev/null 2>&1; then exit 1; fi
  echo offline
else
  pgrep -x sing-box >/dev/null && ip link show tun0 >/dev/null 2>&1 || exit 1
  printf %s "$state" | sha256sum | cut -c1-64
fi
