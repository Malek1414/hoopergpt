import SwiftUI

struct GameReportView: View {
    @Binding var stats: GameStats
    var homeName: String = "Home"
    var awayName: String = "Away"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    scoreboard
                    manualControls
                    boxScore
                    Toggle("Home shoots at left hoop", isOn: $stats.homeShootsLeft)
                        .font(.subheadline)
                        .tint(Theme.accent)
                        .padding(16)
                        .background(.white.opacity(0.05), in: .rect(cornerRadius: 18))
                    Text("Auto stats from the on-device detector. Tap and hold a player to fix their team.")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(20)
            }
            .background(Color.black)
            .navigationTitle("Box score")
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .presentationDetents([.medium, .large])
    }

    private var scoreboard: some View {
        let score = stats.score
        return HStack(spacing: 10) {
            Text(homeName)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text("\(score.home)")
                .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
            Text("–")
                .font(.title2.weight(.medium))
            Text("\(score.away)")
                .font(.system(size: 44, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
            Text(awayName)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Theme.muted)
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .padding(20)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(homeName), \(score.home). \(awayName), \(score.away).")
    }

    private var manualControls: some View {
        VStack(spacing: 12) {
            scoringRow(team: .home, name: homeName)
            scoringRow(team: .away, name: awayName)
            HStack {
                Spacer()
                Button("Undo", systemImage: "arrow.uturn.backward") {
                    stats.undoLast()
                }
                .buttonStyle(.glass)
            }
        }
        .tint(Theme.accent)
    }

    private func scoringRow(team: Team, name: String) -> some View {
        HStack(spacing: 10) {
            Text(name)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            ForEach(1...3, id: \.self) { points in
                Button("+\(points)") {
                    stats.addManual(team: team, points: points)
                }
                .font(.system(.body, design: .rounded).weight(.semibold).monospacedDigit())
                .buttonStyle(.glass)
                .accessibilityLabel("Add \(points) \(points == 1 ? "point" : "points") to \(name)")
            }
        }
    }

    private var boxScore: some View {
        let players = stats.players
        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text("Player").frame(maxWidth: .infinity, alignment: .leading)
                Text("Team").frame(width: 36)
                Text("PTS").frame(width: 28, alignment: .trailing)
                Text("REB").frame(width: 28, alignment: .trailing)
                Text("AST").frame(width: 28, alignment: .trailing)
                Text("FG").frame(width: 44, alignment: .trailing)
            }
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(Theme.muted)
            .padding(12)
            if players.isEmpty {
                Text("No baskets yet. Points, rebounds and assists show up here as the game runs.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(24)
            } else {
                ForEach(players) { line in
                    Divider().overlay(.white.opacity(0.06))
                    playerRow(line)
                }
            }
        }
        .background(.white.opacity(0.05), in: .rect(cornerRadius: 20))
    }

    private func playerRow(_ line: PlayerLine) -> some View {
        HStack(spacing: 6) {
            Text(line.id)
                .fontWeight(.semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(line.team.map { $0 == .home ? "H" : "A" } ?? "–")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .foregroundStyle(line.team == .home ? Theme.accent : Theme.muted)
                .frame(width: 28, height: 24)
                .background(.white.opacity(0.08), in: .capsule)
                .frame(width: 36)
                .accessibilityLabel(line.team.map { $0 == .home ? "Home team" : "Away team" } ?? "Team unassigned")
            Text("\(line.pts)").frame(width: 28, alignment: .trailing)
            Text("\(line.reb)").frame(width: 28, alignment: .trailing)
            Text("\(line.ast)").frame(width: 28, alignment: .trailing)
            Text("\(line.fgm)-\(line.fga)").frame(width: 44, alignment: .trailing)
        }
        .font(.system(size: 14, weight: .medium, design: .rounded).monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(12)
        .contentShape(Rectangle())
        .contextMenu {
            Button("Home team") {
                for id in line.trackIDs { stats.setTeam(.home, track: id) }
            }
            Button("Away team") {
                for id in line.trackIDs { stats.setTeam(.away, track: id) }
            }
        }
    }
}
