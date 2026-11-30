# cli/tools/camo.py 的单测：snug dev check 会跑
#   python3 -B -m unittest discover -s cli/tools -p 'test_*.py'
# 页面片段照 GitHub API 渲染的真实格式造；取图、清缓存用假的，不碰网络
import hashlib
import unittest

import camo

BASE = "https://dl.zephyrxiang.com/snug/media"
GOOD = b"good image bytes"
FP = hashlib.sha256(GOOD).hexdigest()[:8]


def camo_url(source, signature="ab12"):
    return f"https://camo.githubusercontent.com/{signature}/{source.encode().hex()}"


def img(source, signature="ab12"):
    return f'<a target="_blank" rel="noopener noreferrer nofollow" href="{camo_url(source, signature)}"><img src="{camo_url(source, signature)}" width="30%" alt="演示" data-canonical-src="{source}" style="max-width: 100%;"></a>'


class FakeCamo:
    """camo 的缓存：每个地址一串回应，清一次缓存换下一个"""

    def __init__(self, responses):
        self.responses = {url: list(bodies) for url, bodies in responses.items()}
        self.purged = []

    def fetch(self, url):
        body = self.responses[url][0]
        if isinstance(body, Exception):
            raise body
        return body

    def purge(self, url):
        self.purged.append(url)
        if len(self.responses[url]) > 1:
            self.responses[url].pop(0)


class ImagesTest(unittest.TestCase):
    def test_keeps_media_images_in_order_and_dedups(self):
        a, b = f"{BASE}/phone-demo.2cee4e81.webp", f"{BASE}/hero.e4ceb0af.png"
        html = img(a) + img("https://api.star-history.com/svg?repos=x", "cd34") + img(b, "ef56") + img(a)
        images, others = camo.media_images([html, img(b, "ef56")], BASE)
        self.assertEqual(images, [(camo_url(a), a), (camo_url(b, "ef56"), b)])
        self.assertEqual(others, 1)

    def test_prefix_must_be_a_whole_path_segment(self):
        images, others = camo.media_images([img(f"{BASE}-old/x.e4ceb0af.png")], BASE)
        self.assertEqual((images, others), ([], 1))

    def test_fingerprint(self):
        self.assertEqual(camo.fingerprint(f"{BASE}/phone-demo.2cee4e81.webp"), "2cee4e81")
        self.assertIsNone(camo.fingerprint(f"{BASE}/phone-demo.webp"))


class CheckTest(unittest.TestCase):
    source = f"{BASE}/demo.{FP}.webp"

    def run_check(self, *bodies):
        url = camo_url(self.source)
        fake = FakeCamo({url: bodies})
        results = camo.check_all([(url, self.source)], fake.fetch, fake.purge, wait=lambda: None)
        return results[0], fake.purged

    def test_intact_image_is_left_alone(self):
        result, purged = self.run_check(GOOD)
        self.assertEqual((result.before, result.after), ("好", None))
        self.assertEqual(purged, [])

    def test_truncated_image_is_purged_and_refetched(self):
        result, purged = self.run_check(GOOD[:4], GOOD)
        self.assertEqual(result.before, f"坏：4 字节，内容指纹不是 {FP}")
        self.assertEqual(result.after, "好")
        self.assertEqual(len(purged), 1)

    def test_empty_image_is_reported_as_empty(self):
        result, _ = self.run_check(b"", GOOD)
        self.assertEqual(result.before, "坏：0 字节")

    def test_fetch_error_counts_as_bad(self):
        result, purged = self.run_check(OSError("HTTP Error 404: Not Found"), GOOD)
        self.assertEqual(result.before, "取不到：HTTP Error 404: Not Found")
        self.assertEqual((result.after, len(purged)), ("好", 1))

    def test_still_bad_after_purge_is_failed(self):
        result, _ = self.run_check(GOOD[:4], GOOD[:8])
        self.assertTrue(result.after.startswith("坏"))
        self.assertFalse(result.ok)

    def test_name_without_fingerprint_is_failed_without_purging(self):
        url = camo_url(f"{BASE}/demo.webp")
        fake = FakeCamo({url: [GOOD]})
        result = camo.check_all([(url, f"{BASE}/demo.webp")], fake.fetch, fake.purge, wait=lambda: None)[0]
        self.assertEqual(result.before, "文件名里没有内容指纹，核对不了")
        self.assertFalse(result.ok)
        self.assertEqual(fake.purged, [])


if __name__ == "__main__":
    unittest.main()
