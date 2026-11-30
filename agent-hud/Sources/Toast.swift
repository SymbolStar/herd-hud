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

/// The cartoon magpie from the app icon, with a small completion badge.
struct MagpieLogoView: View {
    var size: CGFloat = 34
    var badge: Bool = true

    private static let image: NSImage? = {
        guard let url = Bundle.main.url(forResource: "AppIcon", withExtension: "png") else {
            return nil
        }
        return NSImage(contentsOf: url)
    }()

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let image = Self.image {
                    Image(nsImage: image)
                        .resizable()
                        .interpolation(.high)
                } else {
                    SquadLogoView(size: size)
                }
            }
            .frame(width: size, height: size)

            if badge {
                Circle()
                    .fill(Color(red: 0.19, green: 0.80, blue: 0.36))
                    .frame(width: size * 0.42, height: size * 0.42)
                    .overlay(
                        Image(systemName: "checkmark")
                            .font(.system(size: size * 0.21, weight: .bold))
                            .foregroundStyle(Color.white)
                    )
                    .overlay(Circle().stroke(Color.black.opacity(0.25), lineWidth: 0.8))
                    .offset(x: size * 0.06, y: size * 0.06)
            }
        }
        .frame(width: size, height: size)
    }
}

/// Same mark as the app icon: a four-node squad (lead + three sides) on the
/// HUD's indigo/blue gradient, with a green completion badge for alerts.
struct SquadLogoView: View {
    var size: CGFloat = 32

    private let gradient = LinearGradient(
        colors: [
            Color(red: 0.42, green: 0.36, blue: 0.905),
            Color(red: 0.184, green: 0.545, blue: 1.0),
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(gradient)
                .overlay(
                    GeometryReader { geometry in
                        let width = geometry.size.width
                        let height = geometry.size.height
                        let lead = CGPoint(x: width * 0.5, y: height * 0.33)
                        let nodes = [
                            CGPoint(x: width * 0.24, y: height * 0.68),
                            CGPoint(x: width * 0.50, y: height * 0.72),
                            CGPoint(x: width * 0.76, y: height * 0.68),
                        ]
                        ZStack {
                            Path { path in
                                for node in nodes {
                                    path.move(to: lead)
                                    path.addLine(to: node)
                                }
                            }
                            .stroke(
                                Color.white.opacity(0.92),
                                style: StrokeStyle(lineWidth: size * 0.055, lineCap: .round)
                            )
                            ForEach(Array(nodes.enumerated()), id: \.offset) { _, node in
                                Circle()
                                    .fill(Color.white.opacity(0.95))
                                    .frame(width: size * 0.095, height: size * 0.095)
                                    .position(node)
                            }
                            Circle()
                                .fill(Color.white)
                                .frame(width: size * 0.15, height: size * 0.15)
                                .position(lead)
                        }
                    }
                )

            Circle()
                .fill(Color(red: 0.19, green: 0.80, blue: 0.36))
                .frame(width: size * 0.46, height: size * 0.46)
                .overlay(
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.23, weight: .bold))
                        .foregroundStyle(Color.white)
                )
                .overlay(
                    Circle().stroke(Color.black.opacity(0.25), lineWidth: 0.8)
                )
                .offset(x: size * 0.11, y: size * 0.11)
        }
        .frame(width: size, height: size)
    }
}

private struct ToastView: View {
    let title: String
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            MagpieLogoView(size: 34)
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
