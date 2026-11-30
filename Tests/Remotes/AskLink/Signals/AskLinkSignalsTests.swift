import Foundation
import RemoteAskLink
import SnugCore
import Testing

private let streaming = CaptureSample(active: true, display: 57, listed: [1, 5, 57])
private let stopped = CaptureSample(active: false, display: nil, listed: nil)

@Suite("连连控的信号 AskLinkSignals")
struct AskLinkSignalsTests {
    @Test("在场：浮窗、推流任一路亮了就算；推流不知道、浮窗也没有不算（不出浮窗的时候靠推流）")
    func presence() {
        #expect(AskLinkSignals(overlayVisible: true, capture: stopped).isPresent)
        #expect(AskLinkSignals(overlayVisible: false, capture: streaming).isPresent)
        #expect(!AskLinkSignals(overlayVisible: false, capture: stopped).isPresent)
        #expect(!AskLinkSignals(overlayVisible: false, capture: .unknown).isPresent)
    }

    @Test("观测：推的屏照交；认不出控制端；选不到的屏是连上时没列出、此刻在线的")
    func observation() {
        let o = AskLinkSignals(overlayVisible: false, capture: streaming).observation(online: [1, 5, 57, 58])
        #expect(o.present && o.controllers.isEmpty && o.streamedDisplay == 57)
        #expect(o.unreachableDisplays == [58])
        #expect(AskLinkSignals(overlayVisible: false, capture: streaming).observation(online: [1, 57]).unreachableDisplays == [])
    }

    @Test("选不到的屏不知道或不用报：没在连着（下次连上会重新列）、不知道连上时列了哪些、读不到在线的屏")
    func unreachableUnknown() {
        #expect(AskLinkSignals(overlayVisible: false, capture: stopped).observation(online: [1, 58]).unreachableDisplays == nil)
        let overlayOnly = AskLinkSignals(overlayVisible: true, capture: CaptureSample(active: false, display: nil, listed: nil))
        #expect(overlayOnly.observation(online: [1, 58]).unreachableDisplays == nil)
        #expect(AskLinkSignals(overlayVisible: false, capture: streaming).observation(online: nil).unreachableDisplays == nil)
    }

    @Test("往返：信号快照写进日志再读回，浮窗和推流两路对得上", arguments: [true, false] as [Bool])
    func snapshotRoundTrip(overlay: Bool) {
        for capture in [streaming, stopped, .unknown] {
            let back = CaptureCheck.signals(in: AskLinkSignals(overlayVisible: overlay, capture: capture).description)
            #expect(back?.overlay == overlay)
            #expect(back.map { $0.capture == capture.active } == true)
        }
        #expect(AskLinkSignals(overlayVisible: true, capture: streaming).description == "overlay=是 capture=是 连上时列出=#1、#5、#57")
    }

    @Test("身份：注入事件的是主程序 AskLink；每次连接时认屏；连上先推主屏；手势直通")
    func identity() {
        let id = AskLinkRemote.identity
        #expect(id.injector.matches(executablePath: "/Applications/AskLink.app/Contents/MacOS/AskLink"))
        #expect(!id.injector.matches(executablePath: "/Applications/UURemote.app/Contents/Helpers/UURemoteServer"))
        #expect(id.screenDiscovery == .perConnection)
        #expect(id.opensOnMainScreen)
        #expect(ObjectIdentifier(id.normalizer) == ObjectIdentifier(DirectTouch.self))
        #expect(id.bundleIDs == [AskLinkRemote.bundleID])
    }
}
