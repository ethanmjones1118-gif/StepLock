import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct TouchGrassView: View {
    @EnvironmentObject private var wallet: StepWallet
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var model: TouchGrassModel

    @State private var showCamera = false
    @State private var capturedImage: UIImage?
    @State private var showLibrary = false
    @State private var libraryItem: PhotosPickerItem?
    @State private var showFiles = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeader(title: "Outside", subtitle: TestingMode.enabled ? "Testing mode: unlimited checks" : "+15 minutes, once a day")

            hero
                .padding(.top, 24)

            Spacer(minLength: 20)

            VStack(spacing: 6) {
                Button(action: start) {
                    Label(buttonTitle, systemImage: buttonSymbol)
                }
                .buttonStyle(PrimaryButtonStyle())

                Menu {
                    Button { showLibrary = true } label: {
                        Label("Photo Library", systemImage: "photo.on.rectangle")
                    }
                    Button { showFiles = true } label: {
                        Label("Files", systemImage: "folder")
                    }
                } label: {
                    Label("Upload a photo", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.forestText)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .contentShape(Rectangle())
                }
                .opacity(canStart ? 1 : 0.4)
            }
            .disabled(!canStart)
            .animation(.easeInOut(duration: 0.2), value: canStart)
        }
        .fullScreenCover(isPresented: $showCamera) {
            ImagePicker(image: $capturedImage).ignoresSafeArea()
        }
        .photosPicker(isPresented: $showLibrary, selection: $libraryItem, matching: .images)
        .onChange(of: libraryItem) { _, item in
            guard let item else { return }
            libraryItem = nil
            model.verify(wallet: wallet, router: router) {
                guard let data = try? await item.loadTransferable(type: Data.self) else { return nil }
                return UIImage.downsampled(from: data)
            }
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.image]) { result in
            guard case let .success(url) = result else { return }
            model.verify(wallet: wallet, router: router) {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                guard let data = try? Data(contentsOf: url) else { return nil }
                return UIImage.downsampled(from: data)
            }
        }
        .onChange(of: capturedImage) { _, image in
            guard let image else { return }
            capturedImage = nil
            model.verify(wallet: wallet, router: router) { image }
        }
    }

    private var isReady: Bool { ServerConfig.isConfigured }
    private var verifying: Bool { model.verifying }
    private var verdict: TouchGrassVerdict? { model.todayVerdict }
    private var lastPhoto: UIImage? { model.todayPhoto }

    private var challenge: Challenge { wallet.todayChallenge }

    private var canReroll: Bool {
        isReady && !verifying && !wallet.touchGrassClaimedToday && !wallet.challengeRerolledToday
            && (TestingMode.enabled || verdict?.passed != true)
    }

    private var canStart: Bool { isReady && !verifying && !wallet.touchGrassClaimedToday }

    private var buttonSymbol: String {
        if wallet.touchGrassClaimedToday { return "checkmark" }
        if verifying { return "hourglass" }
        return "camera.fill"
    }

    private var buttonTitle: String {
        if wallet.touchGrassClaimedToday { return "Claimed today" }
        if verifying { return "Checking…" }
        return ImagePicker.cameraAvailable ? "Snap a photo" : "Choose a photo"
    }

    // MARK: Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 16) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.heroFill)
                .overlay {
                    // In an overlay, the photo fills the frame without ever widening the card.
                    if let lastPhoto {
                        Image(uiImage: lastPhoto)
                            .resizable()
                            .scaledToFill()
                            .transition(.opacity)
                    } else {
                        Text(challenge.emoji)
                            .font(.system(size: 64))
                            .id(challenge.id)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .overlay {
                    if verifying {
                        ZStack {
                            Rectangle().fill(.ultraThinMaterial)
                            ProgressView()
                                .controlSize(.large)
                                .tint(Color.forestText)
                        }
                        .transition(.opacity)
                    }
                }
                .frame(height: 220)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(heroTitle)
                        .font(.headline)
                        .foregroundStyle(Color.ink)
                    Text(heroMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if canReroll {
                    Button(action: reroll) {
                        Label("Swap", systemImage: "arrow.triangle.2.circlepath")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.forestText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Color.forest.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
        }
        .card(padding: 12)
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: verifying)
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: verdict)
        .animation(.easeOut(duration: 0.35), value: lastPhoto)
        .animation(.spring(response: 0.5, dampingFraction: 0.75), value: challenge)
    }

    private var heroTitle: String {
        if verifying { return lastPhoto == nil ? "Opening your photo…" : "Checking your photo…" }
        if let verdict { return verdict.passed ? "Found it 🌿" : "Not quite" }
        if wallet.touchGrassClaimedToday { return "Bonus claimed" }
        return "Find \(challenge.title)"
    }

    private var heroMessage: String {
        if verifying { return "Looking for \(challenge.title)." }
        if let verdict { return verdict.reason }
        if wallet.touchGrassClaimedToday { return "You've earned today's 15 minutes. See you tomorrow." }
        if !isReady { return "The photo check is coming soon." }
        if TestingMode.enabled { return "Today's challenge. Swap to try others." }
        return canReroll ? "Today's challenge. Can't find it? Swap once." : "Today's challenge. Photograph it outside."
    }

    // MARK: Actions

    private func start() {
        Haptics.tap()
        showCamera = true
    }

    private func reroll() {
        Haptics.tap()
        withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) {
            wallet.rerollChallenge()
            model.clear()
        }
    }
}
