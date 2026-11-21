import SwiftUI

@main
struct StepLockApp: App {
    @StateObject private var wallet = StepWallet()
    @StateObject private var blocking = BlockingManager()
    @StateObject private var router = AppRouter()
    @StateObject private var touchGrass = TouchGrassModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(wallet)
                .environmentObject(blocking)
                .environmentObject(router)
                .environmentObject(touchGrass)
                .tint(.forest)
                .task {
                    wallet.start()
                    #if !targetEnvironment(simulator)
                    // Screen Time can't run in the Simulator, which uses demo mode instead.
                    await blocking.requestAuthorizationIfNeeded()
                    #endif
                }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            wallet.refresh()
            blocking.refresh()
        }
    }
}
