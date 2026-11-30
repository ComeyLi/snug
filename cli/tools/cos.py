# 往国内源（腾讯云 COS）传文件。只由 cli/lib/cos.zsh 调，桶、地域、密钥都在环境变量里；依赖见 cos-requirements.txt。
#   put   <本地文件> <对象名> <缓存头>                       发过就不改的对象
#   alias <本地文件> <对象名> <缓存头> <版本> [下载文件名]     「最新版」地址：只往新版本换
# 每个对象带 x-cos-meta-sha256：重跑时内容一样就跳过，不一样就拒绝（不会悄悄盖掉发过的东西）
import hashlib
import os
import sys

from qcloud_cos import CosConfig, CosS3Client
from qcloud_cos.cos_exception import CosServiceError

TYPES = {".dmg": "application/x-apple-diskimage", ".sha256": "text/plain; charset=utf-8",
         ".pack": "application/octet-stream", ".json": "application/json; charset=utf-8",
         ".png": "image/png", ".jpg": "image/jpeg", ".jpeg": "image/jpeg", ".webp": "image/webp",
         ".gif": "image/gif", ".mp4": "video/mp4"}
env = os.environ
BUCKET = env["COS_BUCKET"]
client = CosS3Client(CosConfig(Region=env["COS_REGION"], SecretId=env["TENCENTCLOUD_SECRET_ID"],
                               SecretKey=env["TENCENTCLOUD_SECRET_KEY"]))


def sha256(path):
    digest = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def meta(key):
    """对象的 x-cos-meta-*（去掉前缀、键名小写）；对象不在返回 None"""
    try:
        headers = client.head_object(Bucket=BUCKET, Key=key)
    except CosServiceError as error:
        if error.get_status_code() == 404:
            return None
        raise
    prefix = "x-cos-meta-"
    return {k.lower()[len(prefix):]: v for k, v in headers.items() if k.lower().startswith(prefix)}


def upload(path, key, cache, digest, extra=None, disposition=None):
    fields = {"sha256": digest, **(extra or {})}
    options = {"ContentType": TYPES[os.path.splitext(key)[1].lower()], "CacheControl": cache,
               "Metadata": {f"x-cos-meta-{k}": v for k, v in fields.items()}}
    if disposition:
        options["ContentDisposition"] = disposition
    client.upload_file(Bucket=BUCKET, Key=key, LocalFilePath=path, **options)
    if (meta(key) or {}).get("sha256") != digest:
        sys.exit(f"传完回读核对不上：{key}")


def put(path, key, cache):
    digest = sha256(path)
    current = meta(key)
    if current is not None:
        if current.get("sha256") == digest:
            print(f"已在上面，跳过：{key}")
            return
        sys.exit(f"{key} 已经在国内源上，内容不一样：发过的不改，要改就换名字（安装包就升版本号）")
    upload(path, key, cache, digest)
    print(f"已传：{key}")


def alias(path, key, cache, version, filename=None):
    digest = sha256(path)
    current = meta(key)
    if current is not None:
        now = current.get("version", "0.0.0")
        if tuple(map(int, now.split("."))) > tuple(map(int, version.split("."))):
            print(f"最新版地址已经是更新的 {now}，不往回换")
            return
        if now == version and current.get("sha256") == digest:
            print(f"最新版地址已经是 {version}，跳过")
            return
    upload(path, key, cache, digest, {"version": version}, filename and f'attachment; filename="{filename}"')
    print(f"最新版地址换成了 {version}：{key}")


command, *args = sys.argv[1:]
{"put": put, "alias": alias}[command](*args)
