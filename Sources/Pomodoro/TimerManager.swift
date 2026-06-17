import Foundation
import Combine
import AppKit

final class TimerManager: ObservableObject {
    @Published var remainingSeconds: Int
    @Published var totalSeconds: Int
    @Published var isRunning: Bool = false
    @Published var isFinished: Bool = false

    private var timer: AnyCancellable?

    static let focusColor = NSColor(red: 1.0, green: 0.42, blue: 0.42, alpha: 1.0)

    init(quickTest: Bool = false) {
        let seconds = quickTest ? 10 : 60 * 60
        remainingSeconds = seconds
        totalSeconds = seconds
    }

    var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return Double(remainingSeconds) / Double(totalSeconds)
    }

    var displayTime: String {
        let m = remainingSeconds / 60
        let s = remainingSeconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    var statusBarText: String {
        if remainingSeconds < 60 {
            return "\(remainingSeconds)s"
        }
        let min = Int(ceil(Double(remainingSeconds) / 60.0))
        return "\(min)min"
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        isFinished = false
        timer = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in self?.tick() }
    }

    func pause() {
        isRunning = false
        timer?.cancel()
        timer = nil
    }

    func reset() {
        pause()
        remainingSeconds = totalSeconds
        isFinished = false
    }

    func setDuration(minutes: Int) {
        setDurationSeconds(minutes * 60)
    }

    func setDurationSeconds(_ seconds: Int) {
        pause()
        totalSeconds = max(1, seconds)
        remainingSeconds = totalSeconds
        isFinished = false
    }

    private func tick() {
        guard remainingSeconds > 0 else { finish(); return }
        remainingSeconds -= 1
    }

    private func finish() {
        isRunning = false
        isFinished = true
        timer?.cancel()
        timer = nil
        remainingSeconds = 0

        let doneMinutes = totalSeconds / 60
        DispatchQueue.main.async {
            NotificationManager.shared.playEndSound()
            NotificationManager.shared.fire(
                title: "🍅 番茄钟完成!",
                body: "专注了 \(doneMinutes) 分钟"
            )
        }
        // Auto-reset after 3 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self = self else { return }
            self.remainingSeconds = self.totalSeconds
            self.isFinished = false
        }
    }
}
