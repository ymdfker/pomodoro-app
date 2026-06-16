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
