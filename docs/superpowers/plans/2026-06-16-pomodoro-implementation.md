# macOS 番茄钟 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a native macOS Pomodoro timer with SwiftUI, frosted glass UI, menu bar progress indicator, system notifications, and DMG distribution.

**Architecture:** SPM executable project → SwiftUI views with AppKit bridge → xcodebuild produces .app → create-dmg generates distributable DMG.

**Tech Stack:** Swift 5.8, SwiftUI, AppKit, UserNotifications, NSSound, Core Graphics (icon), create-dmg

---

### Task 1: Project Scaffolding

**Files:**
- Create: `Sources/Pomodoro/.gitkeep`
- Create: `Package.swift`
- Create: `Resources/Info.plist`
- Create: `Makefile`

- [ ] **Step 1: Create directory structure**

```bash
mkdir -p /Users/huanggang/pomodoro-app/Sources/Pomodoro
mkdir -p /Users/huanggang/pomodoro-app/Resources
```

- [ ] **Step 2: Write Package.swift**

```swift
// swift-tools-version: 5.8
import PackageDescription

let package = Package(
    name: "Pomodoro",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Pomodoro",
            path: "Sources/Pomodoro",
            resources: []
        ),
    ]
)
```

- [ ] **Step 3: Write Resources/Info.plist**

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>Pomodoro</string>
    <key>CFBundleIdentifier</key>
    <string>com.pomodoro.app</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Pomodoro</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>LSUIElement</key>
    <false/>
</dict>
</plist>
```

- [ ] **Step 4: Write Makefile skeleton**

```makefile
APP_NAME := Pomodoro
BUILD_DIR := .build
APP_BUNDLE := $(BUILD_DIR)/$(APP_NAME).app
DMG_NAME := $(APP_NAME)-1.0.dmg

.PHONY: build run clean dmg

build:
	swift build -c release
	bash scripts/build-app.sh

run:
	swift build -c release
	bash scripts/build-app.sh
	open $(APP_BUNDLE)

dmg:
	bash scripts/create-dmg.sh
```

- [ ] **Step 5: Create scripts directory and verify build**

```bash
mkdir -p /Users/huanggang/pomodoro-app/scripts
cd /Users/huanggang/pomodoro-app && swift package describe
```

- [ ] **Step 6: Commit**

```bash
cd /Users/huanggang/pomodoro-app && git init && git add -A && git commit -m "chore: scaffold SPM project for macOS Pomodoro app"
```

---

### Task 2: TimerManager (Core Logic)

**Files:**
- Create: `Sources/Pomodoro/TimerManager.swift`

- [ ] **Step 1: Write TimerManager.swift**

```swift
import SwiftUI
import Combine

enum PomodoroMode: Equatable {
    case focus
    case `break`
    case custom

    var defaultMinutes: Int {
        switch self {
        case .focus: return 25
        case .break: return 5
        case .custom: return 25
        }
    }

    var label: String {
        switch self {
        case .focus: return "专注"
        case .break: return "休息"
        case .custom: return "自定义"
        }
    }

    var color: Color {
        switch self {
        case .focus: return Color(red: 1.0, green: 0.42, blue: 0.42)
        case .break: return Color(red: 0.32, green: 0.81, blue: 0.41)
        case .custom: return Color(red: 0.30, green: 0.67, blue: 0.97)
        }
    }

    var nsColor: NSColor {
        switch self {
        case .focus: return NSColor(red: 1.0, green: 0.42, blue: 0.42, alpha: 1.0)
        case .break: return NSColor(red: 0.32, green: 0.81, blue: 0.41, alpha: 1.0)
        case .custom: return NSColor(red: 0.30, green: 0.67, blue: 0.97, alpha: 1.0)
        }
    }
}

final class TimerManager: ObservableObject {
    @Published var mode: PomodoroMode = .focus
    @Published var remainingSeconds: Int = 25 * 60
    @Published var totalSeconds: Int = 25 * 60
    @Published var isRunning: Bool = false
    @Published var isFinished: Bool = false

    private var cancellable: AnyCancellable?

    var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return Double(remainingSeconds) / Double(totalSeconds)
    }

    var remainingMinutes: Int {
        Int(ceil(Double(remainingSeconds) / 60.0))
    }

    var displayTime: String {
        let minutes = remainingSeconds / 60
        let seconds = remainingSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    var statusBarText: String {
        "\(remainingMinutes)min"
    }

    func start() {
        isRunning = true
        isFinished = false
        cancellable = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.tick()
            }
    }

    func pause() {
        isRunning = false
        cancellable?.cancel()
        cancellable = nil
    }

    func reset() {
        pause()
        setDuration(minutes: mode.defaultMinutes)
        isFinished = false
    }

    func setDuration(minutes: Int) {
        totalSeconds = minutes * 60
        remainingSeconds = totalSeconds
        isFinished = false
    }

    func setMode(_ newMode: PomodoroMode) {
        mode = newMode
        if !isRunning {
            setDuration(minutes: newMode.defaultMinutes)
        }
    }

    private func tick() {
        guard remainingSeconds > 0 else {
            finish()
            return
        }
        remainingSeconds -= 1
    }

    private func finish() {
        isRunning = false
        isFinished = true
        cancellable?.cancel()
        cancellable = nil
        remainingSeconds = 0
    }
}
```

- [ ] **Step 2: Commit**

```bash
cd /Users/huanggang/pomodoro-app && git add -A && git commit -m "feat: add TimerManager with mode, countdown, and progress"
```

---

### Task 3: ArcProgressView

**Files:**
- Create: `Sources/Pomodoro/ArcProgressView.swift`

- [ ] **Step 1: Write ArcProgressView.swift**

```swift
import SwiftUI

struct ArcProgressView: View {
    let progress: Double
    let color: Color
    let displayTime: String

    private let arcWidth: CGFloat = 10
    private let diameter: CGFloat = 200

    var body: some View {
        ZStack {
            // Background arc (full semicircle)
            ArcShape(startAngle: .degrees(180), endAngle: .degrees(0))
                .stroke(color.opacity(0.15), style: StrokeStyle(lineWidth: arcWidth, lineCap: .round))

            // Progress arc
            ArcShape(startAngle: .degrees(180), endAngle: .degrees(180 * (1 - progress)))
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [color.opacity(0.7), color]),
                        center: .center,
                        startAngle: .degrees(180),
                        endAngle: .degrees(0)
                    ),
                    style: StrokeStyle(lineWidth: arcWidth, lineCap: .round)
                )
                .animation(.linear(duration: 0.3), value: progress)

            // Time display
            VStack(spacing: 4) {
                Text(displayTime)
                    .font(.system(size: 48, weight: .light, design: .monospaced))
                    .foregroundColor(.primary)
            }
        }
        .frame(width: diameter + arcWidth, height: (diameter / 2) + arcWidth)
    }
}

struct ArcShape: Shape {
    let startAngle: Angle
    let endAngle: Angle

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.maxY - 10)
        let radius = min(rect.width / 2, rect.height) - 5
        path.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        return path
    }
}
```

- [ ] **Step 2: Commit**

```bash
cd /Users/huanggang/pomodoro-app && git add -A && git commit -m "feat: add ArcProgressView with animated semicircular progress"
```

---

### Task 4: LinearProgressBar + ModePicker + PresetButtons + ControlButtons

**Files:**
- Create: `Sources/Pomodoro/LinearProgressBar.swift`
- Create: `Sources/Pomodoro/ModePicker.swift`
- Create: `Sources/Pomodoro/PresetButtons.swift`
- Create: `Sources/Pomodoro/ControlButtons.swift`

- [ ] **Step 1: Write LinearProgressBar.swift**

```swift
import SwiftUI

struct LinearProgressBar: View {
    let progress: Double
    let color: Color

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(color.opacity(0.15))
                    .frame(height: 6)

                Capsule()
                    .fill(color)
                    .frame(width: max(6, geometry.size.width * progress), height: 6)
                    .animation(.linear(duration: 0.3), value: progress)
            }
        }
        .frame(height: 6)
        .padding(.horizontal, 40)
    }
}
```

- [ ] **Step 2: Write ModePicker.swift**

```swift
import SwiftUI

struct ModePicker: View {
    @Binding var mode: PomodoroMode

    var body: some View {
        Picker("模式", selection: $mode) {
            Text("专注").tag(PomodoroMode.focus)
            Text("休息").tag(PomodoroMode.break)
            Text("自定义").tag(PomodoroMode.custom)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .padding(.horizontal, 24)
    }
}
```

- [ ] **Step 3: Write PresetButtons.swift**

```swift
import SwiftUI

struct PresetButtons: View {
    @Binding var totalSeconds: Int
    @Binding var remainingSeconds: Int
    @Binding var isRunning: Bool
    @Binding var isFinished: Bool
    @ObservedObject var timerManager: TimerManager

    @State private var showCustomSheet = false

    private let presets: [(label: String, minutes: Int)] = [
        ("15m", 15), ("25m", 25), ("45m", 45), ("60m", 60)
    ]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(presets, id: \.minutes) { preset in
                Button(preset.label) {
                    selectPreset(minutes: preset.minutes)
                }
                .buttonStyle(PresetButtonStyle(
                    isSelected: totalSeconds == preset.minutes * 60 && !isRunning && !isFinished
                ))
            }

            Button(action: { showCustomSheet = true }) {
                Image(systemName: "gearshape")
                    .font(.system(size: 13, weight: .medium))
            }
            .buttonStyle(PresetButtonStyle(isSelected: showCustomSheet))
        }
        .padding(.horizontal, 24)
        .sheet(isPresented: $showCustomSheet) {
            CustomDurationSheet(
                timerManager: timerManager,
                isPresented: $showCustomSheet
            )
        }
    }

    private func selectPreset(minutes: Int) {
        guard !isRunning else { return }
        timerManager.pause()
        timerManager.setDuration(minutes: minutes)
    }
}

struct PresetButtonStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
            .foregroundColor(isSelected ? .white : .primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(isSelected ? Color.accentColor : Color.primary.opacity(0.08))
            )
            .scaleEffect(configuration.isPressed ? 0.95 : 1.0)
    }
}

struct CustomDurationSheet: View {
    @ObservedObject var timerManager: TimerManager
    @Binding var isPresented: Bool

    @State private var hours: Int = 0
    @State private var minutes: Int = 25

    var body: some View {
        VStack(spacing: 20) {
            Text("自定义时长")
                .font(.headline)
                .padding(.top, 24)

            HStack(spacing: 16) {
                VStack {
                    Text("小时")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Stepper("", value: $hours, in: 0...2)
                        .labelsHidden()
                    Text("\(hours)")
                        .font(.title2)
                        .fontWeight(.medium)
                        .frame(width: 50)
                }

                VStack {
                    Text("分钟")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Stepper("", value: $minutes, in: 0...59, step: 5)
                        .labelsHidden()
                    Text("\(minutes)")
                        .font(.title2)
                        .fontWeight(.medium)
                        .frame(width: 50)
                }
            }
            .padding(.horizontal, 40)

            let totalMinutes = hours * 60 + minutes
            Text("共 \(totalMinutes) 分钟")
                .foregroundColor(.secondary)

            HStack(spacing: 16) {
                Button("取消") { isPresented = false }
                    .keyboardShortcut(.cancelAction)

                Button("设置") {
                    let duration = max(1, totalMinutes)
                    timerManager.setDuration(minutes: duration)
                    isPresented = false
                }
                .keyboardShortcut(.defaultAction)
                .disabled(totalMinutes < 1)
            }
            .padding(.bottom, 24)
        }
        .frame(width: 300)
    }
}
```

- [ ] **Step 4: Write ControlButtons.swift**

```swift
import SwiftUI

struct ControlButtons: View {
    @ObservedObject var timerManager: TimerManager

    var body: some View {
        HStack(spacing: 20) {
            // Start / Pause
            Button(action: {
                timerManager.isRunning ? timerManager.pause() : timerManager.start()
            }) {
                HStack(spacing: 6) {
                    Image(systemName: timerManager.isRunning ? "pause.fill" : "play.fill")
                    Text(timerManager.isRunning ? "暂停" : "开始")
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 130, height: 38)
                .background(
                    Capsule()
                        .fill(timerManager.mode.color)
                )
            }
            .buttonStyle(.plain)

            // Reset
            Button(action: { timerManager.reset() }) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.counterclockwise")
                    Text("重置")
                }
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.secondary)
                .frame(width: 100, height: 32)
                .background(
                    Capsule()
                        .stroke(Color.secondary.opacity(0.3), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .disabled(timerManager.remainingSeconds == timerManager.totalSeconds && !timerManager.isRunning)
        }
    }
}
```

- [ ] **Step 5: Commit**

```bash
cd /Users/huanggang/pomodoro-app && git add -A && git commit -m "feat: add UI components - progress bar, mode picker, presets, controls"
```

---

### Task 5: ContentView Assembly

**Files:**
- Create: `Sources/Pomodoro/ContentView.swift`
- Create: `Sources/Pomodoro/VisualEffectView.swift`

- [ ] **Step 1: Write VisualEffectView.swift**

```swift
import SwiftUI

struct VisualEffectView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
```

- [ ] **Step 2: Write ContentView.swift**

```swift
import SwiftUI

struct ContentView: View {
    @ObservedObject var timerManager: TimerManager

    var body: some View {
        VStack(spacing: 16) {
            ModePicker(mode: $timerManager.mode)
                .onChange(of: timerManager.mode) { newMode in
                    timerManager.setMode(newMode)
                }
                .padding(.top, 12)

            ArcProgressView(
                progress: timerManager.progress,
                color: timerManager.mode.color,
                displayTime: timerManager.displayTime
            )
            .padding(.vertical, 4)

            LinearProgressBar(
                progress: timerManager.progress,
                color: timerManager.mode.color
            )

            PresetButtons(
                totalSeconds: $timerManager.totalSeconds,
                remainingSeconds: $timerManager.remainingSeconds,
                isRunning: $timerManager.isRunning,
                isFinished: $timerManager.isFinished,
                timerManager: timerManager
            )

            Spacer().frame(height: 4)

            ControlButtons(timerManager: timerManager)

            Spacer().frame(height: 8)
        }
        .frame(width: 360, height: 400)
        .background(VisualEffectView())
    }
}
```

- [ ] **Step 3: Commit**

```bash
cd /Users/huanggang/pomodoro-app && git add -A && git commit -m "feat: assemble ContentView with frosted glass background"
```

---

### Task 6: NotificationManager

**Files:**
- Create: `Sources/Pomodoro/NotificationManager.swift`

- [ ] **Step 1: Write NotificationManager.swift**

```swift
import UserNotifications
import AppKit

final class NotificationManager {
    static let shared = NotificationManager()

    private init() {}

    func requestAuthorization() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error = error {
                print("Notification auth error: \(error)")
            }
        }
    }

    func fire(title: String, body: String) {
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
                print("Notification delivery error: \(error)")
            }
        }
    }

    func playEndSound() {
        // macOS system timer completion sound
        if let sound = NSSound(named: "Glass") {
            sound.play()
        } else {
            NSSound.beep()
        }
    }
}
```

- [ ] **Step 2: Commit**

```bash
cd /Users/huanggang/pomodoro-app && git add -A && git commit -m "feat: add notification manager with system sound"
```

---

### Task 7: MenuBarManager (NSStatusItem)

**Files:**
- Create: `Sources/Pomodoro/MenuBarManager.swift`

- [ ] **Step 1: Write MenuBarManager.swift**

```swift
import SwiftUI
import AppKit

final class MenuBarManager: ObservableObject {
    private var statusItem: NSStatusItem!
    private var progressLayer: CALayer!
    private var trackLayer: CALayer!
    private var timeLabel: NSTextField!
    private var containerView: NSView!

    private var timerManager: TimerManager
    private var cancellables = Set<AnyCancellable>()

    init(timerManager: TimerManager) {
        self.timerManager = timerManager
        setupStatusItem()
        observeTimer()
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: 130)
        statusItem.autosaveName = "PomodoroMenuBar"

        let height = NSStatusBar.system.thickness
        containerView = NSView(frame: NSRect(x: 0, y: 0, width: 126, height: height))
        containerView.wantsLayer = true

        // Track (background)
        trackLayer = CALayer()
        trackLayer.frame = NSRect(x: 2, y: (height - 18) / 2, width: 90, height: 18)
        trackLayer.cornerRadius = 4
        trackLayer.backgroundColor = NSColor.tertiaryLabelColor.withAlphaComponent(0.2).cgColor
        containerView.layer?.addSublayer(trackLayer)

        // Progress (color fill, depletes right-to-left)
        progressLayer = CALayer()
        progressLayer.frame = trackLayer.bounds
        progressLayer.cornerRadius = 4
        progressLayer.backgroundColor = timerManager.mode.nsColor.cgColor
        progressLayer.anchorPoint = CGPoint(x: 0, y: 0.5)
        progressLayer.position = CGPoint(x: trackLayer.frame.minX, y: trackLayer.frame.midY)
        containerView.layer?.addSublayer(progressLayer)

        // Time label centered on top of bar
        timeLabel = NSTextField(labelWithString: timerManager.statusBarText)
        timeLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        timeLabel.alignment = .center
        timeLabel.textColor = .labelColor
        timeLabel.backgroundColor = .clear
        timeLabel.isBezeled = false
        timeLabel.sizeToFit()
        let labelWidth: CGFloat = 50
        timeLabel.frame = NSRect(
            x: trackLayer.frame.midX - labelWidth / 2,
            y: trackLayer.frame.midY - timeLabel.frame.height / 2,
            width: labelWidth,
            height: timeLabel.frame.height
        )
        containerView.addSubview(timeLabel)

        // Click gesture to toggle window
        let clickGesture = NSClickGestureRecognizer(target: self, action: #selector(statusItemClicked))
        containerView.addGestureRecognizer(clickGesture)

        statusItem.button?.addSubview(containerView)
        statusItem.button?.frame = containerView.frame
    }

    private func observeTimer() {
        timerManager.$remainingSeconds
            .combineLatest(timerManager.$totalSeconds, timerManager.$mode)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] remaining, total, mode in
                self?.updateProgress(remaining: remaining, total: total, mode: mode)
            }
            .store(in: &cancellables)
    }

    private func updateProgress(remaining: Int, total: Int, mode: PomodoroMode) {
        let fraction = total > 0 ? CGFloat(remaining) / CGFloat(total) : 0
        let fullWidth = trackLayer.bounds.width

        // Deplete right-to-left: progress bar shrinks from right side
        progressLayer.bounds = CGRect(
            x: 0, y: 0,
            width: fullWidth * fraction,
            height: trackLayer.bounds.height
        )
        progressLayer.backgroundColor = mode.nsColor.cgColor
        timeLabel.stringValue = timerManager.statusBarText
    }

    @objc private func statusItemClicked() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.title.contains("Pomodoro") || $0.isVisible }) {
            window.makeKeyAndOrderFront(nil)
        } else if let window = NSApp.windows.first {
            window.makeKeyAndOrderFront(nil)
        }
    }

    func cleanup() {
        NSStatusBar.system.removeStatusItem(statusItem)
    }
}
```

- [ ] **Step 2: Commit**

```bash
cd /Users/huanggang/pomodoro-app && git add -A && git commit -m "feat: add menu bar progress indicator with click-to-show"
```

---

### Task 8: App Entry Point (Wire Everything)

**Files:**
- Create: `Sources/Pomodoro/PomodoroApp.swift`

- [ ] **Step 1: Write PomodoroApp.swift (when TimerManager finishes, fire notification)**

First, update TimerManager.swift to use NotificationManager:

Read TimerManager.swift, then edit the `finish()` method:

```swift
// In TimerManager.swift, update the finish() method:
private func finish() {
    isRunning = false
    isFinished = true
    cancellable?.cancel()
    cancellable = nil
    remainingSeconds = 0
    DispatchQueue.main.async {
        NotificationManager.shared.playEndSound()
        NotificationManager.shared.fire(
            title: "🍅 番茄钟完成!",
            body: "\(self.mode.label)了 \(self.totalSeconds / 60) 分钟"
        )
    }
}
```

- [ ] **Step 2: Write PomodoroApp.swift**

```swift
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
```

- [ ] **Step 3: Update TimerManager to add NotificationManager import**

The TimerManager already imports SwiftUI. We need to import the notification handling. The `finish()` method already calls `NotificationManager.shared`. No additional import needed since it's in the same module.

- [ ] **Step 4: Commit**

```bash
cd /Users/huanggang/pomodoro-app && git add -A && git commit -m "feat: wire app entry point with window config and notifications"
```

---

### Task 9: App Icon Generation

**Files:**
- Create: `scripts/generate-icon.swift`

- [ ] **Step 1: Write icon generation script**

```swift
#!/usr/bin/env swift
import AppKit
import CoreGraphics

let sizes: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png"),
]

func drawTomatoIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    let ctx = NSGraphicsContext.current!.cgContext
    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let scale = size / 512.0

    // Rounded rect background (squircle - macOS style)
    let bgPath = CGPath(roundedRect: rect.insetBy(dx: size * 0.06, dy: size * 0.06),
                         cornerWidth: size * 0.22, cornerHeight: size * 0.22, transform: nil)
    ctx.addPath(bgPath)
    ctx.clip()

    // Red gradient fill
    let gradientColors = [
        CGColor(red: 0.93, green: 0.33, blue: 0.23, alpha: 1.0),
        CGColor(red: 0.85, green: 0.22, blue: 0.15, alpha: 1.0),
        CGColor(red: 0.75, green: 0.15, blue: 0.10, alpha: 1.0),
    ]
    let locations: [CGFloat] = [0.0, 0.5, 1.0]
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: gradientColors as CFArray,
                               locations: locations)!
    ctx.drawLinearGradient(gradient,
                            start: CGPoint(x: rect.midX, y: rect.minY),
                            end: CGPoint(x: rect.midX, y: rect.maxY),
                            options: [])

    // Highlight sheen
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.15))
    let sheenPath = CGPath(ellipseIn: CGRect(x: rect.width * 0.2,
                                              y: rect.height * 0.65,
                                              width: rect.width * 0.45,
                                              height: rect.height * 0.3),
                           transform: nil)
    ctx.addPath(sheenPath)
    ctx.fillPath()

    // Green leaf
    ctx.setFillColor(CGColor(red: 0.30, green: 0.78, blue: 0.35, alpha: 1.0))
    let leafPath = CGMutablePath()
    let leafCenterX = rect.midX
    let leafBottomY = rect.height * 0.88
    leafPath.move(to: CGPoint(x: leafCenterX, y: leafBottomY))
    leafPath.addCurve(to: CGPoint(x: leafCenterX - 25 * scale, y: rect.height * 0.72),
                       control1: CGPoint(x: leafCenterX - 10 * scale, y: leafBottomY - 20 * scale),
                       control2: CGPoint(x: leafCenterX - 20 * scale, y: rect.height * 0.78))
    leafPath.addCurve(to: CGPoint(x: leafCenterX, y: leafBottomY),
                       control1: CGPoint(x: leafCenterX - 30 * scale, y: rect.height * 0.66),
                       control2: CGPoint(x: leafCenterX - 5 * scale, y: leafBottomY - 40 * scale))
    ctx.addPath(leafPath)
    ctx.fillPath()

    // Small leaf
    let smallLeafPath = CGMutablePath()
    smallLeafPath.move(to: CGPoint(x: leafCenterX, y: leafBottomY))
    smallLeafPath.addCurve(to: CGPoint(x: leafCenterX + 22 * scale, y: rect.height * 0.75),
                            control1: CGPoint(x: leafCenterX + 8 * scale, y: leafBottomY - 15 * scale),
                            control2: CGPoint(x: leafCenterX + 18 * scale, y: rect.height * 0.80))
    smallLeafPath.addCurve(to: CGPoint(x: leafCenterX, y: leafBottomY),
                            control1: CGPoint(x: leafCenterX + 28 * scale, y: rect.height * 0.70),
                            control2: CGPoint(x: leafCenterX + 4 * scale, y: leafBottomY - 35 * scale))
    ctx.addPath(smallLeafPath)
    ctx.fillPath()

    // Dark leaf center line
    ctx.setStrokeColor(CGColor(red: 0.25, green: 0.65, blue: 0.30, alpha: 0.6))
    ctx.setLineWidth(1.5 * scale)
    ctx.move(to: CGPoint(x: leafCenterX, y: leafBottomY))
    ctx.addLine(to: CGPoint(x: leafCenterX, y: rect.height * 0.70))
    ctx.strokePath()

    image.unlockFocus()
    return image
}

func exportIcon() {
    let outputDir = "/Users/huanggang/pomodoro-app/Resources/icon.iconset"
    try? FileManager.default.createDirectory(atPath: outputDir,
                                              withIntermediateDirectories: true)

    for (size, name) in sizes {
        let image = drawTomatoIcon(size: CGFloat(size))
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let pngData = bitmap.representation(using: .png, properties: [:]) else {
            print("Failed to generate \(name)")
            continue
        }
        let path = "\(outputDir)/\(name)"
        try! pngData.write(to: URL(fileURLWithPath: path))
        print("Created \(path)")
    }

    // Create .icns
    let icnsPath = "/Users/huanggang/pomodoro-app/Resources/Pomodoro.icns"
    let task = Process()
    task.launchPath = "/usr/bin/iconutil"
    task.arguments = ["-c", "icns", outputDir, "-o", icnsPath]
    task.launch()
    task.waitUntilExit()
    print("Created \(icnsPath)")

    // Clean up iconset
    try? FileManager.default.removeItem(atPath: outputDir)
}

exportIcon()
```

- [ ] **Step 2: Run icon generation**

```bash
chmod +x /Users/huanggang/pomodoro-app/scripts/generate-icon.swift
swift /Users/huanggang/pomodoro-app/scripts/generate-icon.swift
ls -la /Users/huanggang/pomodoro-app/Resources/
```

- [ ] **Step 3: Commit**

```bash
cd /Users/huanggang/pomodoro-app && git add -A && git commit -m "feat: add programmatic app icon generation (tomato)"
```

---

### Task 10: Build Script (.app Bundle)

**Files:**
- Create: `scripts/build-app.sh`

- [ ] **Step 1: Write build-app.sh**

```bash
#!/bin/bash
set -e

PROJECT_DIR="/Users/huanggang/pomodoro-app"
BUILD_DIR="$PROJECT_DIR/.build"
APP_NAME="Pomodoro"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"

echo "=== Building Swift binary ==="
cd "$PROJECT_DIR"
swift build -c release --disable-sandbox

echo "=== Creating .app bundle ==="
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Copy binary
cp "$BUILD_DIR/release/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/"

# Copy Info.plist
cp "$PROJECT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/"

# Copy icon
if [ -f "$PROJECT_DIR/Resources/Pomodoro.icns" ]; then
    cp "$PROJECT_DIR/Resources/Pomodoro.icns" "$APP_BUNDLE/Contents/Resources/"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string Pomodoro" "$APP_BUNDLE/Contents/Info.plist" 2>/dev/null || \
    /usr/libexec/PlistBuddy -c "Set :CFBundleIconFile Pomodoro" "$APP_BUNDLE/Contents/Info.plist"
fi

# Sign with ad-hoc signature (for local use)
codesign --force --deep --sign - "$APP_BUNDLE" 2>/dev/null || true

echo "=== App bundle created at $APP_BUNDLE ==="
```

- [ ] **Step 2: Run build script**

```bash
chmod +x /Users/huanggang/pomodoro-app/scripts/build-app.sh
bash /Users/huanggang/pomodoro-app/scripts/build-app.sh
```

- [ ] **Step 3: Commit**

```bash
cd /Users/huanggang/pomodoro-app && git add -A && git commit -m "feat: add .app bundle build script"
```

---

### Task 11: DMG Packaging

**Files:**
- Create: `scripts/create-dmg.sh`

- [ ] **Step 1: Install create-dmg**

```bash
brew install create-dmg
```

- [ ] **Step 2: Write create-dmg.sh**

```bash
#!/bin/bash
set -e

PROJECT_DIR="/Users/huanggang/pomodoro-app"
APP_BUNDLE="$PROJECT_DIR/.build/Pomodoro.app"
DMG_PATH="$PROJECT_DIR/Pomodoro-1.0.dmg"
TMP_DMG_DIR="$PROJECT_DIR/.build/dmg-staging"

echo "=== Preparing DMG staging ==="
rm -rf "$TMP_DMG_DIR"
mkdir -p "$TMP_DMG_DIR"

cp -R "$APP_BUNDLE" "$TMP_DMG_DIR/"

# Create Applications symlink
ln -s /Applications "$TMP_DMG_DIR/Applications"

echo "=== Creating DMG ==="
rm -f "$DMG_PATH"

create-dmg \
    --volname "Pomodoro" \
    --window-pos 200 120 \
    --window-size 500 320 \
    --icon-size 100 \
    --icon "Pomodoro.app" 125 160 \
    --icon "Applications" 375 160 \
    --app-drop-link 375 160 \
    --hide-extension "Pomodoro.app" \
    "$DMG_PATH" \
    "$TMP_DMG_DIR"

rm -rf "$TMP_DMG_DIR"
echo "=== DMG created at $DMG_PATH ==="
```

- [ ] **Step 3: Generate DMG**

```bash
chmod +x /Users/huanggang/pomodoro-app/scripts/create-dmg.sh
bash /Users/huanggang/pomodoro-app/scripts/create-dmg.sh
```

- [ ] **Step 4: Commit**

```bash
cd /Users/huanggang/pomodoro-app && git add -A && git commit -m "feat: add DMG packaging script"
```

---

### Task 12: Testing & Verification

- [ ] **Step 1: Clean build test**

```bash
cd /Users/huanggang/pomodoro-app
swift build -c release --disable-sandbox 2>&1
```

Expected: Build succeeds with no errors.

- [ ] **Step 2: Verify .app bundle structure**

```bash
bash /Users/huanggang/pomodoro-app/scripts/build-app.sh
ls -la /Users/huanggang/pomodoro-app/.build/Pomodoro.app/Contents/MacOS/
ls -la /Users/huanggang/pomodoro-app/.build/Pomodoro.app/Contents/Resources/
plutil -p /Users/huanggang/pomodoro-app/.build/Pomodoro.app/Contents/Info.plist
```

Expected: binary exists, icon exists if generated, Info.plist is valid.

- [ ] **Step 3: Launch app and verify UI**

```bash
open /Users/huanggang/pomodoro-app/.build/Pomodoro.app &
sleep 3
# Check process is running
pgrep -fl Pomodoro
```

Expected: App launches, window appears with frosted glass background, arc progress, preset buttons visible.

- [ ] **Step 4: Verify menu bar**

After launch: Check macOS menu bar. Should see progress bar with time text.

- [ ] **Step 5: Functional test - timer countdown**

Manual steps:
1. Click "15m" preset → time should show 15:00
2. Click "开始" → countdown starts
3. Wait 10 seconds → verify time decrements correctly
4. Click "暂停" → timer pauses
5. Click "开始" → timer resumes
6. Click "重置" → timer resets to 15:00

- [ ] **Step 6: Functional test - mode switching**

Manual steps:
1. Switch to "休息" mode → time should be 05:00
2. Switch to "自定义" → time should be 25:00
3. Click ⚙ → custom sheet appears
4. Set to 1h 30m → verify 90:00 shows
5. Cancel → verify previous duration unchanged

- [ ] **Step 7: Functional test - notification**

Manual steps:
1. Allow notifications when prompted
2. Set a short timer (1 min) via custom
3. Click start, wait for completion
4. Verify: notification banner appears + sound plays

- [ ] **Step 8: Verify DMG**

```bash
bash /Users/huanggang/pomodoro-app/scripts/create-dmg.sh
hdiutil verify /Users/huanggang/pomodoro-app/Pomodoro-1.0.dmg
```

Expected: DMG passes verification.

- [ ] **Step 9: Commit final state**

```bash
cd /Users/huanggang/pomodoro-app && git add -A && git commit -m "test: verify build, app bundle, and DMG packaging"
```

---

### Task 13: Cleanup & Final Checks

- [ ] **Step 1: Add .gitignore**

```bash
cat > /Users/huanggang/pomodoro-app/.gitignore << 'EOF'
.build/
*.dmg
.superpowers/
DerivedData/
*.xcuserdata
EOF
```

- [ ] **Step 2: Remove build artifacts from git**

```bash
cd /Users/huanggang/pomodoro-app
git rm -r --cached .build/ 2>/dev/null || true
git rm --cached *.dmg 2>/dev/null || true
git add .gitignore
git commit -m "chore: add .gitignore for build artifacts"
```

- [ ] **Step 3: List final file tree**

```bash
cd /Users/huanggang/pomodoro-app
find . -not -path './.build/*' -not -path './.git/*' -not -path './.superpowers/*' -not -name '*.dmg' | sort
```

- [ ] **Step 4: Final commit**

```bash
cd /Users/huanggang/pomodoro-app && git status
```
