import AppKit

let app = NSApplication.shared
let delegate = AppDelegate()

// Quick-test mode: set POMODORO_QUICK=1 env var for 10s default
if ProcessInfo.processInfo.environment["POMODORO_QUICK"] == "1" {
    delegate.quickTestMode = true
}

app.delegate = delegate
app.run()
