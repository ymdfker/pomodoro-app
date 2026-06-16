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
