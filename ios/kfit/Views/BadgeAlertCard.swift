import SwiftUI

/// ROUTIN ページのスパイラルの上に出す、1行のお知らせ。
/// 行を押すと、そのバッジを解消する画面へ進む。解消すると件数は減る。
struct BadgeAlertCard: View {
    @EnvironmentObject private var authManager: AuthenticationManager
    @ObservedObject private var raceGoalManager = RaceGoalManager.shared
    @ObservedObject private var dietGoalManager = DietGoalManager.shared

    /// ストリークのお知らせから記録メニューを開く
    var onRecord: () -> Void = {}

    @State private var showRaceSettings = false
    @State private var showDietSettings = false

    private var alerts: [BadgeAlert] {
        NotificationManager.badgeAlerts(
            streak: authManager.userProfile?.streak ?? 0,
            lastActiveDate: authManager.userProfile?.lastActiveDate
        )
    }

    var body: some View {
        card
            .onAppear { refreshIconBadge() }
            .onChange(of: alerts.map(\.id)) { _, _ in refreshIconBadge() }
    }

    @ViewBuilder
    private var card: some View {
        if !alerts.isEmpty {
            VStack(spacing: 0) {
                ForEach(Array(alerts.enumerated()), id: \.element.id) { index, alert in
                    Button { open(alert) } label: {
                        HStack(spacing: 8) {
                            Text("\(index + 1).")
                                .font(.subheadline.weight(.heavy))
                                .foregroundColor(Color.duoRed)
                            Text(alert.title)
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(Color.duoText)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundColor(Color.duoSubtitle)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(alert.resolution)
                    if index < alerts.count - 1 {
                        Divider().padding(.leading, 14)
                    }
                }
            }
            .background(Color.duoCard)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.duoRed.opacity(0.55), lineWidth: 1.5)
            )
            .cornerRadius(16)
            .shadow(color: Color.black.opacity(0.06), radius: 5, y: 2)
            .sheet(isPresented: $showRaceSettings) {
                NavigationView { RaceGoalSettingsView() }
            }
            .sheet(isPresented: $showDietSettings) {
                NavigationView { DietGoalSettingsView() }
            }
        }
    }

    private func open(_ alert: BadgeAlert) {
        switch alert.kind {
        case .streak: onRecord()
        case .race:   showRaceSettings = true
        case .diet:   showDietSettings = true
        }
    }

    /// カードの件数とアプリアイコンの赤い数字を揃える
    private func refreshIconBadge() {
        Task {
            await NotificationManager.shared.refreshAppBadge(
                streak: authManager.userProfile?.streak ?? 0,
                lastActiveDate: authManager.userProfile?.lastActiveDate
            )
        }
    }
}
