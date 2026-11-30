// 一拍里对连连控的观测：浮窗、推流两路信号，怎么算在场，怎么交给核心。
// 推流是主信号：被远程就开推，断开就停（控制端突然消失时 20 秒后停）。浮窗是补充：有时不出（2026-11-30 真机那次），
// 出的时候比推流多留一会（控制端突然消失时 56 秒后才收）。电源断言本机当控制端时也有，不用
import Foundation
import SnugCore

package struct AskLinkSignals: Equatable, Sendable, CustomStringConvertible {
    /// 被远程时的浮窗在屏
    package var overlayVisible: Bool
    /// 推流日志：在不在推、推哪块屏、这一轮开头列出的屏
    package var capture: CaptureSample

    package init(overlayVisible: Bool, capture: CaptureSample) {
        self.overlayVisible = overlayVisible
        self.capture = capture
    }

    /// 任一路给出了在场的正面证据。推流「不知道」（日志监听没在跑、还在回看）不算缺席的证据
    package var isPresent: Bool { overlayVisible || capture.active == true }

    /// 交给核心的中性观测。online：此刻在线的屏，读不到为 nil（不在场时不用读）
    package func observation(online: Set<DisplayID>?) -> RemoteObservation {
        RemoteObservation(present: isPresent, controllers: [], streamedDisplay: capture.display, evidence: description,
                          unreachableDisplays: unreachable(online: online))
    }

    /// 连上那一刻没列出、此刻在线的屏：控制端的屏幕列表是连上时定的，这次连接选不到它们。
    /// 没在连着（下次连上会重新列）、不知道连上时列了哪些、读不到在线的屏时为 nil
    func unreachable(online: Set<DisplayID>?) -> Set<DisplayID>? {
        guard isPresent, let listed = capture.listed, let online else { return nil }
        return online.subtracting(listed)
    }

    /// 写进连入、断开日志；自检按 CaptureCheck.signals(in:) 读回 overlay、capture 两项，改写法时和往返测试一起改
    package var description: String {
        let streaming = capture.active.map { $0 ? "是" : "否" } ?? "未知"
        let listed = capture.listed.map { " 连上时列出=" + $0.sorted().map { "#\($0)" }.joined(separator: "、") } ?? ""
        return "overlay=\(overlayVisible ? "是" : "否") capture=\(streaming)\(listed)"
    }
}
