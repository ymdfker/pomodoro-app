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
