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
        DispatchQueue.main.async {
            NotificationManager.shared.playEndSound()
            NotificationManager.shared.fire(
                title: "🍅 番茄钟完成!",
                body: "\(self.mode.label)了 \(self.totalSeconds / 60) 分钟"
            )
        }
    }
}
