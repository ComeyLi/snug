// 不要权限就能看的屏幕状态：
//   screens                 在线的显示器：编号、序列号、位置大小（点）、当前模式（点 / 像素）
//   screens windows <pid>   这个进程此刻显示着的窗口：编号、层级、标题、位置大小（远控「正在被控」的浮窗之类）
import CoreGraphics
import Foundation

let args = CommandLine.arguments
if args.count >= 3, args[1] == "windows", let pid = Int32(args[2]) {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    for w in list where (w[kCGWindowOwnerPID as String] as? Int32) == pid {
        let b = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
        print("#\(w[kCGWindowNumber as String] ?? "?") layer \(w[kCGWindowLayer as String] ?? "?") \"\(w[kCGWindowName as String] ?? "")\" @\(b["X"] ?? 0),\(b["Y"] ?? 0) \(b["Width"] ?? 0)×\(b["Height"] ?? 0)")
    }
} else {
    var ids = [CGDirectDisplayID](repeating: 0, count: 16)
    var count: UInt32 = 0
    CGGetOnlineDisplayList(16, &ids, &count)
    for id in ids.prefix(Int(count)) {
        let b = CGDisplayBounds(id), m = CGDisplayCopyDisplayMode(id)
        print("#\(id) serial \(CGDisplaySerialNumber(id)) @\(Int(b.minX)),\(Int(b.minY)) \(Int(b.width))×\(Int(b.height)) 模式 \(m?.width ?? 0)×\(m?.height ?? 0) 点 / \(m?.pixelWidth ?? 0)×\(m?.pixelHeight ?? 0) 像素")
    }
}
