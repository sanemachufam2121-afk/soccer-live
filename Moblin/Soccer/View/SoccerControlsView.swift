import SwiftUI

struct SoccerControlsView: View {
    @ObservedObject var model: Model
    @ObservedObject var soccer: Soccer
    @ObservedObject var session: SoccerSession
    @ObservedObject var bitrate: Bitrate
    @State private var showsClips = false
    @State private var confirmsEnd = false
    @State private var confirmsSecondHalf = false
    @State private var confirmsLowerQuality = false
    @State private var confirmsStopRecording = false
    @State private var confirmsStopStream = false

    var body: some View {
        VStack(alignment: .trailing, spacing: 8) {
            status()
            Spacer()
            if let match = session.match {
                HStack(alignment: .bottom) {
                    if match.homeSide == .left {
                        homeButtons(match)
                        Spacer()
                        goalButton(match, .away)
                    } else {
                        goalButton(match, .away)
                        Spacer()
                        homeButtons(match)
                    }
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    matchButtons()
                    cameraButtons()
                }
                VStack(spacing: 8) {
                    HStack(spacing: 8) {
                        matchButtons()
                    }
                    HStack(spacing: 8) {
                        cameraButtons()
                    }
                }
            }
        }
        .padding(8)
        .sheet(isPresented: $showsClips) {
            ClipListView(model: model, soccer: soccer, clips: soccer.clips)
        }
        .confirmationDialog("後半にしますか？時計は後半の開始時刻で止まります",
                            isPresented: $confirmsSecondHalf,
                            titleVisibility: .visible)
        {
            Button("後半にする") {
                session.beginSecondHalf()
            }
            Button("後半にして、左右も入れ替える") {
                session.beginSecondHalf(swapsSides: true)
            }
        }
        .confirmationDialog("画質を\(soccer.quality.lower?.label ?? "")に下げますか？録画と配信が数秒だけ途切れます",
                            isPresented: $confirmsLowerQuality,
                            titleVisibility: .visible)
        {
            Button("画質を下げる") {
                model.lowerSoccerQuality()
            }
        }
        .confirmationDialog("録画を止めますか？", isPresented: $confirmsStopRecording, titleVisibility: .visible) {
            Button("録画を止める", role: .destructive) {
                model.stopRecording()
            }
        }
        .confirmationDialog("配信を止めますか？", isPresented: $confirmsStopStream, titleVisibility: .visible) {
            Button("配信を止める", role: .destructive) {
                _ = model.stopStream()
            }
        }
        .confirmationDialog("試合を終わりますか？配信と録画も止まります",
                            isPresented: $confirmsEnd,
                            titleVisibility: .visible)
        {
            Button("試合を終わる", role: .destructive) {
                model.endSoccerMatch()
            }
        }
    }

    private func status() -> some View {
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 8) {
                if model.isLive {
                    label(soccer.isStreamConnected ? "● LIVE" : "つなぎ直しています", .red)
                    if soccer.isStreamConnected {
                        label("電波 \(signalText)", signalText == "強" ? .black : .orange)
                    }
                }
                if model.isRecording {
                    label("録画中", .red)
                }
                if session.pendingCount > 0 {
                    label("予約 \(session.pendingCount)", .black)
                }
                if session.savedNoticeUntil != nil {
                    label("✓保存", .green)
                }
            }
            if let message = session.failureMessage {
                label(message, .red)
            }
            ForEach(soccer.warnings, id: \.self) {
                label($0, .orange)
            }
            if soccer.warnings.contains(soccerHeatWarning), soccer.quality.lower != nil {
                smallButton("画質を下げる", .orange) {
                    confirmsLowerQuality = true
                }
            }
        }
    }

    private var signalText: String {
        if bitrate.statusIconColor == .red {
            "弱"
        } else if bitrate.statusIconColor == .orange {
            "中"
        } else {
            "強"
        }
    }

    @ViewBuilder
    private func matchButtons() -> some View {
        smallButton("↩ 取り消し") {
            session.undo()
        }
        smallButton(session.match?.isClockRunning == true ? "時計 停止" : "時計 開始") {
            session.toggleClock()
        }
        if session.match?.period == .first {
            smallButton("後半へ") {
                confirmsSecondHalf = true
            }
        }
        smallButton("試合終了") {
            confirmsEnd = true
        }
    }

    @ViewBuilder
    private func cameraButtons() -> some View {
        smallButton(model.isRecording ? "録画 停止" : "録画 開始", model.isRecording ? .red : .black) {
            if model.isRecording {
                confirmsStopRecording = true
            } else {
                model.startRecording()
                if model.isRecording {
                    session.recordingStarted()
                }
            }
        }
        if soccer.canGoLive {
            smallButton(model.isLive ? "配信 停止" : "配信 開始", model.isLive ? .red : .black) {
                if model.isLive {
                    confirmsStopStream = true
                } else {
                    model.startSoccerStream()
                }
            }
        }
        smallButton("名場面") {
            showsClips = true
        }
    }

    private func label(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.callout.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.75))
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    private func homeButtons(_ match: SoccerMatch) -> some View {
        HStack(alignment: .bottom, spacing: 14) {
            if match.homeSide == .left {
                goalButton(match, .home)
                nicePlayButton()
            } else {
                nicePlayButton()
                goalButton(match, .home)
            }
        }
    }

    private func goalButton(_ match: SoccerMatch, _ team: SoccerTeam) -> some View {
        let color = team == .home ? match.homeColor : match.awayColor
        let name = team == .home ? match.homeName : match.awayName
        return VStack(spacing: 4) {
            Text(name)
                .font(.caption.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .foregroundStyle(color.needsDarkText ? .black : .white)
                .background(Capsule().fill(color.color.opacity(0.92)))
                .frame(maxWidth: 110)
            roundButton(color.color, "\(name) ゴール") {
                session.goal(team)
            } content: {
                Text("⚽")
                    .font(.system(size: 56))
            }
        }
    }

    private func nicePlayButton() -> some View {
        roundButton(.yellow, "ナイスプレー") {
            session.nicePlay()
        } content: {
            Image(systemName: "hand.thumbsup.fill")
                .font(.system(size: 36, weight: .bold))
                .foregroundStyle(.black)
        }
    }

    private func roundButton(_ color: Color,
                             _ label: String,
                             action: @escaping () -> Void,
                             @ViewBuilder content: () -> some View) -> some View
    {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            action()
        } label: {
            content()
                .frame(width: 84, height: 84)
                .background(Circle().fill(color.opacity(0.92)))
                .overlay(Circle().stroke(.white.opacity(0.85), lineWidth: 2))
                .contentShape(Circle())
        }
        .accessibilityLabel(label)
    }

    private func smallButton(_ title: String,
                             _ color: Color = .black,
                             action: @escaping () -> Void) -> some View
    {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            Text(title)
                .font(.callout.bold())
                .fixedSize()
                .padding(.horizontal, 10)
                .frame(minHeight: 44)
                .background(color.opacity(0.65))
                .foregroundStyle(.white)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }
}
