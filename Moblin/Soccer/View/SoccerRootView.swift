import SwiftUI

struct SoccerRootView: View {
    let model: Model
    @ObservedObject var soccer: Soccer
    @ObservedObject var session: SoccerSession

    var body: some View {
        if soccer.showsMoblin {
            VStack {
                Button {
                    soccer.showsMoblin = false
                    model.toggleShowingPanel(type: nil, panel: .none)
                } label: {
                    Text("サッカーの画面に戻る")
                        .padding(10)
                        .background(.green)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                Spacer()
            }
        } else if session.match != nil {
            SoccerControlsView(model: model, soccer: soccer, session: session, bitrate: model.bitrate)
        } else {
            MatchSetupView(model: model, soccer: soccer, stream: model.stream)
        }
    }
}
