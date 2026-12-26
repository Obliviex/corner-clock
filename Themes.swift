import AppKit
import SwiftUI

enum Theme: String, CaseIterable, Identifiable {
    case liquid = "Liquid Glass", frost = "Frost", bubbles = "Bubbles", pixel = "Pixel"
    case glow = "Glow", aurora = "Aurora", flip = "Flip", digital = "Digital"
    var id: String { rawValue }
}

/// Hours and minutes. AM and PM are left out, as on the Lock Screen, and every language gets the same colon.
struct Face: Equatable {
    let hours: String, minutes: String
    init(_ text: String) {
        let parts = text.split { !$0.isWholeNumber }.map(String.init)
        hours = parts.first ?? ""
        minutes = parts.count > 1 ? parts[1] : ""
    }
    var text: String { "\(hours):\(minutes)" }
}

enum Type {
    /// San Francisco, with the colon raised to sit in the middle of the digits.
    static func font(_ size: CGFloat, _ weight: NSFont.Weight, _ width: NSFont.Width = .standard, rounded: Bool = false) -> NSFont {
        var d = NSFont.systemFont(ofSize: size, weight: weight, width: width).fontDescriptor
        if rounded { d = NSFont.systemFont(ofSize: size, weight: weight).fontDescriptor.withDesign(.rounded) ?? d }
        d = d.addingAttributes([.featureSettings: [[NSFontDescriptor.FeatureKey.typeIdentifier: kCaseSensitiveLayoutType, .selectorIdentifier: kCaseSensitiveLayoutOnSelector]]])
        return NSFont(descriptor: d, size: size) ?? .systemFont(ofSize: size, weight: weight)
    }
}

extension View {
    /// Liquid glass on macOS 26 and later, frosted glass with a fine edge before that.
    @ViewBuilder func glass<S: Shape>(_ shape: S, tint: Color? = nil, clear: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            glassEffect((clear ? Glass.clear : .regular).tint(tint), in: shape)
        } else {
            background { shape.fill(tint ?? .clear) }.background(.ultraThinMaterial, in: shape).overlay { shape.stroke(.white.opacity(0.25), lineWidth: 0.5) }
        }
    }
    /// The dark pane several themes share: same shape, same margins, a hairline of light around it.
    func pane(_ fill: some ShapeStyle) -> some View {
        let shape = RoundedRectangle(cornerRadius: 60, style: .continuous)
        return padding(.horizontal, 60).frame(height: 236)
            .background { shape.fill(fill) }
            .overlay { shape.strokeBorder(.white.opacity(0.14), lineWidth: 1) }
            .shadow(color: .black.opacity(0.28), radius: 30, y: 14)
    }
}

/// The time in one theme, at full size. `moving` is off while nobody can see it.
struct ThemedTime: View {
    let theme: Theme
    let text: String
    var moving = true
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let face = Face(text)
        Group {
            switch theme {
            case .liquid: Liquid(face: face)
            case .frost:
                Text(face.text).font(Font(Type.font(156, .semibold))).foregroundStyle(.white)
                    .padding(.horizontal, 60).frame(height: 236).glass(RoundedRectangle(cornerRadius: 60, style: .continuous))
            case .bubbles: Bubbles(face: face, moving: moving && !still)
            case .pixel: Pixels(face: face)
            case .glow: Glow(face: face, moving: moving && !still)
            case .aurora: Aurora(face: face, moving: moving && !still)
            case .flip: Flip(face: face)
            case .digital: Digital(face: face)
            }
        }
        .lineLimit(1)
        .contentTransition(.numericText())
        .fixedSize()
        .accessibilityElement(children: .ignore).accessibilityLabel(text)
    }
}

// ---- liquid glass: the digits themselves are glass, and nothing else is there ----
struct Letters: Shape {
    let path: Path, size: CGSize
    init(_ text: String, _ font: NSFont) {
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        let all = CGMutablePath()
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let n = CTRunGetGlyphCount(run), used = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] as! CTFont
            var glyphs = [CGGlyph](repeating: 0, count: n), spots = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(), &glyphs); CTRunGetPositions(run, CFRange(), &spots)
            for (g, p) in zip(glyphs, spots) {
                if let shape = CTFontCreatePathForGlyph(used, g, nil) { all.addPath(shape, transform: CGAffineTransform(translationX: p.x, y: p.y)) }
            }
        }
        // letters count up from the baseline, screens count down from the top
        let box = all.isEmpty ? .zero : all.boundingBoxOfPath
        path = Path(all).applying(CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: -box.minX, ty: box.maxY))
        size = box.size
    }
    func path(in r: CGRect) -> Path { path.offsetBy(dx: r.midX - size.width / 2, dy: r.midY - size.height / 2) }
}

private struct Liquid: View {
    let face: Face
    var body: some View {
        let letters = Letters(face.text, Type.font(290, .semibold, .condensed))
        Color.clear.frame(width: letters.size.width, height: letters.size.height).glass(letters, tint: .white.opacity(0.36)).padding(20)
    }
}

// ---- bubbles: clear drops that drift and join ----
private struct Bubbles: View {
    let face: Face
    let moving: Bool
    var body: some View {
        TimelineView(.animation(paused: !moving)) { time in
            let t = moving ? time.date.timeIntervalSinceReferenceDate : 0
            if #available(macOS 26.0, *) { GlassEffectContainer(spacing: 22) { row(t) } } else { row(t) }
        }.padding(20)
    }
    private func row(_ t: Double) -> some View {
        HStack(spacing: 18) {
            group(face.hours, t, 0)
            VStack(spacing: 30) { ForEach(0..<2) { i in Color.clear.frame(width: 26, height: 26).glass(Circle(), tint: .white.opacity(0.35)).offset(y: drift(t, 2.5 + Double(i) * 0.4)) } }
            group(face.minutes, t, 4)
        }
    }
    private func group(_ digits: String, _ t: Double, _ first: Double) -> some View {
        HStack(spacing: -4) {
            ForEach(Array(digits.enumerated()), id: \.offset) { i, c in
                Text(String(c)).font(Font(Type.font(112, .semibold, rounded: true))).foregroundStyle(.white)
                    .frame(width: 168, height: 168).glass(Circle()).offset(y: drift(t, first + Double(i) * 1.2))
            }
        }
    }
    private func drift(_ t: Double, _ phase: Double) -> Double { sin(t * 0.9 + phase) * 5 }
}

// ---- pixel: a bitmap face with two-pixel strokes, perfectly flat ----
enum PixelFont {
    private static let rows: [[String]] = [
        [".#####.", "#######", "##...##", "##...##", "##...##", "##...##", "##...##", "##...##", "##...##", "#######", ".#####."],
        ["..##", ".###", "####", "..##", "..##", "..##", "..##", "..##", "..##", "..##", "..##"],
        [".#####.", "#######", "##...##", ".....##", "....###", "...###.", "..###..", ".###...", "###....", "#######", "#######"],
        [".#####.", "#######", "##...##", ".....##", "..#####", "..####.", ".....##", ".....##", "##...##", "#######", ".#####."],
        ["....###", "...####", "..##.##", ".##..##", "##...##", "##...##", "#######", "#######", ".....##", ".....##", ".....##"],
        ["#######", "#######", "##.....", "##.....", "######.", "#######", ".....##", ".....##", "##...##", "#######", ".#####."],
        [".#####.", "#######", "##.....", "##.....", "######.", "#######", "##...##", "##...##", "##...##", "#######", ".#####."],
        ["#######", "#######", ".....##", ".....##", "....##.", "....##.", "...##..", "...##..", "..##...", "..##...", "..##..."],
        [".#####.", "#######", "##...##", "##...##", ".#####.", "#######", "##...##", "##...##", "##...##", "#######", ".#####."],
        [".#####.", "#######", "##...##", "##...##", "##...##", "#######", ".######", ".....##", ".....##", "#######", ".#####."]]
    private static let colon = ["..", "..", "##", "##", "..", "..", "..", "##", "##", "..", ".."]
    static func glyph(_ c: Character) -> [String] { c.wholeNumberValue.flatMap { $0 < 10 ? rows[$0] : nil } ?? colon }
}

private struct PixelShape: Shape {
    let text: String
    static let height = 11
    var width: Int { text.map { PixelFont.glyph($0)[0].count + 2 }.reduce(-2, +) }
    func path(in r: CGRect) -> Path {
        let cell = r.height / CGFloat(PixelShape.height)
        var p = Path(), x = 0
        for c in text {
            let rows = PixelFont.glyph(c)
            for (y, row) in rows.enumerated() { for (i, on) in row.enumerated() where on == "#" { p.addRect(CGRect(x: r.minX + CGFloat(x + i) * cell, y: r.minY + CGFloat(y) * cell, width: cell, height: cell)) } }
            x += rows[0].count + 2
        }
        return p
    }
}

private struct Pixels: View {
    let face: Face
    var body: some View {
        let shape = PixelShape(text: face.text)
        shape.fill(.white, style: FillStyle(antialiased: false)).frame(width: CGFloat(shape.width) * 11, height: 121)
            .pane(Color(red: 0.05, green: 0.05, blue: 0.06))
    }
}

// ---- glow: thin light in a dark room ----
private struct Glow: View {
    let face: Face
    let moving: Bool
    var body: some View {
        TimelineView(.animation(paused: !moving)) { time in
            let breath = moving ? 0.86 + 0.14 * sin(time.date.timeIntervalSinceReferenceDate * 1.3) : 1
            let light = Color(red: 0.2, green: 0.5, blue: 1), digits = Text(face.text).font(Font(Type.font(156, .thin)))
            ZStack {
                digits.foregroundStyle(light).blur(radius: 34).opacity(breath)
                digits.foregroundStyle(light).blur(radius: 10).opacity(breath)
                digits.foregroundStyle(Color(red: 0.95, green: 0.975, blue: 1))
            }
        }.pane(Color(red: 0.02, green: 0.025, blue: 0.045))
    }
}

// ---- aurora: slow northern lights inside the digits, on a pane of glass ----
private struct Aurora: View {
    let face: Face
    let moving: Bool
    var body: some View {
        let digits = Text(face.text).font(Font(Type.font(164, .bold, rounded: true)))
        digits.foregroundStyle(.clear).overlay { sky.mask { digits } }
            .shadow(color: .black.opacity(0.16), radius: 8, y: 3)
            .padding(.horizontal, 60).frame(height: 236).glass(RoundedRectangle(cornerRadius: 60, style: .continuous))
    }
    private static func c(_ hex: Int) -> Color { Color(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
    private static let colors = [0x7DFFD6, 0x6FE3FF, 0x9CC2FF, 0x8CF5FF, 0xB4B0FF, 0xE3A6FF, 0xA9C4FF, 0xF2A8F0, 0xFFB3D4].map(c)
    private static func sway(_ t: Double, _ base: Double, _ speed: Double, _ phase: Double, _ reach: Double = 0.16) -> Float { Float(base + sin(t * speed + phase) * reach) }
    @ViewBuilder private var sky: some View {
        if #available(macOS 15.0, *) {
            TimelineView(.animation(paused: !moving)) { time in
                let t = moving ? time.date.timeIntervalSinceReferenceDate * 0.45 : 0
                MeshGradient(width: 3, height: 3, points: [[0, 0], [Aurora.sway(t, 0.5, 1.1, 0), 0], [1, 0], [0, Aurora.sway(t, 0.5, 0.9, 2)], [Aurora.sway(t, 0.5, 1, 4, 0.24), Aurora.sway(t, 0.5, 1.3, 1, 0.24)], [1, Aurora.sway(t, 0.5, 1.2, 3)], [0, 1], [Aurora.sway(t, 0.5, 0.8, 5), 1], [1, 1]], colors: Aurora.colors)
            }
        } else { LinearGradient(colors: [Aurora.colors[0], Aurora.colors[4], Aurora.colors[7]], startPoint: .topLeading, endPoint: .bottomTrailing) }
    }
}

// ---- flip: two cards, hours and minutes ----
private struct Turn: ViewModifier {
    let angle: Double
    func body(content: Content) -> some View { content.rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0), perspective: 0.35).opacity(abs(angle) > 85 ? 0 : 1) }
}

private struct Flip: View {
    let face: Face
    var body: some View { HStack(spacing: 14) { card(face.hours); card(face.minutes) }.shadow(color: .black.opacity(0.3), radius: 30, y: 14) }
    private func card(_ digits: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: 44, style: .continuous)
        return ZStack {
            VStack(spacing: 0) { Color(white: 0.145); Color(white: 0.115) }
            Text(digits).font(Font(Type.font(214, .bold, .condensed))).foregroundStyle(Color(white: 0.96))
                .id(digits).transition(.asymmetric(insertion: .modifier(active: Turn(angle: 90), identity: Turn(angle: 0)), removal: .modifier(active: Turn(angle: -90), identity: Turn(angle: 0))))
            Color(white: 0.04).frame(height: 3)
        }
        .frame(width: 252, height: 236).clipShape(shape)
        .overlay { shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.2), .white.opacity(0.04)], startPoint: .top, endPoint: .bottom), lineWidth: 1) }
    }
}

// ---- digital: slim segments in the soft red that is easy on the eyes at night ----
private struct Digital: View {
    let face: Face
    private static let lit = Color(red: 1, green: 0.27, blue: 0.23)
    /// Which of the seven are on: top, top right, bottom right, bottom, bottom left, top left, middle.
    private static let on: [[Int]] = [[0, 1, 2, 3, 4, 5], [1, 2], [0, 1, 6, 4, 3], [0, 1, 6, 2, 3], [5, 6, 1, 2], [0, 5, 6, 2, 3], [0, 5, 4, 3, 2, 6], [0, 1, 2], [0, 1, 2, 3, 4, 5, 6], [0, 1, 2, 3, 5, 6]]
    var body: some View {
        HStack(spacing: 24) {
            group(face.hours)
            VStack(spacing: 38) { ForEach(0..<2) { _ in Circle().fill(Digital.lit).frame(width: 13, height: 13) } }
            group(face.minutes)
        }
        .transformEffect(CGAffineTransform(a: 1, b: 0, c: -0.09, d: 1, tx: 6, ty: 0))
        .pane(Color(red: 0.03, green: 0.025, blue: 0.03))
    }
    private func group(_ digits: String) -> some View {
        HStack(spacing: 24) {
            ForEach(Array(digits.enumerated()), id: \.offset) { _, c in
                let on = Digital.on[min(9, c.wholeNumberValue ?? 0)]
                ZStack { ForEach(0..<7) { i in Segment(place: i).fill(on.contains(i) ? Digital.lit : .white.opacity(0.045)) } }.frame(width: 78, height: 138)
            }
        }
    }
    private struct Segment: Shape {
        let place: Int
        func path(in r: CGRect) -> Path {
            let h: CGFloat = 5.5, gap: CGFloat = 1.6
            let left = r.minX + h, right = r.maxX - h, top = r.minY + h, middle = r.midY, bottom = r.maxY - h
            let (a, b): (CGPoint, CGPoint) = switch place {
            case 0: (CGPoint(x: left, y: top), CGPoint(x: right, y: top))
            case 1: (CGPoint(x: right, y: top), CGPoint(x: right, y: middle))
            case 2: (CGPoint(x: right, y: middle), CGPoint(x: right, y: bottom))
            case 3: (CGPoint(x: left, y: bottom), CGPoint(x: right, y: bottom))
            case 4: (CGPoint(x: left, y: middle), CGPoint(x: left, y: bottom))
            case 5: (CGPoint(x: left, y: top), CGPoint(x: left, y: middle))
            default: (CGPoint(x: left, y: middle), CGPoint(x: right, y: middle))
            }
            return Path {
                if a.y == b.y {
                    $0.addLines([CGPoint(x: a.x + gap, y: a.y), CGPoint(x: a.x + h + gap, y: a.y - h), CGPoint(x: b.x - h - gap, y: a.y - h), CGPoint(x: b.x - gap, y: a.y), CGPoint(x: b.x - h - gap, y: a.y + h), CGPoint(x: a.x + h + gap, y: a.y + h)])
                } else {
                    $0.addLines([CGPoint(x: a.x, y: a.y + gap), CGPoint(x: a.x + h, y: a.y + h + gap), CGPoint(x: a.x + h, y: b.y - h - gap), CGPoint(x: a.x, y: b.y - gap), CGPoint(x: a.x - h, y: b.y - h - gap), CGPoint(x: a.x - h, y: a.y + h + gap)])
                }
                $0.closeSubpath()
            }
        }
    }
}

// ---- choosing one ----
struct ThemePicker: View {
    @ObservedObject var clock: Clock
    var body: some View {
        VStack(spacing: 24) {
            Text("Themes").font(.system(size: 13, weight: .semibold))
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(236), spacing: 20), count: 2), spacing: 18) {
                ForEach(Theme.allCases) { theme in Tile(theme: theme, clock: clock) }
            }
        }
        .padding(.horizontal, 28).padding(.top, 8).padding(.bottom, 26)
        .background { Color(white: 0.09).ignoresSafeArea() }.preferredColorScheme(.dark)
    }
}

private struct Tile: View {
    let theme: Theme
    @ObservedObject var clock: Clock
    var body: some View {
        let on = clock.theme == theme, shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        Button { withAnimation(.snappy(duration: 0.25)) { clock.theme = theme } } label: {
            VStack(spacing: 8) {
                ZStack {
                    Backdrop()
                    ThemedTime(theme: theme, text: clock.text, moving: clock.picking).scaleEffect(0.29).frame(width: 236, height: 132)
                }
                .frame(width: 236, height: 132).clipShape(shape)
                .overlay { shape.strokeBorder(.white.opacity(0.1), lineWidth: 1) }
                .padding(4)
                .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.accentColor, lineWidth: 3).opacity(on ? 1 : 0) }
                .padding(-4)
                Text(theme.rawValue).font(.system(size: 12, weight: on ? .semibold : .regular)).foregroundStyle(on ? .primary : .secondary)
            }.contentShape(Rectangle())
        }
        .buttonStyle(Press()).accessibilityLabel(theme.rawValue).accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.97 : 1).animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

/// A quiet wallpaper for the glass to bend.
private struct Backdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.16, green: 0.33, blue: 0.62), Color(red: 0.36, green: 0.50, blue: 0.72), Color(red: 0.70, green: 0.62, blue: 0.70)], startPoint: .top, endPoint: .bottom)
            Ellipse().fill(Color(red: 0.12, green: 0.22, blue: 0.42)).frame(width: 330, height: 120).offset(x: -60, y: 74).blur(radius: 7)
            Ellipse().fill(Color(red: 0.08, green: 0.15, blue: 0.31)).frame(width: 320, height: 90).offset(x: 80, y: 80).blur(radius: 3)
        }
    }
}
