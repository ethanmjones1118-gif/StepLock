import FamilyControls
import SwiftUI

struct Banner: Identifiable, Equatable {
    enum Kind { case success, failure, info }
    let id = UUID()
    let kind: Kind
    let title: String
    let message: String
}

/// Shared UI state: selected tab, banners, and app-wide sheets.
@MainActor
final class AppRouter: ObservableObject {
    enum Tab: CaseIterable, Hashable {
        case today, grass, apps

        var title: String {
            switch self {
            case .today: return "Today"
            case .grass: return "Outside"
            case .apps: return "Apps"
            }
        }

        var symbol: String {
            switch self {
            case .today: return "sun.max"
            case .grass: return "leaf.fill"
            case .apps: return "lock.shield.fill"
            }
        }
    }

    @Published var tab: Tab = .today
    @Published var banner: Banner?
    @Published var showSettings = false
    @Published var showAppPicker = false

    func show(_ kind: Banner.Kind, _ title: String, _ message: String) {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.78)) {
            banner = Banner(kind: kind, title: title, message: message)
        }
    }

    func openAppPicker(using blocking: BlockingManager) {
        if blocking.isAuthorized {
            showAppPicker = true
            return
        }
        Task {
            await blocking.requestAuthorization()
            if blocking.isAuthorized {
                showAppPicker = true
            } else {
                show(.info, "Screen Time is off", "Allow Screen Time to choose apps. Until then, demo mode keeps everything else working.")
            }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var wallet: StepWallet
    @EnvironmentObject private var blocking: BlockingManager
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var touchGrass: TouchGrassModel

    var body: some View {
        ZStack {
            SageBackground()

            Group {
                switch router.tab {
                case .today: TodayView()
                case .grass: TouchGrassView()
                case .apps: AppsView()
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 96)
            .transition(.opacity)
        }
        .animation(.easeInOut(duration: 0.2), value: router.tab)
        .overlay(alignment: .bottom) {
            FloatingTabBar(selection: $router.tab)
                .padding(.bottom, 4)
        }
        .overlay(alignment: .top) { bannerOverlay }
        .sheet(isPresented: $router.showSettings) {
            SettingsView()
                .environmentObject(wallet)
                .environmentObject(blocking)
                .environmentObject(router)
                .environmentObject(touchGrass)
        }
        .familyActivityPicker(isPresented: $router.showAppPicker, selection: $blocking.selection)
        .task(id: router.banner?.id) {
            guard router.banner != nil else { return }
            try? await Task.sleep(for: .seconds(4))
            withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { router.banner = nil }
        }
    }

    @ViewBuilder
    private var bannerOverlay: some View {
        if let banner = router.banner {
            BannerView(banner: banner)
                .padding(.horizontal, 16)
                .transition(.move(edge: .top).combined(with: .opacity))
                .onTapGesture {
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { router.banner = nil }
                }
        }
    }
}

// MARK: - Tab bar

struct FloatingTabBar: View {
    @Binding var selection: AppRouter.Tab
    @Namespace private var highlight

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppRouter.Tab.allCases, id: \.self) { tab in
                let selected = tab == selection
                Button {
                    guard !selected else { return }
                    Haptics.tap()
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { selection = tab }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.symbol)
                            .font(.system(size: 22, weight: .medium))
                            .frame(height: 26)
                        Text(tab.title)
                            .font(.caption.weight(.medium))
                    }
                    .foregroundStyle(selected ? Color.forestText : Color.ink)
                    .frame(width: 88, height: 62)
                    .background {
                        if selected {
                            Capsule(style: .continuous)
                                .fill(Color.primary.opacity(0.07))
                                .matchedGeometryEffect(id: "tab", in: highlight)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(5)
        // Nothing scrolls under the bar, so a solid fill looks the same as a blur and is far
        // cheaper; the shadow is drawn from the capsule shape alone.
        .background(
            Capsule(style: .continuous)
                .fill(Color.chipFill)
                .shadow(color: .black.opacity(0.08), radius: 18, y: 6)
        )
        .overlay(Capsule(style: .continuous).strokeBorder(Color.chipStroke, lineWidth: 1))
    }
}

// MARK: - Banner

struct BannerView: View {
    let banner: Banner

    private var tint: Color {
        switch banner.kind {
        case .success: return .forestText
        case .failure: return .orange
        case .info: return .forestText
        }
    }

    private var symbol: String {
        switch banner.kind {
        case .success: return "checkmark.seal.fill"
        case .failure: return "exclamationmark.triangle.fill"
        case .info: return "info.circle.fill"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(tint)
            VStack(alignment: .leading, spacing: 2) {
                Text(banner.title).font(.subheadline.weight(.semibold))
                Text(banner.message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.chipFill)
                .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
        )
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(tint.opacity(0.25)))
    }
}

#Preview {
    RootView()
        .environmentObject(StepWallet())
        .environmentObject(BlockingManager())
        .environmentObject(AppRouter())
        .environmentObject(TouchGrassModel())
}
