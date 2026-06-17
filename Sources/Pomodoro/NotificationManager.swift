import UserNotifications
import AppKit

final class NotificationManager {
    static let shared = NotificationManager()
    private init() {}

    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            print("[Pomodoro] Notification auth: granted=\(granted), error=\(error?.localizedDescription ?? "none")")
        }
    }

    func fire(title: String, body: String) {
        print("[Pomodoro] fire() called: \(title) — \(body)")

        // Primary: UNUserNotificationCenter
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error {
                print("[Pomodoro] UNNotification error: \(error.localizedDescription)")
            } else {
                print("[Pomodoro] UNNotification delivered OK")
            }
        }

        // Fallback: NSUserNotification (works on all macOS versions, no entitlements)
        let legacy = NSUserNotification()
        legacy.title = title
        legacy.informativeText = body
        legacy.soundName = NSUserNotificationDefaultSoundName
        NSUserNotificationCenter.default.deliver(legacy)
        print("[Pomodoro] Legacy notification delivered")
    }

    func playEndSound() {
        if let sound = NSSound(named: "Glass") {
            sound.play()
        } else {
            NSSound.beep()
        }
        print("[Pomodoro] Sound played")
    }
}
