import SwiftUI
import AppKit

@main
struct PomodoroApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var timerManager: TimerManager
    private let menuBarManager: MenuBarManager

    init() {
        let tm = TimerManager()
        _timerManager = StateObject(wrappedValue: tm)
        menuBarManager = MenuBarManager(timerManager: tm)
    }

    var body: some Scene {
        WindowGroup {
            ContentView(timerManager: timerManager)
                .fixedSize()
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NotificationManager.shared.requestAuthorization()

        // Configure window appearance
        if let window = NSApplication.shared.windows.first {
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            window.title = "Pomodoro"
            window.center()
            window.isReleasedWhenClosed = false
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !hasVisibleWindows {
            sender.windows.first?.makeKeyAndOrderFront(nil)
        }
        return true
    }
}
