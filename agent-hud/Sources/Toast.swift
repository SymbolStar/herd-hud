import AppKit
import SwiftUI

/// In-app notification banner used when macOS Notification Center refuses this
/// (ad-hoc signed) build. A floating panel at the top-right corner of the screen
/// of the mouse, auto-dismissing after a few seconds.
final class ToastPresenter {
    static let shared = ToastPresenter()

    private var panel: NSPanel?
    private var dismissWork: DispatchWorkItem?

    func show(title: String, body: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.dismissWork?.cancel()
            self.panel?.orderOut(nil)

            let content = ToastView(title: title, message: body).frame(width: 340)
            let hosting = NSHostingView(rootView: content)
            hosting.layoutSubtreeIfNeeded()
            let size = NSSize(width: 340, height: max(64, hosting.fittingSize.height))

            let screen = PanelController.screenUnderPointer() ?? NSScreen.main
            let panel = NSPanel(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isFloatingPanel = true
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.backgroundColor = .clear
            panel.isOpaque = false
            panel.hasShadow = true
            panel.hidesOnDeactivate = false
            panel.appearance = NSAppearance(named: .darkAqua)
            panel.animationBehavior = .none
            panel.contentView = hosting

            if let visible = screen?.visibleFrame {
                panel.setFrameOrigin(
                    NSPoint(
                        x: visible.maxX - size.width - 20,
                        y: visible.maxY - size.height - 20
                    )
                )
            }
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.18
                panel.animator().alphaValue = 1
            }
            self.panel = panel

            let dismiss = DispatchWorkItem { [weak self, weak panel] in
                guard let panel else { return }
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.30
                    panel.animator().alphaValue = 0
                } completionHandler: {
                    panel.orderOut(nil)
                    self?.panel = nil
                }
            }
            self.dismissWork = dismiss
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0, execute: dismiss)
            HUDLog.write("toast: shown \(title)")
        }
    }
}

private struct ToastView: View {
    let title: String
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Color(red: 0.30, green: 0.86, blue: 0.55))
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.94))
                Text(message)
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.62))
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            VisualEffectView()
                .overlay(Color.black.opacity(0.22))
        )
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
        )
        .environment(\.colorScheme, .dark)
    }
}
