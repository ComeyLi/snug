// 连连控的适配器：每拍合成一份观测：浮窗（同步查）、推流（日志子进程）；在场时再看一眼在线的屏，推算这次连接选不到哪几块
import Foundation
import RemoteAskLink
import SnugCore
import SnugSystem

@MainActor
package final class AskLinkRemoteAdapter: RemoteAdapter {
    package static let identity = AskLinkRemote.identity
    private let captureLog = CaptureLogWatcher(remote: AskLinkRemote.identity.logName, source: AskLinkRemote.capture, currentProcess: AskLinkHost.pid)

    package init() {}

    package func start() { captureLog.start() }
    package func stop() { captureLog.stop() }

    package func sample(wallClock: Date) -> RemoteObservation {
        let signals = AskLinkSignals(overlayVisible: AskLinkHost.overlayVisible(), capture: captureLog.sample(at: wallClock))
        return signals.observation(online: signals.isPresent ? Screens.online().map(Set.init) : nil)
    }
}
