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
