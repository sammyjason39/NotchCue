import Foundation

/// Lightweight, opt-in developer diagnostics for the Speech Sync path.
///
/// Enabled by launching with the environment variable `NOTCHCUE_DEBUG=1`.
/// All logging is behavior-neutral: when disabled, `log` does nothing and the
/// argument closure is never evaluated.
enum NotchCueDebug {
    static let isEnabled: Bool = {
        ProcessInfo.processInfo.environment["NOTCHCUE_DEBUG"] == "1"
    }()

    static func log(_ message: @autoclosure () -> String) {
        guard isEnabled else { return }
        FileHandle.standardError.write(Data(("[NotchCue] " + message() + "\n").utf8))
    }
}
