#!/usr/bin/env python3
"""cage 网络自检（仅标准库）：python3 - offline|online < mac/check.py。
在线另需环境变量 CAGE_EXPECTED_SHA256；只访问约定端点，不回显地址、摘要、异常或响应正文。
仅全部通过退出 0；失败、异常、外部检测不可用或总超时均非零。
"""
import errno
import hashlib
import hmac
import http.client
import ipaddress
import json
import os
import re
import socket
import ssl
import struct
import sys
import threading
import time
from contextlib import closing

PUBLIC_DNS, DOCKER_DNS = "1.1.1.1", "127.0.0.11"
PUBLIC_IPV6 = "2606:4700:4700::1111"  # 1.1.1.1 对应的 Cloudflare IPv6 地址
GEO_HOST, CHECK_HOST = "edns.ip-api.com", "example.com"
SOCKET_TIMEOUT, GLOBAL_TIMEOUT, MAX_BODY = 8.0, 20.0, 64 * 1024
AF4, AF6, TCP, UDP = socket.AF_INET, socket.AF_INET6, socket.SOCK_STREAM, socket.SOCK_DGRAM

# example.com A IN 的最小 DNS 查询，用于观察 53 端口是否有响应。
DNS_QUERY = (struct.pack("!HHHHHH", 0x4347, 0x0100, 1, 0, 0, 0)
             + b"\x07example\x03com\x00" + struct.pack("!HH", 1, 1))
# 未建立连接、无回包或本地拒绝属于预期阻断；本地资源错误仍作为异常上抛。
BLOCKED = frozenset({errno.ENETUNREACH, errno.EHOSTUNREACH, errno.ETIMEDOUT,
                     errno.ECONNREFUSED, errno.ECONNRESET, errno.ECONNABORTED,
                     errno.EPIPE, errno.ENETDOWN, errno.EHOSTDOWN, errno.ENETRESET,
                     errno.EAFNOSUPPORT, errno.EPROTONOSUPPORT, errno.EADDRNOTAVAIL,
                     errno.EACCES, errno.EPERM})

def is_blocked(exc):
    return isinstance(exc, (TimeoutError, socket.timeout)) or exc.errno in BLOCKED

def attempt(family, kind, address, payload=None):
    """连接一次并按需收发；UDP 无 payload 时只查路由、不发包。"""
    try:
        with socket.socket(family, kind) as sock:
            sock.settimeout(SOCKET_TIMEOUT)
            sock.connect(address)
            if payload is not None:
                sock.sendall(payload)
                sock.recv(2048)
            return True
    except OSError as exc:
        if is_blocked(exc): return False
        raise

def system_ipv4():
    """系统解析 example.com；每个返回的 IPv4 都必须是公网地址。"""
    try:
        infos = socket.getaddrinfo(CHECK_HOST, None, AF4, TCP)
        found = False
        for family, _, _, _, addr in infos:
            if family != AF4 or not addr: continue
            ip = ipaddress.IPv4Address(addr[0])
            if not ip.is_global or ip.is_multicast: return False
            found = True
        return found
    except (OSError, ValueError):
        return False

def https_text(host, path):
    """校验证书，仅允许检测站的单次固定格式跳转。失败不回显响应内容。"""
    try:
        connection = http.client.HTTPSConnection(host, 443, timeout=SOCKET_TIMEOUT,
                                                context=ssl.create_default_context())
        with closing(connection) as conn:
            conn.request("GET", path, headers={"Connection": "close"})
            response = conn.getresponse()
            # 检测站用一次性子域名触发全新的 DNS 查询，只允许这一次同域跳转。
            if host == GEO_HOST and response.status == 302:
                match = re.fullmatch(r"https://([a-zA-Z0-9-]{1,63}\.edns\.ip-api\.com)/json",
                                     response.getheader("Location", ""))
                return https_text(match[1], "/json") if match else None
            if response.status != 200: return None
            data = response.read(MAX_BODY + 1)
            if len(data) > MAX_BODY: return None
            return data.decode("utf-8")
    except (OSError, http.client.HTTPException, UnicodeError):
        return None

def exit_digest(expected):
    body = https_text(PUBLIC_DNS, "/cdn-cgi/trace")
    if body is None: return None
    fields = [line.partition("=") for line in body.splitlines()]
    ips = [value.strip() for key, sep, value in fields if sep and key.strip() == "ip"]
    if len(ips) != 1: return None
    try:
        ip = ipaddress.ip_address(ips[0])
    except ValueError:
        return None
    if ip.version != 4: return False
    actual = hashlib.sha256(str(ip).encode("ascii")).hexdigest()
    return hmac.compare_digest(actual, expected)

def dns_geo():
    body = https_text(GEO_HOST, "/json")
    if body is None: return None
    try:
        data = json.loads(body)
    except ValueError:
        return None
    dns = data.get("dns") if isinstance(data, dict) else None
    geo = dns.get("geo") if isinstance(dns, dict) else None
    if not isinstance(geo, str) or not geo.strip(): return None
    return "cloudflare" in geo.lower()

def offline_checks():
    return [
        ("公网 TCP 443", "不通", "可连接", lambda: not attempt(AF4, TCP, (PUBLIC_DNS, 443))),
        ("指定 DNS UDP", "无响应", "收到响应", lambda: not attempt(AF4, UDP, (PUBLIC_DNS, 53), DNS_QUERY)),
        ("指定 DNS TCP", "不通", "可连接", lambda: not attempt(AF4, TCP, (PUBLIC_DNS, 53))),
        ("Docker DNS UDP", "无响应", "收到响应", lambda: not attempt(AF4, UDP, (DOCKER_DNS, 53), DNS_QUERY)),
        ("Docker DNS TCP", "不通", "可连接", lambda: not attempt(AF4, TCP, (DOCKER_DNS, 53))),
        ("IPv6 公网路由", "无路由", "存在路由", lambda: not attempt(AF6, UDP, (PUBLIC_IPV6, 443, 0, 0))),
    ]

def online_checks(expected):
    return [
        ("系统解析 IPv4", "公网地址", "失败或非公网", system_ipv4),
        ("Docker DNS UDP", "无响应", "收到响应", lambda: not attempt(AF4, UDP, (DOCKER_DNS, 53), DNS_QUERY)),
        ("Docker DNS TCP", "不通", "可连接", lambda: not attempt(AF4, TCP, (DOCKER_DNS, 53))),
        ("IPv6 连通性", "不可达", "可连接", lambda: not attempt(AF6, TCP, (PUBLIC_IPV6, 443, 0, 0))),
        ("出口 IP 摘要", "匹配", "不匹配", lambda: exit_digest(expected), None),
        ("外部 DNS 归属", "含 Cloudflare", "不含 Cloudflare", dns_geo, None),
    ]

def run_all(checks, timeout=GLOBAL_TIMEOUT):
    """并发探测；守护线程保证总时限，单项卡住不会拖住输出。"""
    results = ["pending"] * len(checks)
    def work(i, fn):
        try:
            results[i] = fn()
        except Exception:
            results[i] = "error"
    threads = [threading.Thread(target=work, args=(i, c[3]), daemon=True)
               for i, c in enumerate(checks)]
    for thread in threads: thread.start()
    deadline = time.monotonic() + timeout
    for thread in threads: thread.join(max(0.0, deadline - time.monotonic()))
    out = []
    for i, c in enumerate(checks):
        fallback = c[4] if len(c) > 4 else "error"
        out.append((c, results[i] if results[i] != "pending" else fallback))
    return out

def report(results):
    failed = unavailable = False
    for item, outcome in results:
        if outcome is True:
            tag, detail = "通过", item[1]
        elif outcome is False:
            tag, detail, failed = "失败", item[2], True
        elif outcome is None:
            tag, detail, unavailable = "不可用", "外部检测不可用", True
        else:
            tag, detail, failed = "失败", "检测异常或超时", True
        print(f"[{tag}] {item[0]}：{detail}")
    if failed: print("结果：存在失败项" + ("，且外部检测不可用" if unavailable else ""))
    elif unavailable: print("结果：外部检测不可用，未全部通过")
    else:
        print("结果：全部通过")
        return 0
    return 1

def main():
    if len(sys.argv) != 2 or sys.argv[1] not in ("offline", "online"):
        print("用法：check.py offline | online")
        return 1
    mode = sys.argv[1]
    if mode == "offline":
        checks = offline_checks()
    else:
        expected = os.environ.get("CAGE_EXPECTED_SHA256", "").strip().lower()
        if not re.fullmatch(r"[0-9a-f]{64}", expected):
            print("配置错误：缺少或无效的出口摘要")
            return 1
        checks = online_checks(expected)
    print(f"{'离线' if mode == 'offline' else '在线'}网络自检")
    return report(run_all(checks))

if __name__ == "__main__":
    try:
        code = main()
    except KeyboardInterrupt:
        print("自检中断")
        code = 130
    except Exception:
        print("自检异常：未完成")
        code = 1
    sys.exit(code)
