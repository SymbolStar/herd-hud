import AppKit
import UserNotifications

/// User setting: notify when a Brain squad agent finishes executing.
enum NotificationSettings {
    static let enabledKey = "AgentHUD.notifyCompletions"

    static var enabled: Bool {
        get { UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: enabledKey) }
    }
}

/// Delivers macOS Notification Center banners plus a system sound when a squad
/// agent completes a turn.
///
/// Primary path: UNUserNotificationCenter (requires the one-time notification
/// permission). If notifications are denied or adding the request fails, we fall
/// back to `osascript display notification`, which still shows a banner and
/// plays the named system sound.
final class NotificationPresenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationPresenter()

    private let lock = NSLock()
    private var authorization: Bool?
    private let soundPath = "/System/Library/Sounds/Glass.aiff"

    func setup() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        center.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, error in
            self?.lock.lock()
            self?.authorization = granted
            self?.lock.unlock()
            HUDLog.write(
                "notifications: authorization granted=\(granted) " +
                "error=\(error?.localizedDescription ?? "none")"
            )
        }
        center.getNotificationSettings { settings in
            HUDLog.write(
                "notifications: settings status=\(settings.authorizationStatus.rawValue) " +
                "alert=\(settings.alertSetting.rawValue) sound=\(settings.soundSetting.rawValue)"
            )
        }
    }

    func test() {
        post(
            title: "✅ 测试通知",
            body: "Agent HUD：完成通知与声音正常 · \(SquadDefinition.name)"
        )
    }

    func notifyCompletion(agentName: String, role: String?) {
        guard NotificationSettings.enabled else {
            HUDLog.write("squad completion: \(agentName) finished (notification disabled)")
            return
        }
        let body = [SquadDefinition.name, role].compactMap { $0 }.joined(separator: " · ")
        post(title: "✅ \(agentName) 执行完成", body: body)
    }

    private func post(title: String, body: String) {
        let granted = authorization
        if granted == false {
            HUDLog.write("notifications: denied, using in-app toast for \(title)")
            ToastPresenter.shared.show(title: title, body: body)
            playSound()
            return
        }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = nil // sound is played below so it also works with banners muted
        let request = UNNotificationRequest(
            identifier: "agent-hud-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request) { [weak self] error in
            if let error {
                HUDLog.write("notifications: add failed: \(error.localizedDescription)")
                ToastPresenter.shared.show(title: title, body: body)
                self?.playSound()
                return
            }
            HUDLog.write("notifications: posted \(title)")
            self?.playSound()
        }
    }

    private func playSound() {
        if let sound = NSSound(contentsOfFile: soundPath, byReference: true) {
            sound.play()
        }
    }

    // Show banners even when the HUD happens to be the active app.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list])
    }
}
