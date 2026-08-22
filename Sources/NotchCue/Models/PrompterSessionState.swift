import Foundation

/// Single source of truth for prompter launch / run lifecycle.
enum PrompterSessionState: Equatable {
    case idle
    case requestingPermissions
    case countingDown
    case running
    case failed(String)

    var canStart: Bool {
        if case .idle = self { return true }
        return false
    }

    var isBusy: Bool {
        switch self {
        case .requestingPermissions, .countingDown: return true
        default: return false
        }
    }

    var isRunning: Bool {
        if case .running = self { return true }
        return false
    }
}
