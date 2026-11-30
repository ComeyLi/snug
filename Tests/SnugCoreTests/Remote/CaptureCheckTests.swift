import Foundation
import Testing
@testable import SnugCore

// 走 ScreenCaptureKit 的远控共用的自检条目，用假远控「甲」和假抓屏进程 Recorder。各家真实日志的核对在各自的自检测试里

private let source = CaptureSource(process: "Recorder", audio: .withPicture)
private let since = Date(timeIntervalSince1970: 1_795_000_000)

private func snugLog(_ lines: [String]) -> [String] {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
    return lines.enumerated().map { "[\(f.string(from: since + 60 + Double($0.offset)))] [info] \($0.element)" }
}

private func scope(_ records: [CaptureLogRecord]?, log: [String] = [], process: CaptureCheck.Process? = nil) -> CaptureCheck.Scope {
    CaptureCheck.Scope(remote: fakeRemote, source: source, process: process, capture: records, snugLog: snugLog(log), since: since, hours: 4,
                       onlineSnugDisplays: [])
}

private func item(_ title: String, in items: [RemoteCheck.Item]) -> RemoteCheck.Item? {
    items.first { $0.title == title }
}

/// 读回「overlay=是 capture=否」这种写法
private func read(_ evidence: String) -> CaptureCheck.Lit? {
    let fields = Dictionary(uniqueKeysWithValues: evidence.split(separator: " ").compactMap { pair -> (String, String)? in
        let kv = pair.split(separator: "=", maxSplits: 1)
        return kv.count == 2 ? (String(kv[0]), String(kv[1])) : nil
    })
    guard let overlay = fields["overlay"], let capture = fields["capture"] else { return nil }
    return (overlay == "是", capture == "未知" ? nil : capture == "是")
}

@Suite("推流自检 CaptureCheck")
struct CaptureCheckTests {
    @Test("推流框架：没有程序链接 ScreenCaptureKit 不通过，有就列出来")
    func framework() {
        #expect(CaptureCheck.framework(linkers: [], remote: fakeRemote).status == .fail)
        #expect(CaptureCheck.framework(linkers: ["Contents/MacOS/Recorder"], remote: fakeRemote).detail == "ScreenCaptureKit：Contents/MacOS/Recorder")
    }

    @Test("推流日志：Snug 记到的远程对得上推流开始才通过；只认此刻的抓屏进程，核对范围从它启动时算")
    func replay() {
        let start = since + 60
        let records = [
            CaptureLogRecord(date: start, event: .displayDescribed(57), processID: 100),
            CaptureLogRecord(date: start + 0.1, event: .captureStarted(stream: 1), processID: 100),
            CaptureLogRecord(date: start + 30, event: .captureStopped(stream: 1), processID: 100),
        ]
        let log = ["检测到 甲 连入（overlay=否 capture=是 距上次在场 0.00s）", "会话：开始（控制端 读不到名字）"]
        let items = CaptureCheck.capture(scope(records, log: log), remote: fakeRemote, audio: .withPicture, fallback: "浮窗")
        #expect(item("推流日志", in: items)?.detail == "推流开始 1 次、停止 1 次；Snug 记到的 1 次远程都对得上")
        #expect(item("推流屏", in: items)?.status == .info)   // Snug 日志里没建过屏：推的不是 Snug 的屏
        // 抓屏进程换过（200 在核对起点之后启动）：100 打的不算，范围从 200 启动时算
        let restarted = scope(records, log: log, process: CaptureCheck.Process(pid: 200, start: since + 3600))
        #expect(restarted.window.hasPrefix("Recorder "))
        #expect(item("推流日志", in: CaptureCheck.capture(restarted, remote: fakeRemote, audio: .withPicture, fallback: "浮窗"))?.status == .warn)
    }

    @Test("推流屏：声音另走一路的才要求认出声音流；和画面同一路的不要求")
    func soundStream() {
        let records = [
            CaptureLogRecord(date: since + 60, event: .displayDescribed(1)),
            CaptureLogRecord(date: since + 60.1, event: .captureStarted(stream: 1)),
        ]
        #expect(item("推流屏", in: CaptureCheck.capture(scope(records), remote: fakeRemote, audio: .separateStream, fallback: "x"))?.status == .warn)
        #expect(item("推流屏", in: CaptureCheck.capture(scope(records), remote: fakeRemote, audio: .withPicture, fallback: "x"))?.status == .info)
        #expect(item("推流日志", in: CaptureCheck.capture(scope(nil), remote: fakeRemote, audio: .withPicture, fallback: "x"))?.status == .warn)
    }

    @Test("连接检测：按这家的读法数推流信号亮了几次；监听没就绪的不计；一次都没亮不通过；没有远程不报")
    func detection() {
        func status(_ captures: [String]) -> RemoteCheck.Status? {
            let log = captures.flatMap { ["检测到 甲 连入（overlay=否 capture=\($0) 距上次在场 0.00s）", "会话：开始（控制端 读不到名字）"] }
            return CaptureCheck.detection(scope([], log: log).snug, remote: fakeRemote, overlay: "浮窗", fallback: "浮窗", read: read)?.status
        }
        #expect(status(["是", "是"]) == .ok)
        #expect(status(["是", "未知"]) == .ok)
        #expect(status(["是", "否"]) == .warn)
        #expect(status(["否"]) == .fail)
        #expect(status([]) == nil)
    }
}
