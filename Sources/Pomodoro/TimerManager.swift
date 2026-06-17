import Foundation
import Combine
import AppKit

final class TimerManager: ObservableObject {
    @Published var remainingSeconds: Int = 25 * 60
    @Published var totalSeconds: Int = 25 * 60
    @Published var isRunning: Bool = false
    @Published var isFinished: Bool = false

    private var timer: AnyCancellable?

    static let focusColor = NSColor(red: 1.0, green: 0.42, blue: 0.42, alpha: 1.0)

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
        pause()
        totalSeconds = minutes * 60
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
        DispatchQueue.main.async {
            NotificationManager.shared.playEndSound()
            NotificationManager.shared.fire(
                title: "🍅 番茄钟完成!",
                body: "专注了 \(self.totalSeconds / 60) 分钟"
            )
        }
    }
}
