import SwiftUI

/// A tiny vector capybara (with the obligatory citrus on its head).
struct CapybaraIcon: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let fur = Color(red: 0.66, green: 0.48, blue: 0.32)
            let shade = Color(red: 0.47, green: 0.33, blue: 0.21)

            for x in [0.26, 0.40, 0.60, 0.72] {
                let leg = CGRect(x: w * x, y: h * 0.66, width: w * 0.09, height: h * 0.24)
                context.fill(Path(roundedRect: leg, cornerRadius: w * 0.035), with: .color(shade))
            }

            context.fill(Path(ellipseIn: CGRect(x: w * 0.12, y: h * 0.32, width: w * 0.70, height: h * 0.46)), with: .color(fur))
            context.fill(Path(roundedRect: CGRect(x: w * 0.56, y: h * 0.22, width: w * 0.38, height: h * 0.32), cornerRadius: h * 0.15), with: .color(fur))
            context.fill(Path(ellipseIn: CGRect(x: w * 0.60, y: h * 0.16, width: w * 0.09, height: h * 0.11)), with: .color(shade))
            context.fill(Path(ellipseIn: CGRect(x: w * 0.75, y: h * 0.31, width: w * 0.05, height: w * 0.05)), with: .color(.black.opacity(0.8)))
            context.fill(Path(roundedRect: CGRect(x: w * 0.88, y: h * 0.32, width: w * 0.05, height: h * 0.09), cornerRadius: 2), with: .color(shade))

            context.fill(Path(ellipseIn: CGRect(x: w * 0.69, y: h * 0.04, width: w * 0.14, height: w * 0.14)), with: .color(.orange))
            context.fill(Path(ellipseIn: CGRect(x: w * 0.77, y: h * 0.01, width: w * 0.06, height: w * 0.035)), with: .color(.emerald))
        }
        .accessibilityLabel("Capybara")
    }
}

struct ChillModeBadge: View {
    var body: some View {
        HStack(spacing: 8) {
            CapybaraIcon()
                .frame(width: 30, height: 22)
            Text("chill mode enabled")
                .font(.caption2.monospaced())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Capsule().fill(Color.bubble))
    }
}

#Preview {
    VStack(spacing: 20) {
        CapybaraIcon().frame(width: 160, height: 120)
        ChillModeBadge()
    }
}
