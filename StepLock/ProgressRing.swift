import SwiftUI

/// Activity-style progress ring with a gradient stroke and rounded cap.
struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 22
    var colors: [Color] = [.emerald, .forest]
    var track: Color = .forest.opacity(0.10)
    /// Off for rings that change every second, so they don't animate nonstop.
    var animated = true

    private var clamped: Double { min(max(progress, 0), 1) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(track, lineWidth: lineWidth)

            if clamped > 0 {
                Circle()
                    .trim(from: 0, to: clamped)
                    .stroke(
                        AngularGradient(
                            colors: colors,
                            center: .center,
                            startAngle: .degrees(0),
                            endAngle: .degrees(360 * clamped)
                        ),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .transition(.opacity)
            }
        }
        .animation(animated ? .spring(response: 0.9, dampingFraction: 0.8) : nil, value: clamped)
    }
}

#Preview {
    ProgressRing(progress: 0.62)
        .frame(width: 200, height: 200)
        .padding()
}
