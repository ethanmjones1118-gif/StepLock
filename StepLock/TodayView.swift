import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var wallet: StepWallet
    @EnvironmentObject private var blocking: BlockingManager

    @AppStorage("spend_amount") private var spendAmount = 10
    private let spendOptions = [5, 10, 15, 30]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeader(
                title: Date.now.formatted(.dateTime.weekday(.wide)),
                subtitle: Date.now.formatted(.dateTime.month(.wide).day())
            )

            Group {
                if blocking.isUnlocked { countdownCard } else { walletCard }
            }
            .transition(.opacity)
            .padding(.top, 24)

            Spacer(minLength: 20)

            controls
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: blocking.isUnlocked)
    }

    // MARK: Cards

    private var walletCard: some View {
        VStack(spacing: 20) {
            ZStack {
                ProgressRing(progress: wallet.goalProgress, lineWidth: 14)
                VStack(spacing: 0) {
                    Text("\(wallet.availableMinutes)")
                        .font(.system(size: 56, weight: .bold, design: .serif))
                        .contentTransition(.numericText(value: Double(wallet.availableMinutes)))
                    Text("minutes")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .foregroundStyle(Color.ink)
            }
            .frame(width: 190, height: 190)
            .frame(maxWidth: .infinity)

            Label("Every \(StepWallet.stepsPerMinute) steps = 1 minute", systemImage: "figure.walk")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.forestText)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.forest.opacity(0.10)))
                .frame(maxWidth: .infinity)

            Divider()

            HStack(spacing: 0) {
                Stat(label: "Steps today", value: stepsValue)
                Stat(label: "Bonus", value: "\(wallet.bonusMinutes) min")
                Stat(label: "Spent", value: "\(wallet.spentMinutes) min")
            }
        }
        .card(padding: 24)
    }

    private var stepsValue: String {
        if wallet.motionDenied || (!wallet.pedometerAvailable && wallet.todaySteps == 0) { return "—" }
        return wallet.todaySteps.formatted()
    }

    private var countdownCard: some View {
        VStack(spacing: 20) {
            // Only this ring and its number redraw each second; the rest of the app stays still.
            TimelineView(.periodic(from: .now, by: 1)) { context in
                ZStack {
                    ProgressRing(
                        progress: blocking.remainingFraction(at: context.date),
                        lineWidth: 14,
                        colors: [.orange, .orange],
                        track: .orange.opacity(0.12),
                        animated: false
                    )
                    VStack(spacing: 0) {
                        Text(countdownText(at: context.date))
                            .font(.system(size: 44, weight: .bold, design: .serif))
                            .monospacedDigit()
                        Text("remaining")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .foregroundStyle(Color.ink)
                }
            }
            .frame(width: 190, height: 190)
            .frame(maxWidth: .infinity)

            Divider()

            HStack(spacing: 0) {
                Stat(label: "Still in wallet", value: "\(wallet.availableMinutes) min")
                Stat(label: "Locks at", value: lockTime)
            }
        }
        .card(padding: 24)
    }

    private func countdownText(at date: Date) -> String {
        let seconds = Int(blocking.remainingSeconds(at: date).rounded(.up))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }

    private var lockTime: String {
        (blocking.unlockEndDate ?? .now).formatted(date: .omitted, time: .shortened)
    }

    // MARK: Controls

    @ViewBuilder
    private var controls: some View {
        if blocking.isUnlocked {
            VStack(alignment: .leading, spacing: 14) {
                SectionLabel(title: "Done early?")
                Button {
                    Haptics.notify(.warning)
                    blocking.relock()
                } label: {
                    Label("Lock now", systemImage: "lock.fill")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        } else {
            VStack(alignment: .leading, spacing: 14) {
                SectionLabel(title: "How long do you need?")
                HStack(spacing: 8) {
                    ForEach(spendOptions, id: \.self) { minutes in
                        Chip(
                            title: "\(minutes) min",
                            subtitle: "\((minutes * StepWallet.stepsPerMinute).formatted()) steps",
                            isSelected: minutes == spendAmount,
                            expands: true
                        ) {
                            spendAmount = minutes
                        }
                    }
                }
                Button(action: spend) {
                    Text(spendButtonTitle)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(wallet.availableMinutes < spendAmount)
            }
        }
    }

    private var spendButtonTitle: String {
        let needed = wallet.stepsNeeded(forMinutes: spendAmount)
        return needed > 0 ? "Walk \(needed.formatted()) more steps" : "Unlock for \(spendAmount) min"
    }

    private func spend() {
        guard wallet.spend(minutes: spendAmount) else {
            Haptics.notify(.error)
            return
        }
        blocking.unlock(minutes: spendAmount)
    }
}

private struct Stat: View {
    let label: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.headline)
                .foregroundStyle(Color.ink)
                .monospacedDigit()
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}
