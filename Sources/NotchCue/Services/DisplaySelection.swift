import AppKit
import Foundation

/// A display the prompter can open on. `id` is the Core Graphics display number
/// (stable enough across a session and survives sleep); `0` is reserved for the
/// "Automatic" sentinel that follows the active/main display.
struct DisplayOption: Identifiable, Equatable {
    let id: Int
    let name: String
}

/// Resolves a persisted display choice against the currently connected screens.
/// The pure `resolve` is unit-tested; `options(from:)` touches `NSScreen` and is
/// not.
enum DisplaySelection {
    static let automaticID = 0

    /// Returns the chosen display number when it is currently connected, or nil
    /// to mean "fall back to the main/active display". `automaticID` always maps
    /// to nil, and an unplugged display does too so the prompter is never
    /// stranded on a screen that no longer exists.
    static func resolve(selected: Int, available: [DisplayOption]) -> Int? {
        guard selected != automaticID else { return nil }
        return available.contains(where: { $0.id == selected }) ? selected : nil
    }

    /// The pickable display options for the given screens. Screens whose Core
    /// Graphics number can't be read are skipped — we can't reliably target them.
    static func options(from screens: [NSScreen]) -> [DisplayOption] {
        screens.compactMap { screen in
            guard let number = displayNumber(for: screen) else { return nil }
            return DisplayOption(id: number, name: screen.localizedName)
        }
    }

    /// The matching `NSScreen` for a persisted selection, or `NSScreen.main`
    /// when the selection is automatic or unavailable.
    static func screen(for selected: Int, in screens: [NSScreen]) -> NSScreen? {
        guard let resolved = resolve(selected: selected, available: options(from: screens)) else {
            return NSScreen.main
        }
        return screens.first { displayNumber(for: $0) == resolved } ?? NSScreen.main
    }

    static func displayNumber(for screen: NSScreen) -> Int? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        guard let value = screen.deviceDescription[key] as? NSNumber else { return nil }
        return value.intValue
    }
}
