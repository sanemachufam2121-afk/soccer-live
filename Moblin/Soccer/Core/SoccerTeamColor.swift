enum SoccerTeamColor: String, Codable, CaseIterable {
    case red
    case blue
    case navy
    case sky
    case green
    case yellow
    case orange
    case maroon
    case purple
    case pink
    case white
    case black

    var label: String {
        switch self {
        case .red:
            "赤"
        case .blue:
            "青"
        case .navy:
            "紺"
        case .sky:
            "水色"
        case .green:
            "緑"
        case .yellow:
            "黄"
        case .orange:
            "オレンジ"
        case .maroon:
            "えんじ"
        case .purple:
            "紫"
        case .pink:
            "ピンク"
        case .white:
            "白"
        case .black:
            "黒"
        }
    }

    var components: (red: Int, green: Int, blue: Int) {
        switch self {
        case .red:
            (210, 30, 40)
        case .blue:
            (20, 80, 200)
        case .navy:
            (16, 32, 84)
        case .sky:
            (90, 185, 235)
        case .green:
            (0, 130, 65)
        case .yellow:
            (250, 210, 0)
        case .orange:
            (245, 135, 30)
        case .maroon:
            (120, 20, 45)
        case .purple:
            (105, 45, 155)
        case .pink:
            (245, 125, 170)
        case .white:
            (245, 245, 245)
        case .black:
            (28, 28, 30)
        }
    }

    var needsDarkText: Bool {
        let (red, green, blue) = components
        return needsDarkTextOn(red: red, green: green, blue: blue)
    }
}

func needsDarkTextOn(red: Int, green: Int, blue: Int) -> Bool {
    red * 299 + green * 587 + blue * 114 > 150_000
}
