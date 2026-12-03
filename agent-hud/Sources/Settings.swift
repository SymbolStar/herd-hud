import Foundation

// MARK: - Settings registry
//
// One place that declares every persisted preference: its key, default, and
// validation. Views bind with `@AppStorage(HUDSettings.Key.x)` so SwiftUI keeps
// them live, and the pure helpers here are covered by `Tests/main.swift`.
//
// Keys are the ones already in use, so existing installs keep their settings.

enum HUDSettings {
    /// Every `UserDefaults` key the app owns. Kept together so a new setting
    /// cannot silently collide with an existing one.
    enum Key {
        // Panel geometry and layout
        static let layout = "AgentHUD.layout"
        static let collapsed = "AgentHUD.collapsed"
        static let sideSize = "AgentHUD.sideSize.v1"
        /// Per-layout dragged origin; see `originSuffix(for:)`.
        static let originPrefix = "AgentHUD.origin.v2."

        // Appearance
        static let textScale = "AgentHUD.textScale"
        /// Which settings pane was open last; the window is a singleton, so
        /// persisting this keeps it consistent across restarts too.
        static let settingsPane = "AgentHUD.settingsPane"

        // What the panel lists
        static let recentLimit = "AgentHUD.recentLimit"
        static let collapsedWorkspaces = "AgentHUD.collapsedWorkspaces"
        static let squadCollapsed = "AgentHUD.squadCollapsed"

        // Notifications
        static let notifyCompletions = "AgentHUD.notifyCompletions"
        static let notificationSound = "AgentHUD.notificationSound"

        // Internal state, not user-facing settings
        static let activity = "AgentHUD.activity.v1"
    }

    static func originKey(for layout: HUDLayout) -> String {
        Key.originPrefix + layout.rawValue
    }

    // MARK: recent limit

    /// How many of the most recently active agents the panel lists before the
    /// user asks for everything.
    enum RecentLimit {
        static let range: ClosedRange<Int> = 3...50
        static let defaultValue = 10

        static func clamp(_ value: Int) -> Int {
            min(max(value, range.lowerBound), range.upperBound)
        }

        /// `UserDefaults.integer(forKey:)` returns 0 for an unset key, which is
        /// not a usable limit; treat anything out of range as "use the default".
        static func resolve(stored: Int) -> Int {
            stored <= 0 ? defaultValue : clamp(stored)
        }
    }

    // MARK: panel size

    /// Bounds for the draggable side column, shared by the window controller
    /// and any settings UI so the two cannot disagree.
    enum SideSize {
        static let widthRange: ClosedRange<Double> = 140...520
        static let minHeight: Double = 200

        static func clampWidth(_ value: Double) -> Double {
            min(max(value, widthRange.lowerBound), widthRange.upperBound)
        }

        static func clampHeight(_ value: Double, limit: Double) -> Double {
            min(max(value, minHeight), max(minHeight, limit))
        }
    }
}
