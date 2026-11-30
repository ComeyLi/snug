# 国内源的 CDN 访问日志和本机出口，同步进缓存目录（只由 snug ops stats 调，密钥在环境变量里；依赖见 cos-requirements.txt）。
#   cdn_logs.py --domain <下载域名> <缓存目录>
#
# - 访问日志：整个下载域名的，按小时一份、国内海外分开，存在 <缓存目录>/logs/（算 Snug 的时候再按 /snug/ 挑）。
#   CDN 只留 30 天，缓存一直留着：隔一个月内跑一次，下载量就能一直往前算。日志里有用户的 IP，缓存只放 .snug/、不进 git
# - 只下没缓存过的、和大小跟 CDN 上不一样的（这个小时的日志还在往里补）：第一次补齐 30 天，以后每次只下新的一两份
# - 本机出口：现在的出口 IP 只存 sha256，并进 <缓存目录>/self-ips.json，它的下载都算自测（download_stats.py 读）
from __future__ import annotations  # macOS 自带的 python3 是 3.9，单测用它跑

import argparse
import hashlib
import json
import os
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Iterable

BEIJING = timezone(timedelta(hours=8))
AREAS = ("mainland", "overseas")
PAGE = 1000  # 接口一页最多给这么多
KEEP_DAYS = 30  # CDN 留日志的天数
WORKERS = 8  # 第一次要补齐上千份小文件，一份一份下要好几分钟
EGRESS = ("https://api.ipify.org", "https://api64.ipify.org")  # 前一个只回 IPv4，后一个有 IPv6 就回 IPv6


def to_fetch(remote: dict[str, int], cached: dict[str, int]) -> list[str]:
    """remote、cached 都是 文件名 → 字节数。要下的：没缓存过的，和大小跟 CDN 上不一样的"""
    return sorted(name for name, size in remote.items() if cached.get(name) != size)


def merge_egress(known: dict, ips: Iterable[str], today: str) -> dict:
    """把这次查到的出口并进记下的：键是 IP 的 sha256，记哪几天见过；以前记的一直留着"""
    merged = dict(known)
    for ip in set(ips):
        key = hashlib.sha256(ip.encode()).hexdigest()
        seen = merged.get(key, {}).get("seen", [])
        merged[key] = {"note": "本机出口", "seen": sorted({*seen, today})}
    return merged


def list_remote(domain: str, today) -> dict[str, tuple[int, str]]:
    """CDN 上还留着的访问日志：缓存文件名 → (字节数, 下载地址)"""
    # SDK 只装在 .snug/venv：放在这里导入，单测用系统 python3 也能导入本文件
    from tencentcloud.cdn.v20180606 import cdn_client, models
    from tencentcloud.common import credential

    client = cdn_client.CdnClient(
        credential.Credential(os.environ["TENCENTCLOUD_SECRET_ID"], os.environ["TENCENTCLOUD_SECRET_KEY"]), "")
    remote = {}
    for area in AREAS:
        offset = 0
        while True:
            request = models.DescribeCdnDomainLogsRequest()
            request.from_json_string(json.dumps({
                "Domain": domain,
                "StartTime": f"{today - timedelta(days=KEEP_DAYS - 1)} 00:00:00",
                "EndTime": f"{today} 23:59:59",
                "Area": area,
                "LogType": "access",
                "Offset": offset,
                "Limit": PAGE,
            }))
            logs = client.DescribeCdnDomainLogs(request).DomainLogs or []
            for log in logs:
                remote[f"{area}-{log.LogName}"] = (log.FileSize, log.LogPath)
            if len(logs) < PAGE:
                break
            offset += PAGE
    return remote


def download(url: str, path: Path) -> None:
    # 先写临时文件再改名：中途断掉不会留下半个 gzip，等到读缓存时才炸
    partial = path.with_name(path.name + ".partial")
    try:
        with urllib.request.urlopen(url, timeout=60) as response:
            partial.write_bytes(response.read())
    except OSError as error:
        partial.unlink(missing_ok=True)
        raise OSError(f"下载 {path.name} 失败：{error}") from error
    partial.replace(path)


def egress_ips() -> list[str]:
    found = []
    for url in EGRESS:
        try:
            with urllib.request.urlopen(url, timeout=5) as response:
                ip = response.read().decode().strip()
        except OSError as error:
            print(f"⚠️  查不到本机出口（{url}）：{error}；这次只按特征认自测", file=sys.stderr)
            continue
        if ip:
            found.append(ip)
    return found


def main(argv: list[str]) -> None:
    parser = argparse.ArgumentParser(description="同步国内源的 CDN 访问日志，记下本机出口")
    parser.add_argument("--domain", required=True, help="下载域名，比如 dl.zephyrxiang.com")
    parser.add_argument("cache", type=Path, help="缓存目录：logs/ 和 self-ips.json 放这里")
    args = parser.parse_args(argv)
    today = datetime.now(BEIJING).date()
    logs = args.cache / "logs"
    logs.mkdir(parents=True, exist_ok=True)

    from tencentcloud.common.exception.tencent_cloud_sdk_exception import TencentCloudSDKException

    try:
        remote = list_remote(args.domain, today)
        cached = {path.name: path.stat().st_size for path in logs.iterdir() if not path.name.endswith(".partial")}
        names = to_fetch({name: size for name, (size, _) in remote.items()}, cached)
        with ThreadPoolExecutor(WORKERS) as pool:
            # list() 把每份的结果取一遍：有一份下载失败，异常在这里抛出来
            list(pool.map(lambda name: download(remote[name][1], logs / name), names))
    except (TencentCloudSDKException, OSError) as error:
        raise SystemExit(f"❌ 同步 {args.domain} 的访问日志失败：{error}")
    print(f"访问日志：CDN 上 {len(remote)} 份，这次下了 {len(names)} 份")

    self_ips = args.cache / "self-ips.json"
    known = json.loads(self_ips.read_text()) if self_ips.exists() else {}
    self_ips.write_text(json.dumps(merge_egress(known, egress_ips(), today.isoformat()), indent=2) + "\n")


if __name__ == "__main__":
    main(sys.argv[1:])
