import SwiftUI

/// ROUTIN ページのスパイラルの上に表示する通知カード。
/// アプリアイコンの赤いバッジと同じ内容と、バッジを解消するためにやることを表示する。
/// バッジの対象が無い（件数 0）ときは何も表示しない。
struct BadgeAlertCard: View {
    @EnvironmentObject private var authManager: AuthenticationManager
    // 目標日の変更・OFF を即座にカードへ反映するため監視する
    @ObservedObject private var raceGoalManager = RaceGoalManager.shared
    @ObservedObject private var dietGoalManager = DietGoalManager.shared

    /// ストリーク切れアラートの「記録する」ボタンで呼ばれる（記録メニューを開く）
    var onRecord: () -> Void = {}

    @State private var showRaceSettings = false
    @State private var showDietSettings = false

    var body: some View {
        let alerts = NotificationManager.badgeAlerts(
            streak: authManager.userProfile?.streak ?? 0,
            lastActiveDate: authManager.userProfile?.lastActiveDate
        )
        if !alerts.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                header(count: alerts.count)
                ForEach(alerts) { alert in
                    if alert.id != alerts.first?.id { Divider() }
                    alertRow(alert)
                }
            }
            .padding(14)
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

    // MARK: - Header

    private func header(count: Int) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "bell.badge.fill")
                .foregroundColor(Color.duoRed)
            Text("お知らせ")
                .font(.subheadline.weight(.heavy))
                .foregroundColor(Color.duoText)
            Text("\(count)")
                .font(.caption.weight(.heavy))
                .foregroundColor(.white)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.duoRed))
                .accessibilityLabel("アイコンのバッジ \(count)件")
            Spacer(minLength: 0)
        }
    }

    // MARK: - Row

    private func alertRow(_ alert: BadgeAlert) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(alert.title)
                .font(.subheadline.weight(.bold))
                .foregroundColor(Color.duoText)
            Text(alert.detail)
                .font(.caption)
                .foregroundColor(Color.duoSubtitle)

            // バッジ解消のためにやること
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundColor(Color.duoGreen)
                    .padding(.top, 1)
                Text(alert.resolution)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(Color.duoText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            actionButton(for: alert)
        }
    }

    private func actionButton(for alert: BadgeAlert) -> some View {
        let (label, color, action): (String, Color, () -> Void) = {
            switch alert.kind {
            case .streak: return ("今すぐ記録する", Color.duoGreen, { onRecord() })
            case .race:   return ("レース目標を確認", Color.duoBlue, { showRaceSettings = true })
            case .diet:   return ("ダイエット目標を確認", Color.duoBlue, { showDietSettings = true })
            }
        }()
        return Button(action: action) {
            Text(label)
                .font(.caption.weight(.heavy))
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(color))
        }
        .buttonStyle(.plain)
    }
}
