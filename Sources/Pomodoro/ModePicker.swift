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
