import SwiftUI
import UIKit

extension Color {
    /// Adaptive color from light/dark sRGB hex values.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }

    /// Brand accent, #10B981.
    static let emerald = Color(red: 16 / 255, green: 185 / 255, blue: 129 / 255)
    static let mint = Color(red: 110 / 255, green: 231 / 255, blue: 183 / 255)

    /// Deep forest green for primary actions and accents.
    static let forest = Color(light: 0x2F5E4A, dark: 0x3F8466)
    /// Forest green for text that must stay legible in dark mode.
    static let forestText = Color(light: 0x2F5E4A, dark: 0x8FD3B0)
    static let ink = Color(light: 0x161816, dark: 0xF2F4F1)

    static let sageTop = Color(light: 0xDCE8DF, dark: 0x16211B)
    static let sageBottom = Color(light: 0xF6F6F3, dark: 0x0E110F)
    static let heroFill = Color(light: 0xE2EAE3, dark: 0x1A241E)
    static let bubble = Color(light: 0xF4F7F3, dark: 0x25322B)
    static let chipFill = Color(light: 0xFFFFFF, dark: 0x1E2621)
    static let chipStroke = Color(light: 0xE4E8E3, dark: 0x2E3A33)
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: 1
        )
    }
}

// MARK: - Background

struct SageBackground: View {
    var body: some View {
        LinearGradient(colors: [.sageTop, .sageBottom], startPoint: .top, endPoint: .center)
            .background(Color.sageBottom)
            .ignoresSafeArea()
    }
}

// MARK: - Header

struct ScreenHeader: View {
    let title: String
    let subtitle: String
    @EnvironmentObject private var router: AppRouter

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 42, weight: .bold, design: .serif))
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(subtitle)
                    .font(.title3)
                    .foregroundStyle(Color.forestText)
            }
            Spacer()
            Button {
                Haptics.tap()
                router.showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Color.ink)
                    .frame(width: 52, height: 52)
                    .background(
                        Circle()
                            .fill(Color.chipFill)
                            .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
                    )
            }
            .accessibilityLabel("Settings")
            .padding(.top, 4)
        }
    }
}

// MARK: - Card

/// The one card style used on every screen.
struct CardModifier: ViewModifier {
    var padding: CGFloat = 20

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color.chipFill)
                    .shadow(color: .black.opacity(0.05), radius: 16, y: 6)
            )
    }
}

extension View {
    func card(padding: CGFloat = 20) -> some View { modifier(CardModifier(padding: padding)) }
}

/// Soft circular badge used for hero icons.
struct IconBubble<Content: View>: View {
    var size: CGFloat = 84
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(width: size, height: size)
            .background(Circle().fill(Color.bubble))
    }
}

// MARK: - Section label

struct SectionLabel: View {
    let title: String
    var linkTitle: String?
    var linkAction: (() -> Void)?

    var body: some View {
        HStack {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
            Spacer()
            if let linkTitle, let linkAction {
                Button(linkTitle, action: linkAction)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.forestText)
            }
        }
    }
}

// MARK: - Chips

struct Chip: View {
    let title: String
    /// Optional second line, e.g. what the option costs.
    var subtitle: String?
    var isSelected = false
    /// Stretch to fill the available width (for equal-width rows); hides the checkmark.
    var expands = false
    var action: (() -> Void)?

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: subtitle == nil ? 100 : 18, style: .continuous)
    }

    var body: some View {
        Button {
            Haptics.tap()
            action?()
        } label: {
            HStack(spacing: 6) {
                if isSelected && !expands {
                    Image(systemName: "checkmark")
                        .font(.subheadline.weight(.bold))
                        .transition(.scale.combined(with: .opacity))
                }
                VStack(spacing: 2) {
                    Text(title)
                        .font(.body.weight(isSelected ? .semibold : .regular))
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .opacity(isSelected ? 0.85 : 0.6)
                    }
                }
            }
            .frame(maxWidth: expands ? .infinity : nil)
            .foregroundStyle(isSelected ? Color.white : Color.ink)
            .padding(.horizontal, expands ? 6 : 18)
            .padding(.vertical, subtitle == nil ? 12 : 10)
            .background(shape.fill(isSelected ? Color.forest : Color.chipFill))
            .overlay(shape.strokeBorder(isSelected ? Color.clear : Color.chipStroke, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(action == nil)
        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: isSelected)
    }
}

struct ChipRow<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) { content }
                .padding(.horizontal, 20)
                .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -20)
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    var tint: Color = .forest

    func makeBody(configuration: Configuration) -> some View {
        PrimaryButton(configuration: configuration, tint: tint)
    }

    private struct PrimaryButton: View {
        let configuration: ButtonStyleConfiguration
        let tint: Color
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.title3.weight(.semibold))
                .foregroundStyle(isEnabled ? Color.white : Color.forestText.opacity(0.75))
                .frame(maxWidth: .infinity)
                .frame(height: 60)
                .background(
                    Capsule(style: .continuous)
                        .fill(isEnabled ? tint : Color.forest.opacity(0.12))
                        .shadow(color: tint.opacity(isEnabled ? 0.25 : 0), radius: 14, y: 6)
                )
                .scaleEffect(configuration.isPressed ? 0.97 : 1)
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
        }
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    var tint: Color = .forest

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.semibold))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .background(Capsule(style: .continuous).fill(Color.chipFill))
            .overlay(Capsule(style: .continuous).strokeBorder(tint.opacity(0.35), lineWidth: 1.5))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

// MARK: - Haptics

/// Reuses one generator of each kind so taps don't wait for the haptic engine to start.
@MainActor
enum Haptics {
    private static let notifier = UINotificationFeedbackGenerator()
    private static let tapper = UIImpactFeedbackGenerator(style: .soft)

    static func notify(_ type: UINotificationFeedbackGenerator.FeedbackType) {
        notifier.notificationOccurred(type)
        notifier.prepare()
    }

    static func tap() {
        tapper.impactOccurred()
        tapper.prepare()
    }
}
