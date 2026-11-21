import FamilyControls
import ManagedSettings
import SwiftUI

struct AppsView: View {
    @EnvironmentObject private var blocking: BlockingManager
    @EnvironmentObject private var router: AppRouter

    private var appTokens: [ApplicationToken] { Array(blocking.selection.applicationTokens) }
    private var categoryTokens: [ActivityCategoryToken] { Array(blocking.selection.categoryTokens) }
    private var domainTokens: [WebDomainToken] { Array(blocking.selection.webDomainTokens) }
    private var isEmpty: Bool { appTokens.isEmpty && categoryTokens.isEmpty && domainTokens.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeader(title: "Apps", subtitle: blocking.demoMode ? "Demo mode" : "Screen Time")

            VStack(spacing: 0) {
                statusRow
                    .padding(20)
                Divider().padding(.horizontal, 20)
                blockedList
            }
            .card(padding: 0)
            .padding(.top, 24)

            Spacer(minLength: 20)

            Button {
                router.openAppPicker(using: blocking)
            } label: {
                Text(isEmpty ? "Choose apps" : "Edit apps")
            }
            .buttonStyle(PrimaryButtonStyle())
        }
    }

    // MARK: Status

    private var statusRow: some View {
        let unlocked = blocking.isUnlocked
        let tint: Color = unlocked ? .orange : .forestText
        return HStack(spacing: 14) {
            Image(systemName: unlocked ? "lock.open.fill" : "lock.fill")
                .font(.body.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 44, height: 44)
                .background(Circle().fill(tint.opacity(0.12)))
                .contentTransition(.symbolEffect(.replace))
            VStack(alignment: .leading, spacing: 2) {
                Text(unlocked ? "Unlocked" : "Locked")
                    .font(.headline)
                    .foregroundStyle(Color.ink)
                Group {
                    if unlocked {
                        TimelineView(.periodic(from: .now, by: 1)) { context in
                            Text("Locks again in \(remainingText(at: context.date))")
                        }
                    } else {
                        Text(isEmpty ? "Nothing blocked yet" : "\(blockedCount) blocked")
                    }
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            }
            Spacer()
        }
    }

    private var blockedCount: String {
        let count = appTokens.count + categoryTokens.count + domainTokens.count
        return count == 1 ? "1 item" : "\(count) items"
    }

    private func remainingText(at date: Date) -> String {
        let seconds = Int(blocking.remainingSeconds(at: date).rounded(.up))
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    // MARK: Blocked list

    @ViewBuilder
    private var blockedList: some View {
        if isEmpty {
            Button {
                router.openAppPicker(using: blocking)
            } label: {
            HStack(spacing: 14) {
                Image(systemName: "plus")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .background(Circle().strokeBorder(Color.chipStroke, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                Text("Choose the apps that pull you in most.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                Spacer()
            }
            .padding(20)
            .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(appTokens, id: \.self) { token in
                        BlockedRow { Label(token) }
                    }
                    ForEach(categoryTokens, id: \.self) { token in
                        BlockedRow { Label(token) }
                    }
                    ForEach(domainTokens, id: \.self) { token in
                        BlockedRow { Label(token) }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: 320)
        }
    }
}

private struct BlockedRow<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        HStack {
            content
                .font(.body)
                .foregroundStyle(Color.ink)
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}
