# 签名：用哪张证书、签、校验可分发的签名。打测试版（dev）和出包（release）共用

typeset -g IDENTITY=""        # 证书 SHA-1 或名字；空 = ad-hoc
typeset -g DEVELOPER_ID=0     # 1 = Developer ID Application：带 hardened runtime 和时间戳（公证要求）

# 用哪张证书：MAC_SIGNING_IDENTITY（"-" 表示 ad-hoc）；没设就用钥匙串里唯一那张 Developer ID Application；都没有就 ad-hoc。
# 日志里只打 SHA-1 前 8 位：证书名里带着人名和团队号
resolve_identity() {
  local all; all="$(security find-identity -v -p codesigning 2>/dev/null || true)"
  if [[ -n ${MAC_SIGNING_IDENTITY:-} ]]; then
    if [[ $MAC_SIGNING_IDENTITY == "-" ]]; then
      IDENTITY=""
    else
      [[ $all == *"$MAC_SIGNING_IDENTITY"* ]] || die "钥匙串里找不到 MAC_SIGNING_IDENTITY 指定的有效证书"
      IDENTITY="$MAC_SIGNING_IDENTITY"
    fi
  else
    local found=("${(@f)$(print -r -- "$all" | awk '/"Developer ID Application: /{print $2}')}")
    found=(${found:#})
    case ${#found} in
      0) IDENTITY="" ;;
      1) IDENTITY="${found[1]}" ;;
      *) die "钥匙串里有 ${#found} 张 Developer ID Application 证书，请在 $MACHINE_ENV 里用 MAC_SIGNING_IDENTITY 指定一张" ;;
    esac
  fi
  DEVELOPER_ID=0
  if [[ -n $IDENTITY ]]; then
    local line
    for line in "${(@f)all}"; do
      if [[ $line == *"$IDENTITY"* && $line == *'"Developer ID Application: '* ]]; then DEVELOPER_ID=1; fi
    done
  fi
  return 0
}

describe_identity() {
  if [[ -z $IDENTITY ]]; then print -- "ad-hoc"
  elif (( DEVELOPER_ID )); then print -- "Developer ID（${IDENTITY[1,8]}…）"
  else print -- "${IDENTITY[1,8]}…"; fi
}

# 签名。时间戳服务偶尔连不上（SpeakMore 0.17.2 连着两次断在这里）：只对这一种错重签，最多 3 次
sign() {
  local target=$1
  local flags=(--force --sign "${IDENTITY:--}")
  (( DEVELOPER_ID )) && flags+=(--timestamp)
  [[ -d $target ]] && { flags+=(--identifier "$BUNDLE_ID"); (( DEVELOPER_ID )) && flags+=(--options runtime); }
  local err; err="$(mktemp)"
  local attempt
  for attempt in 1 2 3; do
    if codesign "${flags[@]}" "$target" 2>"$err"; then rm -f "$err"; return 0; fi
    if (( attempt == 3 )) || ! grep -q "timestamp service is not available" "$err"; then
      cat "$err" >&2; rm -f "$err"
      die "签名失败：$target"
    fi
    warn "codesign：时间戳服务没连上（第 $attempt 次），5 秒后重签"
    sleep 5
  done
}

# 可分发的签名：Developer ID、带时间戳、App 还要 hardened runtime
verify_distribution_signature() {
  local target=$1 details
  codesign --verify --strict --deep "$target" || die "签名校验没过：$target"
  details="$(codesign -dvv "$target" 2>&1)"
  [[ $details == *"Authority=Developer ID Application:"* && $details == *"Timestamp="* ]] \
    || die "$target 不是带时间戳的 Developer ID 签名"
  if [[ -d $target && $details != *"(runtime)"* ]]; then die "$target 没开 hardened runtime"; fi
}
