import AppKit
import SwiftUI

enum Theme: String, CaseIterable, Identifiable {
    case liquid = "Liquid Glass", frost = "Frost", bubbles = "Bubbles", pixel = "Pixel"
    case glow = "Glow", aurora = "Aurora", flip = "Flip", digital = "Digital"
    var id: String { rawValue }
}

/// The time split into the big part ("8:20") and what stands beside it ("PM"), in whichever order the Mac uses.
struct Face: Equatable {
    var main: [Character] = []
    var side = ""
    var sideFirst = false

    init(_ text: String) {
        guard let first = text.firstIndex(where: \.isWholeNumber), let last = text.lastIndex(where: \.isWholeNumber) else { side = text; return }
        // some languages write a letter in the middle, such as "20 h 20"
        main = text[first...last].filter { !$0.isWhitespace }
        let before = text[..<first].trimmingCharacters(in: .whitespaces), after = text[text.index(after: last)...].trimmingCharacters(in: .whitespaces)
        side = before.isEmpty ? after : before
        sideFirst = !before.isEmpty
    }
}

extension View {
    /// Real liquid glass on macOS 26 and later, frosted glass with a bright rim before that.
    @ViewBuilder func glass<S: Shape>(_ shape: S, tint: Color? = nil, clear: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            // painted on, because macOS drops the glass's own tint in windows that aren't in front, as the clock never is
            background { shape.fill(tint ?? .clear) }.glassEffect(clear ? .clear : .regular, in: shape)
        } else {
            background { shape.fill(tint ?? .clear) }.background(.ultraThinMaterial, in: shape)
                .overlay { shape.stroke(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0.08), .white.opacity(0.3)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1) }
        }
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
            case .frost: Frost(text: text)
            case .bubbles: Bubbles(face: face, moving: moving && !still)
            case .pixel: Pixels(face: face)
            case .glow: Glow(face: face, moving: moving && !still)
            case .aurora: Aurora(face: face, moving: moving && !still)
            case .flip: Flip(face: face)
            case .digital: Digital(face: face)
            }
        }
        .contentTransition(.numericText())
        .fixedSize()
        .accessibilityElement(children: .ignore).accessibilityLabel(text)
    }
}

/// Puts AM or PM on the side it belongs.
private struct Beside<Main: View, Side: View>: View {
    let face: Face
    var spacing: CGFloat = 16
    var alignment = VerticalAlignment.lastTextBaseline
    @ViewBuilder let main: Main
    @ViewBuilder let side: Side
    var body: some View {
        HStack(alignment: alignment, spacing: spacing) {
            if face.sideFirst { side }
            main
            if !face.side.isEmpty, !face.sideFirst { side }
        }
    }
}

// ---- liquid glass: the digits themselves are glass ----
struct Letters: Shape {
    let path: Path, size: CGSize
    init(_ text: String, size points: CGFloat, weight: NSFont.Weight) {
        let base = NSFont.systemFont(ofSize: points, weight: weight)
        let font = base.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: points) } ?? base
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, .kern: points * 0.02]))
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
        Beside(face: face, spacing: 22, alignment: .bottom) { word(String(face.main), 210, .black) } side: { word(face.side, 62, .heavy) }
            .padding(24)
    }
    private func word(_ text: String, _ points: CGFloat, _ weight: NSFont.Weight) -> some View {
        let letters = Letters(text, size: points, weight: weight)
        return Color.clear.frame(width: letters.size.width, height: letters.size.height)
            .glass(letters, clear: true)
            // light pooling inside, bright along the top left and deeper at the bottom right, like a thick drop of water
            .overlay {
                ZStack {
                    letters.fill(LinearGradient(colors: [.white.opacity(0.42), .white.opacity(0.04), .cyan.opacity(0.16)], startPoint: .top, endPoint: .bottom))
                    letters.stroke(Color(red: 0, green: 0.1, blue: 0.3).opacity(0.55), lineWidth: points / 11).blur(radius: points / 32).offset(x: -points / 60, y: -points / 40)
                    letters.stroke(.white.opacity(0.95), lineWidth: points / 16).blur(radius: points / 44).offset(x: points / 80, y: points / 50)
                }.clipShape(letters)
            }
            .overlay { letters.stroke(LinearGradient(colors: [.white, .white.opacity(0.45), .white.opacity(0.9)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: max(1, points / 110)) }
            // a shadow around it, so the time can be read on any background
            .background { letters.stroke(.black.opacity(0.3), lineWidth: points / 45).blur(radius: points / 70); letters.fill(.black.opacity(0.3)).blur(radius: points / 14).offset(y: points / 18) }
    }
}

// ---- frost: a calm pane, how the clock first looked ----
private struct Frost: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 120, weight: .semibold, design: .rounded)).monospacedDigit().lineLimit(1)
            .padding(.horizontal, 56).padding(.vertical, 24)
            .glass(RoundedRectangle(cornerRadius: 48, style: .continuous))
    }
}

// ---- bubbles: drops of colored glass that float and stick together ----
private struct Bubbles: View {
    let face: Face
    let moving: Bool
    private static let colors: [Color] = [.cyan, .blue, .purple, .pink, .orange, .mint]
    var body: some View {
        TimelineView(.animation(paused: !moving)) { time in
            let t = moving ? time.date.timeIntervalSinceReferenceDate : 0
            if #available(macOS 26.0, *) { GlassEffectContainer(spacing: 26) { row(t) } } else { row(t) }
        }.padding(24)
    }
    private func row(_ t: Double) -> some View {
        Beside(face: face, spacing: 4, alignment: .center) {
            HStack(spacing: 4) {
                ForEach(face.main.indices, id: \.self) { i in
                    let c = face.main[i], small = !c.isWholeNumber
                    drop(String(c), small ? 62 : 150, small ? 50 : 104, i).offset(y: sin(t * 1.5 + Double(i) * 1.1) * 9)
                }
            }
        } side: { drop(face.side, 92, 32, 5).offset(y: sin(t * 1.5 + 6) * 9) }
    }
    private func drop(_ s: String, _ size: CGFloat, _ font: CGFloat, _ i: Int) -> some View {
        Text(s).font(.system(size: font, weight: .heavy, design: .rounded)).minimumScaleFactor(0.5).lineLimit(1).foregroundStyle(.white)
            .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
            .frame(width: size, height: size)
            // the shine goes on before the glass, or the glass covers it
            .overlay { Ellipse().fill(LinearGradient(colors: [.white.opacity(0.6), .white.opacity(0)], startPoint: .top, endPoint: .bottom)).frame(width: size * 0.62, height: size * 0.34).offset(y: -size * 0.29).blur(radius: size / 40) }
            .overlay { Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.9), .white.opacity(0.1), .white.opacity(0.5)], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5) }
            .glass(Circle(), tint: Bubbles.colors[i % 6].opacity(0.55))
    }
}

// ---- pixel: chunky blocks ----
enum PixelFont {
    private static let known: [Character: [String]] = [
        "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."], "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "2": [".###.", "#...#", "....#", "..##.", ".#...", "#....", "#####"], "3": [".###.", "#...#", "....#", "..##.", "....#", "#...#", ".###."],
        "4": ["#...#", "#...#", "#...#", "#####", "....#", "....#", "....#"], "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
        "6": [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."], "7": ["#####", "....#", "...#.", "..#..", "..#..", "..#..", "..#.."],
        "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."], "9": [".###.", "#...#", "#...#", ".####", "....#", "....#", ".###."],
        ":": [".", ".", "#", ".", "#", ".", "."], ".": [".", ".", ".", ".", ".", ".", "#"], "h": ["#...", "#...", "#...", "###.", "#..#", "#..#", "#..#"],
        "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"], "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
        "M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"], " ": ["..", "..", "..", "..", "..", "..", ".."]]

    /// Rows of on and off blocks. Letters that aren't drawn above are made from the system font.
    static func rows(_ c: Character) -> [[Bool]] {
        if let n = c.wholeNumberValue, n < 10 { return known[Character(String(n))]!.map { $0.map { $0 == "#" } } }
        return (known[c] ?? known[Character(c.uppercased().prefix(1).description)])?.map { $0.map { $0 == "#" } } ?? drawn(c)
    }
    private static func drawn(_ c: Character) -> [[Bool]] {
        let side = 11
        var px = [UInt8](repeating: 0, count: side * side)
        guard let g = CGContext(data: &px, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0) else { return [] }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: String(c), attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .medium), .foregroundColor: NSColor.white]))
        g.textPosition = CGPoint(x: 0, y: 2)
        CTLineDraw(line, g)
        return (0..<side).map { y in (0..<side).map { px[y * side + $0] > 110 } }
    }
}

private struct Pixels: View {
    let face: Face
    var body: some View {
        Beside(face: face, spacing: 28, alignment: .bottom) { blocks(face.main, 17) } side: { blocks(Array(face.side), 7) }
            .padding(.horizontal, 48).padding(.vertical, 40)
            .glass(RoundedRectangle(cornerRadius: 10), tint: .black.opacity(0.45))
    }
    private func blocks(_ text: [Character], _ cell: CGFloat) -> some View {
        let letters = text.map(PixelFont.rows)
        let width = letters.map { CGFloat(($0.first?.count ?? 0) + 1) }.reduce(0, +) - 1, height = CGFloat(letters.map(\.count).max() ?? 0)
        return Canvas { g, _ in
            var x: CGFloat = 0
            for rows in letters {
                for (r, row) in rows.enumerated() {
                    for (c, on) in row.enumerated() where on {
                        let box = CGRect(x: (x + CGFloat(c)) * cell, y: CGFloat(r) * cell, width: cell, height: cell)
                        g.fill(Path(box.offsetBy(dx: cell * 0.45, dy: cell * 0.45)), with: .color(.black.opacity(0.55)))
                    }
                }
                x += CGFloat((rows.first?.count ?? 0) + 1)
            }
            x = 0
            for rows in letters {
                for (r, row) in rows.enumerated() {
                    for (c, on) in row.enumerated() where on {
                        let box = CGRect(x: (x + CGFloat(c)) * cell, y: CGFloat(r) * cell, width: cell, height: cell)
                        let down = Double(r) / Double(max(1, rows.count - 1))
                        g.fill(Path(box), with: .color(Color(red: 0.45 - 0.33 * down, green: 0.95 - 0.35 * down, blue: 1)))
                        // light from the top left, like a block
                        g.fill(Path(CGRect(x: box.minX, y: box.minY, width: cell, height: cell * 0.18)), with: .color(.white.opacity(0.6)))
                        g.fill(Path(CGRect(x: box.minX, y: box.minY, width: cell * 0.18, height: cell)), with: .color(.white.opacity(0.35)))
                        g.fill(Path(CGRect(x: box.minX, y: box.maxY - cell * 0.18, width: cell, height: cell * 0.18)), with: .color(.black.opacity(0.22)))
                    }
                }
                x += CGFloat((rows.first?.count ?? 0) + 1)
            }
        }.frame(width: (width + 0.5) * cell, height: (height + 0.5) * cell)
    }
}

// ---- glow: a neon sign that breathes ----
private struct Glow: View {
    let face: Face
    let moving: Bool
    var body: some View {
        TimelineView(.animation(paused: !moving)) { time in
            let breath = moving ? 0.8 + 0.2 * sin(time.date.timeIntervalSinceReferenceDate * 2.2) : 1
            Beside(face: face, spacing: 24, alignment: .bottom) { tube(String(face.main), 170, breath, Color(red: 0.1, green: 0.55, blue: 1)) }
                side: { tube(face.side, 52, breath, Color(red: 1, green: 0.2, blue: 0.75)) }
        }
        .padding(.horizontal, 62).padding(.vertical, 50)
        .glass(RoundedRectangle(cornerRadius: 56, style: .continuous), tint: .black.opacity(0.6))
    }
    private func tube(_ text: String, _ points: CGFloat, _ breath: Double, _ color: Color) -> some View {
        let letters = Letters(text, size: points, weight: .light), width = points / 26
        return ZStack {
            letters.stroke(color, lineWidth: width * 3).blur(radius: points / 6).opacity(breath)
            letters.stroke(color, lineWidth: width * 2.2).blur(radius: points / 18).opacity(breath)
            letters.fill(color)
            letters.stroke(color, lineWidth: width)
            letters.fill(.white).blur(radius: 1)
        }.frame(width: letters.size.width, height: letters.size.height)
    }
}

// ---- aurora: slow northern lights behind glass, showing through the digits ----
private struct Aurora: View {
    let face: Face
    let moving: Bool
    private static let lights: [Color] = [Color(red: 0.2, green: 1, blue: 0.7), Color(red: 0.15, green: 0.6, blue: 1), Color(red: 0.65, green: 0.35, blue: 1), Color(red: 1, green: 0.4, blue: 0.75), Color(red: 0.2, green: 0.95, blue: 1)]
    var body: some View {
        let words = Beside(face: face, spacing: 20) {
            Text(String(face.main)).font(.system(size: 170, weight: .black, design: .rounded)).monospacedDigit()
        } side: { Text(face.side).font(.system(size: 54, weight: .black, design: .rounded)) }.lineLimit(1)
        words.foregroundStyle(.clear)
            .overlay { sky.mask { words } }
            .background { sky.mask { words }.blur(radius: 30).opacity(0.75) }
            .padding(.horizontal, 60).padding(.vertical, 18)
            .glass(RoundedRectangle(cornerRadius: 64, style: .continuous), tint: .black.opacity(0.3))
    }
    private var sky: some View {
        TimelineView(.animation(paused: !moving)) { time in
            let t = moving ? time.date.timeIntervalSinceReferenceDate * 0.7 : 0
            GeometryReader { g in
                ZStack {
                    Aurora.lights[1]
                    ForEach(Aurora.lights.indices, id: \.self) { i in
                        let a = Double(i) * 1.3
                        Circle().fill(Aurora.lights[i]).frame(width: g.size.width * 0.42)
                            .position(x: g.size.width * (0.5 + 0.48 * sin(t * (0.5 + 0.11 * Double(i)) + a * 1.7)), y: g.size.height * (0.5 + 0.5 * cos(t * 0.6 + a)))
                    }
                }.blur(radius: 34).clipped()
            }
        }
    }
}

// ---- flip: glass cards that turn over with the minute ----
private struct Turn: ViewModifier {
    let angle: Double
    func body(content: Content) -> some View { content.rotation3DEffect(.degrees(angle), axis: (x: 1, y: 0, z: 0), perspective: 0.4).opacity(abs(angle) > 85 ? 0 : 1) }
}

private struct Flip: View {
    let face: Face
    var body: some View {
        Beside(face: face, spacing: 14, alignment: .bottom) {
            HStack(spacing: 10) {
                ForEach(face.main.indices, id: \.self) { i in
                    let c = face.main[i]
                    if c.isWholeNumber { card(c) } else {
                        Text(String(c)).font(.system(size: 110, weight: .bold, design: .rounded)).foregroundStyle(.white).shadow(color: .black.opacity(0.7), radius: 5).shadow(color: .black.opacity(0.5), radius: 12)
                    }
                }
            }
        } side: {
            Text(face.side).font(.system(size: 34, weight: .heavy)).foregroundStyle(.white).padding(.horizontal, 16).padding(.vertical, 10)
                .glass(RoundedRectangle(cornerRadius: 14, style: .continuous), tint: .black.opacity(0.5))
        }.padding(20)
    }
    private func card(_ c: Character) -> some View {
        let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        return ZStack {
            Text(String(c)).font(.system(size: 168, weight: .bold).width(.condensed)).monospacedDigit().foregroundStyle(.white)
                .id(c).transition(.asymmetric(insertion: .modifier(active: Turn(angle: 90), identity: Turn(angle: 0)), removal: .modifier(active: Turn(angle: -90), identity: Turn(angle: 0))))
        }
        .frame(width: 132, height: 200)
        .overlay(alignment: .top) { LinearGradient(colors: [.white.opacity(0.16), .white.opacity(0.03)], startPoint: .top, endPoint: .bottom).frame(height: 99) }
        .overlay { Rectangle().fill(.black.opacity(0.7)).frame(height: 3) }
        .clipShape(shape)
        .glass(shape, tint: .black.opacity(0.55))
    }
}

// ---- digital: lit segments, like an alarm clock ----
private struct Digital: View {
    let face: Face
    private static let lit = Color(red: 0.25, green: 1, blue: 0.6)
    /// Which of the seven are on: top, top right, bottom right, bottom, bottom left, top left, middle.
    private static let on: [[Int]] = [[0, 1, 2, 3, 4, 5], [1, 2], [0, 1, 6, 4, 3], [0, 1, 6, 2, 3], [5, 6, 1, 2], [0, 5, 6, 2, 3], [0, 5, 4, 3, 2, 6], [0, 1, 2], [0, 1, 2, 3, 4, 5, 6], [0, 1, 2, 3, 5, 6]]
    var body: some View {
        Beside(face: face, spacing: 22, alignment: .bottom) {
            HStack(spacing: 20) {
                ForEach(face.main.indices, id: \.self) { i in
                    let c = face.main[i]
                    if let n = c.wholeNumberValue, n < 10 { segments(Set(Digital.on[n])) }
                    else if c == "h" { segments([5, 4, 6, 2]) }
                    else { VStack(spacing: 44) { if c == ":" { dot }; dot }.frame(height: 170, alignment: c == ":" ? .center : .bottom) }
                }
            }
        } side: { Text(face.side).font(.system(size: 34, weight: .heavy, design: .monospaced)).foregroundStyle(Digital.lit).shadow(color: Digital.lit.opacity(0.8), radius: 10) }
        .padding(.horizontal, 50).padding(.vertical, 40)
        .glass(RoundedRectangle(cornerRadius: 34, style: .continuous), tint: .black.opacity(0.7))
    }
    private var dot: some View { Circle().fill(Digital.lit).frame(width: 20, height: 20).shadow(color: Digital.lit.opacity(0.8), radius: 10) }
    private func segments(_ on: Set<Int>) -> some View {
        ZStack {
            ForEach(0..<7) { i in
                Segment(place: i).fill(on.contains(i) ? Digital.lit : .white.opacity(0.06)).shadow(color: on.contains(i) ? Digital.lit.opacity(0.75) : .clear, radius: 10)
            }
        }.frame(width: 96, height: 170)
    }
    private struct Segment: Shape {
        let place: Int
        func path(in r: CGRect) -> Path {
            let w: CGFloat = 18, h = w / 2, gap: CGFloat = 2.5
            let left = r.minX + h, right = r.maxX - h, top = r.minY + h, middle = r.midY, bottom = r.maxY - h
            let ends: (CGPoint, CGPoint) = switch place {
            case 0: (CGPoint(x: left, y: top), CGPoint(x: right, y: top))
            case 1: (CGPoint(x: right, y: top), CGPoint(x: right, y: middle))
            case 2: (CGPoint(x: right, y: middle), CGPoint(x: right, y: bottom))
            case 3: (CGPoint(x: left, y: bottom), CGPoint(x: right, y: bottom))
            case 4: (CGPoint(x: left, y: middle), CGPoint(x: left, y: bottom))
            case 5: (CGPoint(x: left, y: top), CGPoint(x: left, y: middle))
            default: (CGPoint(x: left, y: middle), CGPoint(x: right, y: middle))
            }
            let (a, b) = ends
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
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Pick your time").font(.system(size: 30, weight: .heavy, design: .rounded))
                Text("Then move your mouse to the bottom right corner to see it.").font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.75))
            }.padding(.leading, 6)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(270), spacing: 16), count: 2), spacing: 16) {
                ForEach(Theme.allCases) { theme in Tile(theme: theme, clock: clock) }
            }
        }
        .foregroundStyle(.white).padding(.horizontal, 28).padding(.top, 48).padding(.bottom, 28)
        .background { Color.black.ignoresSafeArea() }.preferredColorScheme(.dark)
    }
}

private struct Tile: View {
    let theme: Theme
    @ObservedObject var clock: Clock
    var body: some View {
        let on = clock.theme == theme, shape = RoundedRectangle(cornerRadius: 26, style: .continuous)
        Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { clock.theme = theme } } label: {
            ZStack(alignment: .bottomLeading) {
                Backdrop()
                ThemedTime(theme: theme, text: clock.text, moving: clock.picking).scaleEffect(0.3).frame(width: 270, height: 118).offset(y: -20)
                HStack(spacing: 6) {
                    if on { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color(red: 0.3, green: 0.75, blue: 1)) }
                    Text(theme.rawValue)
                }.font(.system(size: 13, weight: .bold, design: .rounded)).padding(12)
            }
            .frame(width: 270, height: 136).clipShape(shape)
            .overlay { shape.strokeBorder(on ? Color(red: 0.3, green: 0.75, blue: 1) : .white.opacity(0.12), lineWidth: on ? 3 : 1) }
            .contentShape(shape)
        }
        .buttonStyle(Squish()).accessibilityLabel(theme.rawValue).accessibilityAddTraits(on ? .isSelected : [])
    }
}

private struct Squish: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.95 : 1).animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Something colorful for the glass to bend.
private struct Backdrop: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.05, green: 0.12, blue: 0.4), Color(red: 0.03, green: 0.05, blue: 0.14)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(Color(red: 0.1, green: 0.55, blue: 1)).frame(width: 130).offset(x: -80, y: -40).blur(radius: 24)
            Circle().fill(Color(red: 0.5, green: 0.3, blue: 1)).frame(width: 110).offset(x: 90, y: 30).blur(radius: 26)
        }
    }
}
