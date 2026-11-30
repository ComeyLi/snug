# README 的图在 GitHub 上显示的是不是完整的，坏的清缓存重取（只由 snug ops camo 调；只用标准库）。
#
# GitHub 页面上的外链图片都经它的图片代理 camo 转发：camo.githubusercontent.com/<签名>/<源地址的十六进制>。
# camo 回源偶尔取坏，又照我们一年 immutable 的缓存头存着，页面上就一直是一块空白：
# 11-18 存成了 0 字节；11-30 存成了截断的（动图 4,968,074 字节只剩 4 MiB，content-length 也跟着改了），
# 缓存年龄约 3 天——推完 README 那次验过也挡不住，缓存被挤掉、camo 重新回源时才坏。
#
# 判好坏：国内源 media/ 下的文件名带内容指纹（sha256 前 8 位，snug ops media 起的），camo 取回来的算一遍，
# 对上就是好的，不用再下源文件。坏的发 PURGE 清掉 camo 的缓存（不用鉴权），重取再判一次。
# 页面由 snug ops camo 用 GitHub API 渲染好传进来：camo 地址只跟源地址有关，和页面上的一样
from __future__ import annotations  # macOS 自带的 python3 是 3.9，不认 X | None 的写法

import argparse
import hashlib
import http.client
import json
import re
import sys
import time
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from typing import Callable

CAMO = re.compile(r"https://camo\.githubusercontent\.com/[0-9a-f]+/([0-9a-f]+)")
FINGERPRINT = re.compile(r"\.([0-9a-f]{8})\.[a-z0-9]+$")
GOOD = "好"
# 网络上会抛的：连不上、超时、HTTP 错误码（都是 OSError），传到一半断了（IncompleteRead）
NETWORK_ERRORS = (OSError, http.client.HTTPException)


@dataclass
class Result:
    source: str
    before: str
    after: str | None = None  # 清过缓存才有

    @property
    def ok(self) -> bool:
        return (self.after or self.before) == GOOD


def media_images(pages: list[str], media_base: str) -> tuple[list[tuple[str, str]], int]:
    """页面里经 camo 的图：国内源 media/ 下的按出现顺序去重成（camo 地址, 源地址），别的只计数"""
    images: dict[str, str] = {}
    others: set[str] = set()
    for page in pages:
        for match in CAMO.finditer(page):
            url = match.group(0)
            source = bytes.fromhex(match.group(1)).decode("utf-8", errors="replace")
            if source.startswith(media_base + "/"):
                images.setdefault(url, source)
            else:
                others.add(url)
    return list(images.items()), len(others)


def fingerprint(source: str) -> str | None:
    match = FINGERPRINT.search(source)
    return match.group(1) if match else None


def verdict(body: bytes, want: str) -> str:
    if not body:
        return "坏：0 字节"
    if hashlib.sha256(body).hexdigest()[:8] == want:
        return GOOD
    return f"坏：{len(body)} 字节，内容指纹不是 {want}"


def probe(url: str, want: str, fetch: Callable[[str], bytes]) -> str:
    try:
        return verdict(fetch(url), want)
    except NETWORK_ERRORS as error:
        return f"取不到：{error}"


def check_one(url, source, fetch, purge, wait) -> Result:
    want = fingerprint(source)
    if want is None:
        return Result(source, "文件名里没有内容指纹，核对不了")
    before = probe(url, want, fetch)
    if before == GOOD:
        return Result(source, before)
    try:
        purge(url)
    except NETWORK_ERRORS as error:
        return Result(source, before, f"清缓存失败：{error}")
    wait()
    return Result(source, before, probe(url, want, fetch))


def check_all(images, fetch, purge, wait) -> list[Result]:
    # 四十来张、每张最大 5 MiB，一张张取要两分钟；camo 扛得住几路并发
    with ThreadPoolExecutor(max_workers=8) as pool:
        return list(pool.map(lambda image: check_one(*image, fetch, purge, wait), images))


def request(url: str, method: str = "GET") -> bytes:
    req = urllib.request.Request(url, method=method, headers={"User-Agent": "snug-cli"})
    with urllib.request.urlopen(req, timeout=60) as response:
        return response.read()


def purge(url: str) -> None:
    body = request(url, "PURGE")
    try:
        status = json.loads(body).get("status")
    except ValueError:
        status = None
    if status != "ok":
        raise OSError(f"camo 回的是 {body[:200]!r}")


def main() -> int:
    parser = argparse.ArgumentParser(description="README 的图经 GitHub 图片代理取回来是否完整，坏的清缓存重取")
    parser.add_argument("--media-base", required=True, help="国内源 media/ 的地址，不带结尾的 /")
    parser.add_argument("pages", nargs="+", help="GitHub API 渲染好的 README（HTML）")
    args = parser.parse_args()
    sys.stdout.reconfigure(line_buffering=True)  # 和 stderr 的出错行按先后交错，接管道时也不乱序

    pages = [open(path, encoding="utf-8").read() for path in args.pages]
    images, others = media_images(pages, args.media_base)
    if not images:
        print(f"❌ 渲染出来的页面里一张国内源的图都没有（{args.media_base}/）：页面没渲染对，或者 camo 地址的格式变了", file=sys.stderr)
        return 1
    skipped = f"（另有 {others} 张不在国内源，不核对）" if others else ""
    print(f"==> 经 GitHub 图片代理核对 {len(images)} 张国内源的图{skipped}")

    results = check_all(images, request, purge, wait=lambda: time.sleep(2))
    for result in results:
        if result.before != GOOD:
            name = result.source.rsplit("/", 1)[-1]
            after = "（没清缓存）" if result.after is None else f" → 清缓存后：{result.after}"
            print(f"{'✅' if result.ok else '❌'} {name}：{result.before}{after}")

    failed = [r for r in results if not r.ok]
    fixed = [r for r in results if r.ok and r.after is not None]
    if failed:
        print(f"❌ {len(failed)} 张还是坏的：camo 回源又没取好就过一会儿再跑一次", file=sys.stderr)
        return 1
    if fixed:
        print(f"✅ {len(images)} 张都完整了，其中 {len(fixed)} 张是清了缓存重取的")
    else:
        print(f"✅ {len(images)} 张都完整")
    return 0


if __name__ == "__main__":
    sys.exit(main())
