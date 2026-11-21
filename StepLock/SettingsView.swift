import FamilyControls
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var wallet: StepWallet
    @EnvironmentObject private var blocking: BlockingManager
    @EnvironmentObject private var touchGrass: TouchGrassModel
    @EnvironmentObject private var router: AppRouter
    @Environment(\.dismiss) private var dismiss

    @State private var showAppPicker = false
    @State private var revealCapybara = false
    @State private var boostPulse = 0

    private var versionString: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    private var demoModeBinding: Binding<Bool> {
        Binding(get: { blocking.demoMode }, set: { blocking.setDemoMode($0) })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Label("Screen Time", systemImage: "hourglass")
                        Spacer()
                        Text(authLabel)
                            .foregroundStyle(blocking.isAuthorized ? Color.forestText : .secondary)
                    }
                    Button {
                        if blocking.isAuthorized {
                            showAppPicker = true
                        } else {
                            // Close Settings so the permission prompt, and any message, show over the app.
                            dismiss()
                            router.openAppPicker(using: blocking)
                        }
                    } label: {
                        Label("Choose Apps to Block", systemImage: "square.grid.2x2")
                    }
                    Toggle(isOn: demoModeBinding) {
                        Label("Demo Mode", systemImage: "sparkles.tv")
                    }
                    .tint(.forestText)
                } header: {
                    Text("App Blocking")
                } footer: {
                    Text("Demo mode simulates locking without touching Screen Time. Use it in the Simulator or when Screen Time permission isn't available.")
                }
                .listRowBackground(Color.chipFill)

                Section("Demo Tools") {
                    Button {
                        wallet.addDemoBoost()
                        boostPulse += 1
                        Haptics.notify(.success)
                    } label: {
                        HStack {
                            Label("+500 Steps (Demo Boost)", systemImage: "bolt.fill")
                            Spacer()
                            if wallet.boostSteps > 0 {
                                Text("+\(wallet.boostSteps.formatted())")
                                    .font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .contentTransition(.numericText(value: Double(wallet.boostSteps)))
                            }
                        }
                    }
                    .symbolEffect(.bounce, value: boostPulse)

                    Button("Reset Today's Wallet", role: .destructive) {
                        withAnimation {
                            wallet.resetToday()
                            touchGrass.clear()
                        }
                    }
                }
                .listRowBackground(Color.chipFill)

                Section {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(versionString)
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        Haptics.tap()
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) {
                            revealCapybara.toggle()
                        }
                    }
                } footer: {
                    VStack(spacing: 10) {
                        Text("Walk more, scroll less.")
                        if revealCapybara {
                            ChillModeBadge()
                                .transition(.scale(scale: 0.6).combined(with: .opacity))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)
                }
                .listRowBackground(Color.chipFill)
            }
            .scrollContentBackground(.hidden)
            .background(SageBackground())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .familyActivityPicker(isPresented: $showAppPicker, selection: $blocking.selection)
        }
        .tint(.forestText)
    }

    private var authLabel: String {
        switch blocking.authState {
        case .approved: return "Authorized"
        case .notDetermined: return "Not requested"
        case .denied: return "Not allowed"
        }
    }
}

#Preview {
    SettingsView()
        .environmentObject(StepWallet())
        .environmentObject(BlockingManager())
        .environmentObject(TouchGrassModel())
        .environmentObject(AppRouter())
}
