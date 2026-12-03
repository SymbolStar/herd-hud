import AppKit
import SwiftUI

/// A small settings window: pick (and preview) the completion sound and toggle
/// the squad completion alerts. Opened from the gear button in the HUD or the
/// menu-bar "设置…" item.
final class SettingsWindowController: NSWindowController {
    static let shared = SettingsWindowController()

    private var positionedOnce = false

    private init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 580, height: 480),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Agent HUD 设置"
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: SettingsView())
        window.center()
        super.init(window: window)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        guard let window else { return }
        // First open: center on the screen under the pointer. Afterwards keep the
        // position the user chose (unless the screen layout changed).
        let onScreen = NSScreen.screens.contains { screen in
            screen.visibleFrame.contains(window.frame)
        }
        if (!positionedOnce || !onScreen), let screen = PanelController.screenUnderPointer() ?? NSScreen.main {
            let visible = screen.visibleFrame
            let size = window.frame.size
            let x = max(visible.minX + 20, min(visible.midX - size.width / 2, visible.maxX - size.width - 20))
            let y = max(visible.minY + 20, min(visible.midY - size.height / 2, visible.maxY - size.height - 20))
            window.setFrameOrigin(NSPoint(x: x, y: y))
            positionedOnce = true
        }
        window.makeKeyAndOrderFront(nil)
    }
}

/// Which pane the settings window is showing. Sections grew past what one
/// scrolling column can present, so each lives behind a sidebar entry.
enum SettingsPane: String, CaseIterable, Identifiable {
    case appearance
    case display
    case notifications

    var id: String { rawValue }

    var title: String {
        switch self {
        case .appearance: return "外观"
        case .display: return "显示"
        case .notifications: return "通知"
        }
    }

    var symbol: String {
        switch self {
        case .appearance: return "textformat.size"
        case .display: return "list.bullet"
        case .notifications: return "bell"
        }
    }

    var subtitle: String {
        switch self {
        case .appearance: return "面板字号"
        case .display: return "面板列出哪些 agent"
        case .notifications: return "完成提醒与提示音"
        }
    }
}

struct SettingsView: View {
    @AppStorage(HUDSettings.Key.settingsPane) private var storedPane: String = SettingsPane.appearance.rawValue

    private var pane: SettingsPane { SettingsPane(rawValue: storedPane) ?? .appearance }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            VStack(alignment: .leading, spacing: 0) {
                header
                Divider()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        switch pane {
                        case .appearance: AppearancePane()
                        case .display: DisplayPane()
                        case .notifications: NotificationsPane()
                        }
                    }
                    .padding(22)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Divider()
                footer
            }
        }
        .frame(width: 580, height: 480)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("设置")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.top, 16)
                .padding(.bottom, 6)
            ForEach(SettingsPane.allCases) { item in
                SidebarRow(pane: item, selected: pane == item) { storedPane = item.rawValue }
            }
            Spacer()
        }
        .frame(width: 150)
        .background(Color.primary.opacity(0.03))
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(pane.title)
                .font(.system(size: 18, weight: .semibold))
            Text(pane.subtitle)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 22)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    private var footer: some View {
        HStack {
            Text("设置即时生效，无需重启")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer()
            Text(BuildInfo.summary)
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
    }
}

private struct SidebarRow: View {
    let pane: SettingsPane
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: pane.symbol)
                    .font(.system(size: 12))
                    .frame(width: 16)
                Text(pane.title)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                Spacer(minLength: 0)
            }
            .foregroundStyle(selected ? Color.accentColor : Color.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.14)
                                   : (hovering ? Color.primary.opacity(0.06) : Color.clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .onHover { hovering = $0 }
    }
}

// MARK: - Panes

private struct AppearancePane: View {
    @AppStorage(HUDSettings.Key.textScale) private var textScale: Double = HUDTextScale.defaultScale

    var body: some View {
        SettingsSection("面板字号") {
            HStack {
                Text("面板字号")
                    .font(.system(size: 13))
                Spacer()
                Text("\(Int((textScale * 100).rounded()))%")
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                Button("恢复默认") { textScale = HUDTextScale.defaultScale }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }
            Slider(value: $textScale, in: HUDTextScale.range, step: 0.05)
            HStack {
                Text("小")
                Spacer()
                Text("标准")
                Spacer()
                Text("大")
            }
            .font(.system(size: 10))
            .foregroundStyle(.secondary)
            Text("只调整面板内文字大小，面板宽高不变；可拖动面板边缘调整尺寸。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }
}

private struct DisplayPane: View {
    @AppStorage(HUDSettings.Key.recentLimit) private var recentLimit: Int = HUDSettings.RecentLimit.defaultValue

    private var resolved: Int { HUDSettings.RecentLimit.resolve(stored: recentLimit) }

    /// Slider works in Double; the stored setting stays an Int.
    private static let bounds: ClosedRange<Double> =
        Double(HUDSettings.RecentLimit.range.lowerBound)...Double(HUDSettings.RecentLimit.range.upperBound)

    private var binding: Binding<Double> {
        Binding(
            get: { Double(resolved) },
            set: { recentLimit = HUDSettings.RecentLimit.clamp(Int($0.rounded())) }
        )
    }

    var body: some View {
        SettingsSection("最近活跃") {
            HStack {
                Text("列出最近活跃的")
                    .font(.system(size: 13))
                Spacer()
                Text("\(resolved) 个")
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                Button("恢复默认") { recentLimit = HUDSettings.RecentLimit.defaultValue }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
            }
            Slider(value: binding, in: Self.bounds, step: 1)
            Text("面板默认只列这么多个最近活跃的 agent；底部的「全部」仍可展开其余。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }
}

private struct NotificationsPane: View {
    @State private var selected: NotificationSound = NotificationSound.selected
    @State private var alertsEnabled: Bool = NotificationSettings.enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            SettingsSection("完成提醒") {
                Toggle("编队 Agent 完成时提醒", isOn: $alertsEnabled)
                    .toggleStyle(.switch)
                    .onChange(of: alertsEnabled) { value in
                        NotificationSettings.enabled = value
                        HUDLog.write("settings: notifications=\(value)")
                    }
                Text("关闭后不再弹出完成浮窗；下面的提示音仍可点选试听。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 2)
            }

            SettingsSection("提示音") {
                Text("点选即试听一次。")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 2)
                ForEach(NotificationSound.allCases, id: \.rawValue) { sound in
                    SoundRow(sound: sound, selected: selected == sound) { select(sound) }
                }
            }
        }
        .onAppear {
            // The two settings are read, not bound, so refresh on each visit.
            selected = NotificationSound.selected
            alertsEnabled = NotificationSettings.enabled
        }
    }

    private func select(_ sound: NotificationSound) {
        selected = sound
        NotificationSound.selected = sound
        NotificationPresenter.shared.playSelectedSound()
        HUDLog.write("settings: sound=\(sound.rawValue)")
    }
}

private struct SettingsSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            content
        }
    }
}

private struct SoundRow: View {
    let sound: NotificationSound
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(selected ? Color.accentColor : Color.secondary)
                Text(sound.title)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                Image(systemName: "play.circle")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.12) : (hovering ? Color.primary.opacity(0.05) : Color.clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("选择并试听")
    }
}
