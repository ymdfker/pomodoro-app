import UserNotifications
import AppKit

final class NotificationManager {
    static let shared = NotificationManager()
    private init() {}

    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            print("[Pomodoro] Notification auth granted=\(granted)")
        }
    }

    func fire(title: String, body: String) {
        DispatchQueue.main.async {
            // Primary: UNUserNotificationCenter (system banner)
            let content = UNMutableNotificationContent()
            content.title = title; content.body = body; content.sound = .default
            UNUserNotificationCenter.current().add(
                UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            ) { _ in }

            // Fallback: legacy NSUserNotification (always delivers on macOS)
            let n = NSUserNotification()
            n.title = title; n.informativeText = body
            n.soundName = NSUserNotificationDefaultSoundName
            NSUserNotificationCenter.default.deliver(n)
        }
    }

    func playEndSound() {
        if let s = NSSound(named: "Glass") {
            s.volume = 1.0
            s.play()
            // Repeat after 1.5s for emphasis
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                s.play()
            }
        } else {
            NSSound.beep()
        }
    }
}
