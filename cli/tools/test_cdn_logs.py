# cli/tools/cdn_logs.py 的单测：snug dev check 会跑（系统 python3，没装腾讯云 SDK，所以只测不连云的部分）
#   python3 -B -m unittest discover -s cli/tools -p 'test_*.py'
# IP 用文档专用网段（203.0.113.0/24）和 IPv6 文档前缀（2001:db8::/32）
import hashlib
import unittest

import cdn_logs as cl


def digest(ip):
    return hashlib.sha256(ip.encode()).hexdigest()


class ToFetchTest(unittest.TestCase):
    def test_only_missing_and_changed(self):
        remote = {"mainland-2026111300": 900, "mainland-2026113021": 9890, "overseas-2026113021": 300}
        cached = {"mainland-2026111300": 900, "mainland-2026113021": 9619}
        # 没缓存过的下；这个小时还在往里补、大小变了的重下；大小一样的跳过
        self.assertEqual(cl.to_fetch(remote, cached), ["mainland-2026113021", "overseas-2026113021"])

    def test_nothing_new(self):
        remote = {"mainland-2026111300": 900}
        self.assertEqual(cl.to_fetch(remote, dict(remote)), [])

    def test_cache_older_than_cdn_is_kept(self):
        # CDN 只留 30 天：缓存里更早的不在 remote 里，不下也不删
        self.assertEqual(cl.to_fetch({}, {"mainland-2026100100": 500}), [])


class MergeEgressTest(unittest.TestCase):
    def test_new_ips_are_hashed(self):
        known = cl.merge_egress({}, ["203.0.113.5", "2001:db8::5"], "2026-11-30")
        self.assertEqual(set(known), {digest("203.0.113.5"), digest("2001:db8::5")})
        self.assertNotIn("203.0.113.5", str(known))  # 明文 IP 不落盘
        self.assertEqual(known[digest("203.0.113.5")], {"note": "本机出口", "seen": ["2026-11-30"]})

    def test_seen_days_accumulate_without_duplicates(self):
        known = cl.merge_egress({}, ["203.0.113.5"], "2026-11-29")
        known = cl.merge_egress(known, ["203.0.113.5", "203.0.113.5"], "2026-11-30")
        known = cl.merge_egress(known, ["203.0.113.5"], "2026-11-30")
        self.assertEqual(known[digest("203.0.113.5")]["seen"], ["2026-11-29", "2026-11-30"])

    def test_existing_entries_kept(self):
        # 以前记下的出口（比如换过网络）一直算自测
        old = {digest("203.0.113.9"): {"note": "本机出口", "seen": ["2026-10-14"]}}
        self.assertEqual(cl.merge_egress(old, [], "2026-11-30"), old)


if __name__ == "__main__":
    unittest.main()
