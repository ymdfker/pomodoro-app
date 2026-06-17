import Foundation
import Combine
import AppKit

enum PomodoroMode: Equatable, CaseIterable {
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

    var nsColor: NSColor {
        switch self {
        case .focus: return NSColor(red: 1.0, green: 0.42, blue: 0.42, alpha: 1.0)
        case .break: return NSColor(red: 0.32, green: 0.81, blue: 0.41, alpha: 1.0)
        case .custom: return NSColor(red: 0.30, green: 0.67, blue: 0.97, alpha: 1.0)
        }
    }
}

private struct ModeState {
    var remainingSeconds: Int
    var totalSeconds: Int
    var isRunning: Bool
    var isFinished: Bool
}

final class TimerManager: ObservableObject {
    @Published var mode: PomodoroMode = .focus
    @Published var remainingSeconds: Int = 25 * 60
    @Published var totalSeconds: Int = 25 * 60
    @Published var isRunning: Bool = false
    @Published var isFinished: Bool = false

    private var cancellable: AnyCancellable?
    private var modeStates: [PomodoroMode: ModeState] = [:]

    init() {
        for m in PomodoroMode.allCases {
            modeStates[m] = ModeState(
                remainingSeconds: m.defaultMinutes * 60,
                totalSeconds: m.defaultMinutes * 60,
                isRunning: false,
                isFinished: false
            )
        }
        loadCurrentModeState()
    }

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

    // MARK: - Timer control

    func start() {
        isRunning = true
        isFinished = false
        syncStateToCurrentMode()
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
        syncStateToCurrentMode()
    }

    func reset() {
        pause()
        setDuration(minutes: mode.defaultMinutes)
        isFinished = false
        syncStateToCurrentMode()
    }

    func setDuration(minutes: Int) {
        totalSeconds = minutes * 60
        remainingSeconds = totalSeconds
        isFinished = false
        syncStateToCurrentMode()
    }

    func setMode(_ newMode: PomodoroMode) {
        guard newMode != mode else { return }
        // Save current mode's state
        syncStateToCurrentMode()
        // Switch mode
        mode = newMode
        // Load new mode's state
        loadCurrentModeState()
    }

    // MARK: - Private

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
        syncStateToCurrentMode()
        DispatchQueue.main.async {
            NotificationManager.shared.playEndSound()
            NotificationManager.shared.fire(
                title: "🍅 番茄钟完成!",
                body: "\(self.mode.label)了 \(self.totalSeconds / 60) 分钟"
            )
        }
    }

    private func syncStateToCurrentMode() {
        modeStates[mode] = ModeState(
            remainingSeconds: remainingSeconds,
            totalSeconds: totalSeconds,
            isRunning: isRunning,
            isFinished: isFinished
        )
    }

    private func loadCurrentModeState() {
        guard let state = modeStates[mode] else { return }
        remainingSeconds = state.remainingSeconds
        totalSeconds = state.totalSeconds
        isRunning = state.isRunning
        isFinished = state.isFinished
    }
}
