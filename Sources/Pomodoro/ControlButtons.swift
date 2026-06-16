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
