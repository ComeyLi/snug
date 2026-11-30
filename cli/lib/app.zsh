# 打 App：编译通用二进制、组装 .snug/build/Snug.app、签名。打测试版（dev app、install）和出包（release dist）共用，
# 自己测的就是要发的
use sign

# 通用二进制：Apple 芯片和 Intel 一个包
typeset -gra ARCHS=(--arch arm64 --arch x86_64)

# 只声明简体中文：界面全是中文，系统给的文字（输入框菜单、权限引导）和 App 名（访达、预览）也跟着中文，
# 系统语言是英文时也不会混进英文
write_info_plist() {
  local version=$1
  cat <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
  <key>CFBundleName</key><string>Snug</string>
  <key>CFBundleDisplayName</key><string>Snug</string>
  <key>CFBundleExecutable</key><string>Snug</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${version}</string>
  <key>CFBundleVersion</key><string>${version}</string>
  <key>CFBundleDevelopmentRegion</key><string>zh_CN</string>
  <key>CFBundleLocalizations</key><array><string>zh-Hans</string></array>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>© 2026 AoyamaShou, © 2026 zephyr4123 · MIT</string>
</dict>
</plist>
PLIST
}

# 切模式的帮手进程就是 Snug 自己（带 --set-mode / --restore-mode 运行），不另外打包。调用前先 resolve_identity
build_app() {
  local version; version="$(read_version)"
  step "编译（release，arm64 + x86_64）"
  swift build -c release --product Snug "${ARCHS[@]}"
  local bin; bin="$(swift build -c release "${ARCHS[@]}" --show-bin-path)"
  step "组装 $APP（版本 $version）"
  rm -rf "$APP"
  mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
  cp "$bin/Snug" "$APP/Contents/MacOS/Snug"
  # PermissionFlow 的资源包（本地化文案等），它在 Contents/Resources 里找
  cp -R "$bin/PermissionFlow_PermissionFlow.bundle" "$APP/Contents/Resources/"
  # App 图标；界面里的其它图标都是 SF Symbols
  cp Assets/AppIcon/AppIcon.icns "$APP/Contents/Resources/"
  # 机型库：手机型号唯一的数据源（App 启动时读）
  cp Assets/device-models.json "$APP/Contents/Resources/"
  write_info_plist "$version" > "$APP/Contents/Info.plist"
  step "签名：$(describe_identity)"
  sign "$APP"
  codesign --verify --strict --deep "$APP" || die "签名校验没过：$APP"
  (( DEVELOPER_ID )) || warn "ad-hoc 签名：每次重新打包后辅助功能授权都会失效，也不能发给别人"
}
