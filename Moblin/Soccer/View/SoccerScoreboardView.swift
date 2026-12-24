import SwiftUI

struct SoccerScoreboardView: View {
    @ObservedObject var generic: SettingsWidgetGenericScoreboard
    let scale: Double

    var body: some View {
        VStack(spacing: 0) {
            team(name: generic.home, score: generic.score.home)
            team(name: generic.away, score: generic.score.away)
            HStack(spacing: 0) {
                Text(generic.title)
                Spacer(minLength: 0)
                Text(generic.clock.format())
                    .monospacedDigit()
            }
            .font(.system(size: 22 * scale, weight: .semibold))
            .padding(.horizontal, 10 * scale)
            .frame(width: 240 * scale, height: 32 * scale)
            .background(Color(white: 0.1))
        }
        .lineLimit(1)
        .foregroundStyle(.white)
        .clipShape(RoundedRectangle(cornerRadius: 6 * scale))
    }

    private func team(name: String, score: Int) -> some View {
        HStack(spacing: 8 * scale) {
            Text(name)
                .font(.system(size: 25 * scale, weight: .semibold))
                .minimumScaleFactor(0.4)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(String(score))
                .font(.system(size: 30 * scale, weight: .bold))
                .monospacedDigit()
                .fixedSize()
        }
        .padding(.horizontal, 10 * scale)
        .frame(width: 240 * scale, height: 40 * scale)
        .background(Color(red: 0.04, green: 0.06, blue: 0.4))
    }
}
