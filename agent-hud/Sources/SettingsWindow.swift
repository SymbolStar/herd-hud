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
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 620),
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

struct SettingsView: View {
    @AppStorage(HUDSettings.Key.textScale) private var textScale: Double = HUDTextScale.defaultScale
    @AppStorage(HUDSettings.Key.recentLimit) private var recentLimit: Int = HUDSettings.RecentLimit.defaultValue
    @State private var selected: NotificationSound = NotificationSound.selected
    @State private var alertsEnabled: Bool = NotificationSettings.enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("设置")
                    .font(.system(size: 20, weight: .semibold))
                Text("外观 · 显示 · 完成通知")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 14)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    section("外观") {
                        HStack {
                            Text("面板字号")
                                .font(.system(size: 13))
                            Spacer()
                            Text("\(Int((textScale * 100).rounded()))%")
                                .font(.system(size: 12, weight: .medium).monospacedDigit())
                                .foregroundStyle(.secondary)
                            Button("恢复默认") {
                                textScale = HUDTextScale.defaultScale
                            }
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

                    section("显示") {
                        HStack {
                            Text("列出最近活跃的")
                                .font(.system(size: 13))
                            Spacer()
                            Text("\(resolvedRecentLimit) 个")
                                .font(.system(size: 12, weight: .medium).monospacedDigit())
                                .foregroundStyle(.secondary)
                            Button("恢复默认") {
                                recentLimit = HUDSettings.RecentLimit.defaultValue
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color.accentColor)
                        }
                        Slider(value: recentLimitBinding, in: Self.recentLimitBounds, step: 1)
                        Text("面板默认只列这么多个最近活跃的 agent；底部的「全部」仍可展开其余。")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }

                    section("完成提示音") {
                        ForEach(NotificationSound.allCases, id: \.rawValue) { sound in
                            SoundRow(sound: sound, selected: selected == sound) {
                                select(sound)
                            }
                        }
                    }

                    section("通知") {
                        Toggle("编队 Agent 完成时提醒", isOn: $alertsEnabled)
                            .toggleStyle(.switch)
                            .onChange(of: alertsEnabled) { value in
                                NotificationSettings.enabled = value
                                HUDLog.write("settings: notifications=\(value)")
                            }
                        Text("关闭后不再弹出完成浮窗；上面的提示音仍可点选试听。")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .padding(.leading, 2)
                    }
                }
                .padding(22)
            }

            Divider()

            HStack {
                Text("切换提示音时会立即试听一次")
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
        .frame(width: 440, height: 620)
        .onAppear {
            selected = NotificationSound.selected
            alertsEnabled = NotificationSettings.enabled
        }
    }

    private var resolvedRecentLimit: Int {
        HUDSettings.RecentLimit.resolve(stored: recentLimit)
    }

    /// Slider works in Double; the stored setting stays an Int.
    private static let recentLimitBounds: ClosedRange<Double> =
        Double(HUDSettings.RecentLimit.range.lowerBound)...Double(HUDSettings.RecentLimit.range.upperBound)

    private var recentLimitBinding: Binding<Double> {
        Binding(
            get: { Double(resolvedRecentLimit) },
            set: { recentLimit = HUDSettings.RecentLimit.clamp(Int($0.rounded())) }
        )
    }

    private func select(_ sound: NotificationSound) {
        selected = sound
        NotificationSound.selected = sound
        NotificationPresenter.shared.playSelectedSound()
        HUDLog.write("settings: sound=\(sound.rawValue)")
    }

    @ViewBuilder
    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            content()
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
