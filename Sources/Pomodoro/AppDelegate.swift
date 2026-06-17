import AppKit
import UserNotifications

final class AppDelegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
    private var window: NSWindow!
    private let timerManager = TimerManager()
    private var menuBarManager: MenuBarManager!

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Set up notification delegate BEFORE requesting auth
        UNUserNotificationCenter.current().delegate = self
        NotificationManager.shared.requestAuthorization()

        let contentView = ContentView(timerManager: timerManager)

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 370),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "Pomodoro"
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.center()

        // Visual effect background (frosted glass)
        let effectView = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: 360, height: 370))
        effectView.material = .underWindowBackground
        effectView.blendingMode = .behindWindow
        effectView.state = .active
        effectView.autoresizingMask = [.width, .height]
        contentView.addSubview(effectView, positioned: .below, relativeTo: nil)

        window.contentView = contentView
        window.makeKeyAndOrderFront(nil)

        // Menu bar status item
        menuBarManager = MenuBarManager(timerManager: timerManager)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows { window?.makeKeyAndOrderFront(nil) }
        return true
    }

    // MARK: - UNUserNotificationCenterDelegate

    // Show notifications even when app is in foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
