import SwiftUI

extension SoccerTeamColor {
    var rgb: RgbColor {
        let (red, green, blue) = components
        return RgbColor(red: red, green: green, blue: blue)
    }

    var color: Color {
        rgb.color()
    }
}

private let panelColor = Color(red: 0.05, green: 0.07, blue: 0.13)

struct SoccerScoreboardView: View {
    let scoreboard: SettingsWidgetScoreboard
    let scale: Double

    private var generic: SettingsWidgetGenericScoreboard {
        scoreboard.generic
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                team(name: generic.home, color: scoreboard.primaryBackgroundColor)
                score()
                team(name: generic.away, color: scoreboard.secondaryBackgroundColor)
            }
            .clipShape(RoundedRectangle(cornerRadius: 5 * scale))
            .overlay {
                RoundedRectangle(cornerRadius: 5 * scale)
                    .strokeBorder(.white.opacity(0.35), lineWidth: scale)
            }
            clock()
        }
        .lineLimit(1)
    }

    private func team(name: String, color: RgbColor) -> some View {
        let isLight = needsDarkTextOn(red: color.red, green: color.green, blue: color.blue)
        return Text(name)
            .font(.system(size: 24 * scale, weight: .bold))
            .minimumScaleFactor(0.4)
            .truncationMode(.tail)
            .foregroundStyle(isLight ? .black : .white)
            .padding(.horizontal, 10 * scale)
            .frame(width: 164 * scale, height: 48 * scale)
            .background {
                color.color()
                LinearGradient(colors: [.white.opacity(0.18), .clear, .black.opacity(0.22)],
                               startPoint: .top,
                               endPoint: .bottom)
            }
    }

    private func score() -> some View {
        HStack(spacing: 0) {
            scoreNumber(generic.score.home)
            Text("-")
                .font(.system(size: 24 * scale, weight: .bold))
                .foregroundStyle(.white.opacity(0.7))
            scoreNumber(generic.score.away)
        }
        .frame(width: 104 * scale, height: 48 * scale)
        .background(panelColor)
    }

    private func scoreNumber(_ score: Int) -> some View {
        Text(String(score))
            .font(.system(size: 36 * scale, weight: .heavy))
            .monospacedDigit()
            .minimumScaleFactor(0.5)
            .foregroundStyle(.white)
            .frame(width: 46 * scale)
    }

    private func clock() -> some View {
        HStack(spacing: 8 * scale) {
            Text(generic.title)
                .foregroundStyle(.white.opacity(0.8))
            Text(generic.clock.format())
                .monospacedDigit()
                .foregroundStyle(.white)
        }
        .font(.system(size: 20 * scale, weight: .bold))
        .frame(width: 150 * scale, height: 30 * scale)
        .background(panelColor.opacity(0.9))
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: 6 * scale, bottomTrailingRadius: 6 * scale))
    }
}
