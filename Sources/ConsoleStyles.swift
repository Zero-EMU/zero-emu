import SwiftUI

// The app's looks (round 33). The console was drawn one way: its shell in
// the chosen colour, dark keys, glass over the screens. Three more looks
// draw the same console — the same parts in the same places, pressed, slid
// and read the same way — in another material:
//
//   彩铅  white drawing paper, graphite outlines, a patch of coloured
//         pencil under each of A B X Y;
//   玻璃  a pale cool body, keys of glass, everything in one ink;
//   白    a white body, white keys, black line icons.
//
// A part asks which look is in use (CurrentStyle) and draws itself that
// way; no layout changes. The pencil's texture is three pictures of
// FoldArc's own making in the asset catalogue (a patch of hatching, a
// shadow of it, a tile of paper): a script drew them, pencil strokes over a
// paper's grain; no photograph, nobody else's artwork.

/// One of the app's looks. The raw value is stored in UserDefaults
/// (`FoldArc.style`).
enum AppStyle: String, CaseIterable, Identifiable, Sendable {
    /// 复古: the console as it was drawn before there were looks (its
    /// 机身配色 with it).
    case retro
    case pencil
    case glass
    case white
    var id: String { rawValue }
    static let defaultsKey = "FoldArc.style"
    /// The look of a first start: 彩铅 (a part not drawn in the looks yet
    /// keeps the first drawing meanwhile).
    static let first = AppStyle.pencil
    static var stored: AppStyle {
        UserDefaults.standard.string(forKey: defaultsKey).flatMap(AppStyle.init(rawValue:)) ?? first
    }
    /// Draws the console its own way (the first drawing keeps the shell's
    /// colours and the dark keys).
    var isDrawn: Bool { self != .retro }
    /// Its name in 系统设置 › 风格.
    var title: String {
        switch self {
        case .retro: return String(localized: "复古")
        case .pencil: return String(localized: "彩铅")
        case .glass: return String(localized: "玻璃")
        case .white: return String(localized: "白")
        }
    }
    /// Letters, icons and outlines; nil: the shell's own.
    var ink: Color? {
        switch self {
        case .retro: return nil
        case .pencil: return StylePaint.graphite
        case .glass: return Color(shellRGB: 0x1D1D1F)
        case .white: return Color.black
        }
    }
    /// The names printed beside the keys; nil: the shell's own.
    var legend: Color? {
        switch self {
        case .retro: return nil
        case .pencil: return Color(shellRGB: 0x4A4F58)
        case .glass: return Color(shellRGB: 0x515A66)
        case .white: return Color(shellRGB: 0x5C5C5C)
        }
    }
    /// The body's colour where nothing else is drawn (round the two halves
    /// of a folding console); nil: the shell's own.
    var ground: Color? {
        switch self {
        case .retro: return nil
        case .pencil: return StylePaint.paper
        case .glass: return Color(shellRGB: 0xEEF1F5)
        case .white: return Color(shellRGB: 0xFAFAFA)
        }
    }
    /// The weight of a key's letter.
    var letterWeight: Font.Weight {
        switch self {
        case .pencil: return .bold
        case .glass: return .semibold
        case .white, .retro: return .medium
        }
    }
    /// A hairline on the body (the fold of an iPhone with no hinge).
    var rule: Color {
        switch self {
        case .retro: return Color.black.opacity(0.5)
        case .pencil: return StylePaint.graphite.opacity(0.3)
        case .glass: return StylePaint.navy.opacity(0.10)
        case .white: return Color.black.opacity(0.08)
        }
    }
}

/// The three looks' colours.
enum StylePaint {
    static let paper = Color(shellRGB: 0xFDFDFC)
    static let graphite = Color(shellRGB: 0x33363D)
    /// Graphite laid on lightly: between a screen's two lines.
    static let graphiteWash = Color(shellRGB: 0xE2E6EB)
    /// A patch of it: a stick's top, the cross's middle.
    static let graphitePatch = Color(shellRGB: 0xD5DBE3)
    static let pencilShadow = Color(shellRGB: 0x6F7580)
    /// The box of pencils.
    static let blue = Color(shellRGB: 0x2F8FE6)
    static let green = Color(shellRGB: 0x3FB36B)
    static let red = Color(shellRGB: 0xF0684F)
    static let yellow = Color(shellRGB: 0xF4C430)
    /// 玻璃's one colour, and the dark its hairlines and shadows are made of.
    static let accent = Color(shellRGB: 0x005F80)
    static let navy = Color(.sRGB, red: 15.0 / 255, green: 25.0 / 255, blue: 45.0 / 255, opacity: 1)
    /// 玻璃's ground: a pale cool grey, deeper toward the foot.
    static let glassGround = Color(shellRGB: 0xF6F8FA)
    static let glassGroundDeep = Color(shellRGB: 0xE7EBEF)
    /// 白's ground: one white, not quite paper-white.
    static let whiteGround = Color(shellRGB: 0xFAFAFA)
    /// 玻璃's and 白's screen rims.
    static let glassRim = Color(shellRGB: 0x16181B)
    static let whiteRim = Color(shellRGB: 0x0B0B0C)
    /// The power light, on.
    static let lightOn = Color(shellRGB: 0x34C759)
}

extension PadButton {
    /// The pencil under each of A B X Y, and how its patch is turned.
    var pencil: (colour: Color, turn: Double)? {
        switch self {
        case .x: return (StylePaint.blue, 10)
        case .y: return (StylePaint.green, -20)
        case .a: return (StylePaint.red, 24)
        case .b: return (StylePaint.yellow, -8)
        default: return nil
        }
    }
}

// MARK: - Which look

private struct StyleLockKey: EnvironmentKey {
    static let defaultValue: AppStyle? = nil
}
extension EnvironmentValues {
    /// A look held for everything under a view, whatever is stored: a page
    /// still drawn one way keeps the console on it as it was.
    var styleLock: AppStyle? {
        get { self[StyleLockKey.self] }
        set { self[StyleLockKey.self] = newValue }
    }
}

/// The look in use where a view is: the stored one, unless something above
/// it holds another (`styleLock`). The view is drawn again when it changes.
@propertyWrapper struct CurrentStyle: DynamicProperty {
    @AppStorage(AppStyle.defaultsKey) private var stored = AppStyle.first.rawValue
    @Environment(\.styleLock) private var lock
    init() {}
    var wrappedValue: AppStyle { lock ?? AppStyle(rawValue: stored) ?? AppStyle.first }
}

private struct WholeConsoleArtKey: EnvironmentKey {
    static let defaultValue = false
}
extension EnvironmentValues {
    /// The console is drawn whole, as the library's lies flat on its page (掌机模式 · 整台 on an iPad): 彩铅's
    /// parts are the model's there — plastic with a line round each (ModelPaint) — not outlines on paper.
    var wholeConsoleArt: Bool {
        get { self[WholeConsoleArtKey.self] }
        set { self[WholeConsoleArtKey.self] = newValue }
    }
}

// MARK: - 彩铅

/// An outline as a hand draws one: each corner an arc of its own width and
/// height, none quite like the next.
struct SketchShape: Shape {
    /// Each corner's reach across and down, clockwise from the top left;
    /// parts of the width and the height when `relative`.
    var across: [Double]
    var down: [Double]
    var relative = false

    /// A circle, nearly.
    static var round: SketchShape {
        SketchShape(across: [0.48, 0.52, 0.50, 0.50], down: [0.52, 0.48, 0.52, 0.48], relative: true)
    }
    /// A bar with corners of about `radius`.
    static func rounded(_ radius: Double) -> SketchShape {
        SketchShape(across: [radius - 1, radius + 1, radius - 2, radius + 2].map { max(1, $0) },
                    down: [radius + 1, radius - 2, radius + 2, radius - 1].map { max(1, $0) })
    }
    /// A shoulder key on the hinge: rounded off at the hinge's end
    /// (`outer`), a small corner where it meets its neighbour.
    static func hingeKey(outer: HorizontalEdge?, height: Double) -> SketchShape {
        let big = height * 0.5, small = min(5, height * 0.2)
        let left = outer == .leading ? big : small, right = outer == .trailing ? big : small
        return SketchShape(across: [left - 0.5, right + 0.5, right - 1, left + 1].map { max(1, $0) },
                           down: [left + 0.5, right - 1, right + 1, left - 0.5].map { max(1, $0) })
    }

    func path(in rect: CGRect) -> Path {
        let w = Double(rect.width), h = Double(rect.height)
        guard w > 0, h > 0, across.count == 4, down.count == 4 else { return Path() }
        var ax = across.map { relative ? $0 * w : $0 }, ay = down.map { relative ? $0 * h : $0 }
        // Two corners that would overlap along a side: all four are made
        // smaller together.
        let fit = min(1, w / max(ax[0] + ax[1], 0.001), w / max(ax[3] + ax[2], 0.001),
                      h / max(ay[0] + ay[3], 0.001), h / max(ay[1] + ay[2], 0.001))
        ax = ax.map { $0 * fit }
        ay = ay.map { $0 * fit }
        // A quarter of an ellipse as one curve.
        let k = 1 - 0.5523
        let x0 = Double(rect.minX), y0 = Double(rect.minY), x1 = Double(rect.maxX), y1 = Double(rect.maxY)
        var path = Path()
        path.move(to: CGPoint(x: x0 + ax[0], y: y0))
        path.addLine(to: CGPoint(x: x1 - ax[1], y: y0))
        path.addCurve(to: CGPoint(x: x1, y: y0 + ay[1]),
                      control1: CGPoint(x: x1 - ax[1] * k, y: y0), control2: CGPoint(x: x1, y: y0 + ay[1] * k))
        path.addLine(to: CGPoint(x: x1, y: y1 - ay[2]))
        path.addCurve(to: CGPoint(x: x1 - ax[2], y: y1),
                      control1: CGPoint(x: x1, y: y1 - ay[2] * k), control2: CGPoint(x: x1 - ax[2] * k, y: y1))
        path.addLine(to: CGPoint(x: x0 + ax[3], y: y1))
        path.addCurve(to: CGPoint(x: x0, y: y1 - ay[3]),
                      control1: CGPoint(x: x0 + ax[3] * k, y: y1), control2: CGPoint(x: x0, y: y1 - ay[3] * k))
        path.addLine(to: CGPoint(x: x0, y: y0 + ay[0]))
        path.addCurve(to: CGPoint(x: x0 + ax[0], y: y0),
                      control1: CGPoint(x: x0, y: y0 + ay[0] * k), control2: CGPoint(x: x0 + ax[0] * k, y: y0))
        path.closeSubpath()
        return path
    }
}

/// A patch of coloured pencil: hatching over the paper's grain, in `color`.
struct PencilPatch: View {
    var color: Color
    var turn = 0.0
    var body: some View {
        Image(decorative: "StylePencilPatch").renderingMode(.template).resizable().interpolation(.high)
            .foregroundStyle(color)
            .rotationEffect(.degrees(turn))
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// The shadow a pencil lays under a thing: the same hatching, long and low.
struct PencilShadow: View {
    var body: some View {
        Image(decorative: "StylePencilShadow").renderingMode(.template).resizable().interpolation(.high)
            .foregroundStyle(StylePaint.pencilShadow)
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// White drawing paper, its grain.
struct PaperSheet: View {
    var body: some View {
        ZStack {
            StylePaint.paper
            Image(decorative: "StylePaper").resizable(resizingMode: .tile)
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// A key drawn in pencil: its outline in graphite on the paper, a patch of
/// colour inside it if it has one; held, it is shaded in.
struct PencilKeyFace: View {
    var outline: SketchShape
    var held = false
    var patch: Color? = nil
    var turn = 0.0
    /// The patch across, as a part of the key's shorter side.
    var patchSize = 0.76
    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width, proxy.size.height)
            ZStack {
                outline.fill(StylePaint.paper)
                if let patch {
                    PencilPatch(color: patch, turn: turn)
                        .frame(width: side * patchSize, height: side * patchSize)
                        .scaleEffect(held ? 1.14 : 1)
                }
                if held { outline.fill(StylePaint.graphite.opacity(0.14)) }
                outline.stroke(StylePaint.graphite, lineWidth: 1.5).padding(0.75)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .offset(y: held ? 1 : 0)
        }
    }
}

// MARK: - 彩铅, the console whole (12-10)

/// 彩铅's console drawn whole (掌机模式 · 整台 on an iPad) as the library's console lies flat on its page: the
/// casing white paper with a line round it, the parts the model's plastic as its studio lights it — the small
/// keys, the cross and the sticks' rings a warm grey, the sticks' caps a cooler one, A B X Y a coloured pencil's
/// colour laid on lightly.
enum ModelPaint {
    static let part = Color(shellRGB: 0x9B9A96)
    static let partLit = Color(shellRGB: 0xB7B6B2)
    static let partHeld = Color(shellRGB: 0x84837F)
    /// A part's edge, where it rounds over.
    static let rim = Color(shellRGB: 0xDCDCD9)
    static let cap = Color(shellRGB: 0x73767B)
    static let capLit = Color(shellRGB: 0x8C9096)
    /// The casing's side, where a face rounds over into it.
    static let band = Color(shellRGB: 0xB7B8B9)
    static let knob = Color(shellRGB: 0xD1D3D2)
    /// The rubber feet, the lens, the holes.
    static let dark = Color(shellRGB: 0x22252C)
    /// The hinge: a cylinder lit from above.
    static var barrel: [Gradient.Stop] {
        [.init(color: Color(shellRGB: 0xF7F7F7), location: 0), .init(color: Color(shellRGB: 0xEDEDED), location: 0.32),
         .init(color: Color(shellRGB: 0xD4D6D5), location: 0.64), .init(color: Color(shellRGB: 0x9C9C9B), location: 1)]
    }
    /// A B X Y's caps.
    static func key(_ button: PadButton) -> Color {
        switch button {
        case .x: return Color(shellRGB: 0x87AFD2)
        case .y: return Color(shellRGB: 0x8CBB9F)
        case .a: return Color(shellRGB: 0xD29E93)
        case .b: return Color(shellRGB: 0xD3C388)
        default: return part
        }
    }
}

/// A casing's outline on the console drawn whole: its two corners toward the hinge tighter than its outer ones
/// (the lid's foot; the body's top, which holds the hinge), `inward` points in from its frame.
struct ModelCasingShape: InsettableShape {
    var lid: Bool
    var inward = 0.0
    static let outer = 42.0
    func path(in rect: CGRect) -> Path {
        let far = max(1, Self.outer - inward), near = max(1, (lid ? 27 : 15) - inward)
        let radii = lid ? RectangleCornerRadii(topLeading: far, bottomLeading: near, bottomTrailing: near, topTrailing: far)
                        : RectangleCornerRadii(topLeading: near, bottomLeading: far, bottomTrailing: far, topTrailing: near)
        return Path(roundedRect: rect.insetBy(dx: inward, dy: inward), cornerRadii: radii, style: .continuous)
    }
    func inset(by amount: CGFloat) -> ModelCasingShape {
        ModelCasingShape(lid: lid, inward: inward + Double(amount))
    }
}

/// A half of the console drawn whole in 彩铅 (760 × 440): the casing's side a band round the face, which rounds
/// over into it; a line round the casing and one round the face; on the lid the panel's line and the four rubber
/// feet.
struct ModelShell: View {
    var lid: Bool
    var body: some View {
        let casing = ModelCasingShape(lid: lid)
        let face = ModelCasingShape(lid: lid, inward: 6)
        ZStack {
            casing.fill(ModelPaint.band)
            PaperSheet().clipShape(face)
            face.stroke(StylePaint.graphite, lineWidth: 1.4)
            casing.strokeBorder(StylePaint.graphite, lineWidth: 2.2)
            if lid {
                ModelCasingShape(lid: true, inward: 13.5).stroke(StylePaint.graphite.opacity(0.85), lineWidth: 1.1)
                ForEach([46.0, 714.0], id: \.self) { x in
                    Circle().fill(ModelPaint.dark).frame(width: 13, height: 13).position(x: x, y: 42)
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(ModelPaint.dark).frame(width: 13, height: 13).position(x: x, y: 404)
                }
            }
        }
        .frame(width: 760, height: 440)
        .allowsHitTesting(false)
    }
}

/// One of A B X Y on the console drawn whole: its cap in its collar, a line round each; held, it goes down.
struct ModelKeyFace: View {
    var colour: Color
    var held = false
    var body: some View {
        GeometryReader { proxy in
            let d = Double(min(proxy.size.width, proxy.size.height))
            ZStack {
                Circle().fill(Color.white)
                Circle().stroke(StylePaint.graphite.opacity(0.75), lineWidth: 1).padding(0.5)
                ZStack {
                    Circle().fill(colour)
                    // (deeper toward its edge: the cap is domed)
                    Circle().strokeBorder(Color.black.opacity(0.12), lineWidth: d * 0.07)
                    Circle().fill(Color.black.opacity(held ? 0.16 : 0))
                    Circle().stroke(StylePaint.graphite, lineWidth: 1)
                }
                .padding(d * 0.11)
                .shadow(color: Color.black.opacity(held ? 0.06 : 0.20), radius: held ? 0.5 : 1.5, x: 0, y: held ? 0.5 : 1.5)
                .offset(y: held ? 0.8 : 0)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

/// The Circle Pad's and the C Stick's face on the console drawn whole: a ring of the casing's plastic, the cap in
/// it (pushed by `offset`), its rings.
struct ModelStickFace: View {
    var held: Bool
    var offset: CGSize
    var isCStick: Bool
    var body: some View {
        GeometryReader { proxy in
            let d = Double(proxy.size.width)
            // (the Circle Pad as the model has it: a thin ring, the cap nearly three quarters across)
            let top = d * (isCStick ? 0.64 : 0.73)
            ZStack {
                Circle().fill(isCStick ? ModelPaint.partLit : ModelPaint.part)
                Circle().stroke(StylePaint.graphite.opacity(0.55), lineWidth: 0.8).padding(0.4)
                Circle().fill(Color.white).padding(d * (isCStick ? 0.10 : 0.062))
                ZStack {
                    Circle().fill(RadialGradient(colors: [ModelPaint.cap, ModelPaint.capLit], center: .center, startRadius: top * 0.2, endRadius: top * 0.5))
                    if !isCStick {
                        ForEach(1..<4, id: \.self) { ring in
                            Circle().stroke(Color.white.opacity(0.13), lineWidth: 0.8).padding(top * (0.5 - 0.11 * Double(ring)))
                        }
                    }
                    Circle().fill(Color.black.opacity(held ? 0.14 : 0))
                    Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: max(1, top * 0.035)).padding(1)
                    Circle().stroke(StylePaint.graphite, lineWidth: 1.2)
                }
                .frame(width: top, height: top)
                .shadow(color: Color.black.opacity(held ? 0.10 : 0.22), radius: held ? 1 : 2.5, x: 0, y: held ? 1 : 2.5)
                .offset(offset)
            }
            .frame(width: d, height: d)
        }
    }
}

/// The model's cross: its arms' corners nearly square (a tenth of an arm's width).
struct ModelCross: Shape {
    /// An arm's width, as a part of the whole.
    var arm = 0.34
    func path(in rect: CGRect) -> Path {
        let w = rect.width * arm, h = rect.height * arm
        let r = min(w, h) * 0.1
        let across = Path(roundedRect: CGRect(x: rect.minX, y: rect.midY - h / 2, width: rect.width, height: h), cornerRadius: r, style: .continuous)
        let down = Path(roundedRect: CGRect(x: rect.midX - w / 2, y: rect.minY, width: w, height: rect.height), cornerRadius: r, style: .continuous)
        return across.union(down)
    }
}

/// The cross on the console drawn whole: the casing's plastic, its edge lit from the upper left where it rounds
/// over, a line round it, its arrows printed.
struct ModelCrossFace: View {
    var held: Bool
    var body: some View {
        GeometryReader { proxy in
            let size = Double(proxy.size.width)
            let edge = max(1.2, size * 0.016)
            ZStack {
                ModelCross().fill(LinearGradient(colors: [Color(shellRGB: 0xF4F4F2), Color(shellRGB: 0xBFBFBC)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .shadow(color: Color.black.opacity(held ? 0.08 : 0.22), radius: held ? 0.5 : 1.5, x: held ? 0.3 : 1, y: held ? 0.5 : 2)
                ModelCross(arm: (0.34 * size - 2 * edge) / max(1, size - 2 * edge)).fill(held ? ModelPaint.partHeld : ModelPaint.part).padding(edge)
                ModelCross().stroke(StylePaint.graphite, style: StrokeStyle(lineWidth: 1.2, lineJoin: .round))
                ForEach(0..<4, id: \.self) { index in
                    Image(systemName: "triangle.fill").font(.system(size: size * 0.085)).foregroundStyle(StylePaint.graphite)
                        .offset(y: -size * 0.355).rotationEffect(.degrees(Double(index) * 90))
                }
                Circle().fill(ModelPaint.cap).frame(width: size * 0.2, height: size * 0.2)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

/// A small key on the console drawn whole (START, SELECT, HOME, POWER): a bar of the casing's plastic in its
/// collar, a line round it.
struct ModelPillFace: View {
    var held = false
    var body: some View {
        ZStack {
            Capsule().fill(Color.white).padding(-3)
            Capsule().stroke(StylePaint.graphite.opacity(0.7), lineWidth: 0.9).padding(-3)
            Capsule().fill(held ? ModelPaint.partHeld : ModelPaint.part)
            Capsule().strokeBorder(Color.white.opacity(0.35), lineWidth: 1)
        }
    }
}

// MARK: - 玻璃

/// A shape's shadow with nothing of it under the shape itself: a clear
/// key's own shadow is not seen through it.
struct OuterShadow<S: Shape>: View {
    var shape: S
    var color: Color
    var radius: Double
    var y: Double
    var body: some View {
        shape.fill(Color.white)
            .shadow(color: color, radius: radius, x: 0, y: y)
            .mask { Around(shape: shape, reach: radius * 3 + abs(y) + 2).fill(style: FillStyle(eoFill: true)) }
            .allowsHitTesting(false)
    }
}
/// Everything round a shape, `reach` points out from its frame.
private struct Around<S: Shape>: Shape {
    var shape: S
    var reach: Double
    func path(in rect: CGRect) -> Path {
        var path = Path(rect.insetBy(dx: -reach, dy: -reach))
        path.addPath(shape.path(in: rect))
        return path
    }
}

/// A key of glass in `shape`: the system's own glass (the user's choice
/// of the two shown). Held, it is whiter and a little smaller. The Mac
/// preview draws it — clear white, a line of light along its upper edge, a
/// hairline round it, a soft shadow under it.
struct GlassFace<S: Shape>: View {
    var shape: S
    var held = false
    /// How far its shadow falls (a small key's falls less; the drawn one).
    var lift = 1.0
    var body: some View {
        #if os(iOS)
        Color.clear
            .glassEffect(Glass.regular, in: shape)
            .overlay { shape.fill(Color.white.opacity(held ? 0.4 : 0)) }
            .scaleEffect(held ? 0.95 : 1)
            // (The app is dark everywhere else; this glass lies on a light body.)
            .environment(\.colorScheme, .light)
        #else
        drawn
        #endif
    }
    private var drawn: some View {
        ZStack {
            OuterShadow(shape: shape, color: StylePaint.navy.opacity(held ? 0.06 : 0.10), radius: (held ? 4.0 : 10.0) * lift, y: (held ? 2.0 : 8.0) * lift)
            shape.fill(Color.white.opacity(held ? 0.76 : 0.46))
            shape.stroke(LinearGradient(stops: [.init(color: .white.opacity(0.95), location: 0), .init(color: .white.opacity(0), location: 0.45),
                                                .init(color: .white.opacity(0), location: 0.7), .init(color: .white.opacity(0.25), location: 1)],
                                        startPoint: .top, endPoint: .bottom), lineWidth: 1)
                .padding(0.5)
            shape.stroke(StylePaint.navy.opacity(0.10), lineWidth: 0.5)
        }
        .scaleEffect(held ? 0.96 : 1)
    }
}

// MARK: - 白

/// A white key in `shape`: lit from above, a hairline round it, a soft
/// shadow under it; held, it goes down.
struct WhiteKeyFace<S: Shape>: View {
    var shape: S
    var held = false
    var lift = 1.0
    var body: some View {
        ZStack {
            shape.fill(LinearGradient(colors: held ? [Color(shellRGB: 0xF1F1EF), Color(shellRGB: 0xE8E8E5)] : [Color.white, Color(shellRGB: 0xF2F2F0)],
                                      startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(held ? 0.05 : 0.11), radius: (held ? 2.0 : 8.0) * lift, x: 0, y: (held ? 1.0 : 8.0) * lift)
                .shadow(color: .black.opacity(0.08), radius: 0.5, x: 0, y: 1)
            shape.stroke(Color.black.opacity(0.22), lineWidth: 0.5)
        }
        .offset(y: held ? 1 : 0)
    }
}

// MARK: - A key in any of the three

/// A key's face in one of the three looks: round, or (with `corner`) a bar
/// with corners of that radius — half its height makes a pill.
struct StyleKeyFace: View {
    var style: AppStyle
    var corner: Double? = nil
    var held = false
    /// 彩铅: a patch of coloured pencil in it, and how it is turned.
    var patch: Color? = nil
    var turn = 0.0
    var lift = 1.0
    private var shape: AnyShape {
        if let corner { return AnyShape(RoundedRectangle(cornerRadius: corner, style: .continuous)) }
        return AnyShape(Circle())
    }
    @Environment(\.wholeConsoleArt) private var whole
    var body: some View {
        switch style {
        case .pencil:
            if whole, corner != nil {
                ModelPillFace(held: held)
            } else {
                PencilKeyFace(outline: corner.map { SketchShape.rounded($0) } ?? SketchShape.round, held: held, patch: patch, turn: turn)
            }
        case .glass:
            GlassFace(shape: shape, held: held, lift: lift)
        case .white, .retro:
            WhiteKeyFace(shape: shape, held: held, lift: lift)
        }
    }
}

/// START's and SELECT's small round key.
struct StyleDot: View {
    var style: AppStyle
    var held = false
    var body: some View {
        switch style {
        case .pencil:
            PencilKeyFace(outline: SketchShape.round, held: held)
        case .glass:
            Circle().fill(held ? Color(shellRGB: 0xE6EAEE) : Color.white)
                .shadow(color: StylePaint.navy.opacity(held ? 0.06 : 0.14), radius: held ? 1 : 3, x: 0, y: held ? 1 : 3)
                .overlay(Circle().stroke(StylePaint.navy.opacity(0.18), lineWidth: 0.5))
        case .white, .retro:
            Circle().fill(held ? Color(shellRGB: 0xE8E8E5) : Color.white)
                .shadow(color: .black.opacity(held ? 0.05 : 0.12), radius: held ? 1 : 3, x: 0, y: held ? 1 : 3)
                .overlay(Circle().stroke(Color.black.opacity(0.20), lineWidth: 0.5))
        }
    }
}

/// The capsule under HOME's and POWER's icons: pressed into the shell (the
/// first drawing), or a key of the look's own.
struct ConsolePill: ViewModifier {
    var style: AppStyle
    var finish: ShellFinish
    var depth: Double
    func body(content: Content) -> some View {
        if style.isDrawn {
            content
                .background {
                    GeometryReader { proxy in
                        StyleKeyFace(style: style, corner: proxy.size.height / 2, lift: 0.6)
                    }
                }
        } else {
            content
                .background(LinearGradient(colors: [finish.dark.opacity(0.55), finish.light.opacity(0.25)], startPoint: .top, endPoint: .bottom), in: Capsule())
                .recessed(Capsule(), depth: depth, light: finish.isLight ? 0.6 : 0.2, dark: 0.55)
        }
    }
}

/// The name printed on the casing.
struct ConsoleName: View {
    var style: AppStyle
    /// The shell's own ink (the first drawing's).
    var ink: Color
    var body: some View {
        switch style {
        case .retro:
            Text("Z E R O").font(.system(size: 8, weight: .semibold)).foregroundStyle(ink)
        case .white:
            Text("ZERO").font(.system(size: 10, design: .serif)).tracking(3).foregroundStyle(style.legend ?? ink)
        case .pencil, .glass:
            Text("ZERO").font(.system(size: 9, weight: .semibold)).tracking(3).foregroundStyle(style.legend ?? ink)
        }
    }
}

// MARK: - The sticks, the cross, the sliders

/// The Circle Pad's and the C Stick's face in one of the three looks: a
/// dish with a cap in it (the C Stick: the cap alone), the cap pushed by
/// `offset`.
struct StyleStickFace: View {
    var style: AppStyle
    var held: Bool
    var offset: CGSize
    var isCStick: Bool
    @Environment(\.wholeConsoleArt) private var whole
    var body: some View {
        if style == .pencil, whole {
            ModelStickFace(held: held, offset: offset, isCStick: isCStick)
        } else {
            faces
        }
    }
    private var faces: some View {
        GeometryReader { proxy in
            let d = Double(proxy.size.width)
            let top = isCStick ? d : d * 0.62
            ZStack {
                if !isCStick { dish }
                cap(top)
                    .frame(width: top, height: top)
                    .offset(offset)
            }
            .frame(width: d, height: d)
        }
    }
    @ViewBuilder private var dish: some View {
        switch style {
        case .pencil:
            ZStack {
                SketchShape.round.fill(StylePaint.paper)
                SketchShape.round.stroke(StylePaint.graphite, lineWidth: 1.5).padding(0.75)
            }
        case .glass:
            Circle().fill(StylePaint.navy.opacity(0.05).shadow(.inner(color: StylePaint.navy.opacity(0.14), radius: 2, x: 0, y: 1)))
                .overlay(Circle().stroke(StylePaint.navy.opacity(0.10), lineWidth: 0.5))
        case .white, .retro:
            Circle().fill(Color(shellRGB: 0xF0F0EE).shadow(.inner(color: Color.black.opacity(0.10), radius: 3, x: 0, y: 2)))
                .overlay(Circle().stroke(Color.black.opacity(0.10), lineWidth: 0.5))
                .background(Circle().fill(Color.white).offset(y: 1))
        }
    }
    @ViewBuilder private func cap(_ top: Double) -> some View {
        // (The small stick's shadow falls less far.)
        let fall: Double = isCStick ? 0.55 : 1
        let radius: Double = held ? 4 : 9
        let drop: Double = held ? 3 : 9
        switch style {
        case .pencil:
            PencilKeyFace(outline: SketchShape.round, held: held, patch: StylePaint.graphitePatch, turn: isCStick ? -30 : 20,
                          patchSize: isCStick ? 0.69 : 0.78)
        case .glass:
            GlassFace(shape: Circle(), held: held, lift: isCStick ? 0.6 : 1)
        case .white, .retro:
            ZStack {
                Circle().fill(RadialGradient(colors: [Color.white, Color(shellRGB: held ? 0xE8E8E5 : 0xF0F0EE)], center: UnitPoint(x: 0.5, y: 0.32),
                                             startRadius: 0, endRadius: top * 0.62))
                    .shadow(color: .black.opacity(held ? 0.07 : 0.13), radius: radius * fall, x: 0, y: drop * fall)
                    .shadow(color: .black.opacity(0.08), radius: 1.5, x: 0, y: 2)
                Circle().stroke(Color.black.opacity(0.18), lineWidth: 0.5)
            }
        }
    }
}

/// The cross key's face in one of the three looks.
struct StyleCrossFace: View {
    var style: AppStyle
    var held: Bool
    @Environment(\.wholeConsoleArt) private var whole
    var body: some View {
        GeometryReader { proxy in
            let size = Double(proxy.size.width)
            let cross = RoundedCross(arm: 0.34)
            ZStack {
                switch style {
                case .pencil:
                    if whole {
                        ModelCrossFace(held: held)
                    } else {
                        cross.fill(StylePaint.paper)
                        PencilPatch(color: StylePaint.graphitePatch, turn: 14).frame(width: size * 0.28, height: size * 0.28)
                        if held { cross.fill(StylePaint.graphite.opacity(0.14)) }
                        cross.stroke(StylePaint.graphite, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round)).padding(0.75)
                    }
                case .glass:
                    cross.fill(Color(shellRGB: held ? 0xECEFF2 : 0xF7F9FB))
                        .shadow(color: StylePaint.navy.opacity(held ? 0.08 : 0.16), radius: held ? 2 : 5, x: 0, y: held ? 2 : 7)
                    cross.stroke(StylePaint.navy.opacity(0.16), lineWidth: 0.5)
                    dimple(size, Color(shellRGB: 0xECEFF2))
                case .white, .retro:
                    cross.fill(Color(shellRGB: held ? 0xF0F0EE : 0xF9F9F8))
                        .shadow(color: .black.opacity(held ? 0.05 : 0.10), radius: held ? 2 : 4, x: 0, y: held ? 2 : 7)
                    cross.stroke(Color.black.opacity(0.18), lineWidth: 0.5)
                    dimple(size, Color(shellRGB: 0xF1F1EF))
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .offset(y: held ? 1 : 0)
        }
    }
    private func dimple(_ size: Double, _ colour: Color) -> some View {
        Circle().fill(colour.shadow(.inner(color: Color.black.opacity(0.14), radius: 1, x: 0, y: 1)))
            .frame(width: size * 0.12, height: size * 0.12)
    }
}

/// A slider's track in one of the three looks (65 points, as the first
/// drawing's).
struct StyleSliderTrack: View {
    var style: AppStyle
    private var colour: Color {
        switch style {
        case .pencil: return StylePaint.graphite.opacity(0.5)
        case .glass: return StylePaint.navy.opacity(0.16)
        case .white, .retro: return Color.black.opacity(0.14)
        }
    }
    @Environment(\.wholeConsoleArt) private var whole
    var body: some View {
        if style == .pencil, whole {
            // (the model's: a slot in the casing, a line round it)
            Capsule().fill(Color.white).overlay(Capsule().stroke(StylePaint.graphite, lineWidth: 1.1)).frame(width: 5, height: 65)
        } else {
            Capsule().fill(colour).frame(width: 2, height: 65)
        }
    }
}

/// A slider's knob in one of the three looks (13 by 19, as the first
/// drawing's).
struct StyleSliderKnob: View {
    var style: AppStyle
    @Environment(\.wholeConsoleArt) private var whole
    var body: some View {
        Group {
            switch style {
            case .pencil:
                if whole {
                    RoundedRectangle(cornerRadius: 3, style: .continuous).fill(ModelPaint.knob)
                        .shadow(color: Color.black.opacity(0.18), radius: 1.5, x: 0, y: 1.5)
                        .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).stroke(StylePaint.graphite, lineWidth: 1.1))
                } else {
                    ZStack {
                        SketchShape.rounded(4).fill(StylePaint.paper)
                        SketchShape.rounded(4).stroke(StylePaint.graphite, lineWidth: 1.5).padding(0.75)
                    }
                }
            case .glass:
                RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.white)
                    .shadow(color: StylePaint.navy.opacity(0.16), radius: 2.5, x: 0, y: 2)
                    .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).stroke(StylePaint.navy.opacity(0.20), lineWidth: 0.5))
            case .white, .retro:
                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color.white)
                    .shadow(color: .black.opacity(0.14), radius: 2.5, x: 0, y: 2)
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(Color.black.opacity(0.20), lineWidth: 0.5))
            }
        }
        .frame(width: 13, height: 19)
    }
}

// MARK: - The body, the screens, the hinge

/// The console's body in one of the three looks. `part`: the whole display,
/// or a folding console's upper or lower half (玻璃's light falls down
/// across both).
struct StyleBody: View {
    enum Part { case whole, upper, lower }
    var style: AppStyle
    var part = Part.whole
    var body: some View {
        Group {
            switch style {
            case .pencil: PaperSheet()
            case .glass: glass
            case .white, .retro: Color(shellRGB: 0xFAFAFA)
            }
        }
        .clipped()
        .allowsHitTesting(false)
    }
    private var glass: some View {
        let top = Color(shellRGB: 0xF6F8FA), middle = Color(shellRGB: 0xEEF1F5), bottom = Color(shellRGB: 0xE7EBEF)
        return ZStack {
            LinearGradient(colors: part == .whole ? [top, bottom] : (part == .upper ? [top, middle] : [middle, bottom]), startPoint: .top, endPoint: .bottom)
            if part != .upper {
                // The one colour: low down, wide and faint.
                GeometryReader { proxy in
                    let w = Double(proxy.size.width), h = Double(proxy.size.height)
                    RadialGradient(colors: [StylePaint.accent.opacity(0.10), StylePaint.accent.opacity(0)], center: .center, startRadius: 0, endRadius: w * 0.49)
                        .frame(width: w * 1.4, height: w * 1.4)
                        .scaleEffect(x: 1, y: w > 0 ? (h * (part == .whole ? 0.4 : 0.6)) / (w * 0.7) : 1)
                        .position(x: w / 2, y: h * (part == .whole ? 0.8 : 0.62))
                }
            }
        }
    }
}

/// A screen's rim in one of the three looks, under the picture (which
/// stands 6 points in).
struct ScreenRim: View {
    var style: AppStyle
    @Environment(\.wholeConsoleArt) private var whole
    var body: some View {
        switch style {
        case .pencil:
            GeometryReader { proxy in
                ZStack {
                    // The shadow under it: what shows below the rim's lower edge. (Not on the console drawn whole:
                    // the model's screens lie level with their faces.)
                    if !whole {
                        PencilShadow().opacity(0.5)
                            .frame(width: max(0, proxy.size.width - 28), height: 24)
                            .position(x: proxy.size.width / 2, y: proxy.size.height - 4)
                    }
                    // Two lines, a little graphite between them (the inner
                    // line is drawn over the picture's edge, ScreenCorners).
                    SketchShape.rounded(11).fill(StylePaint.graphiteWash)
                    SketchShape.rounded(11).stroke(StylePaint.graphite, lineWidth: 1.5).padding(0.75)
                }
            }
        case .glass:
            RoundedRectangle(cornerRadius: 11, style: .continuous).fill(StylePaint.glassRim)
                .shadow(color: StylePaint.navy.opacity(0.16), radius: 15, x: 0, y: 16)
                .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(StylePaint.navy.opacity(0.25), lineWidth: 0.5))
        case .white, .retro:
            RoundedRectangle(cornerRadius: 11, style: .continuous).fill(StylePaint.whiteRim)
                .shadow(color: .black.opacity(0.08), radius: 14, x: 0, y: 14)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white).offset(y: 1))
        }
    }
}

/// Over a screen's picture: its four corners filled in the rim's colour, so
/// that the picture ends in a round corner without a mask on it (a mask
/// over the core's layer is one more pass every frame); 彩铅's inner line.
struct ScreenCorners: View {
    var style: AppStyle
    static let radius = 5.0
    var body: some View {
        switch style {
        case .pencil:
            ZStack {
                CornerFill(radius: Self.radius).fill(StylePaint.graphiteWash, style: FillStyle(eoFill: true))
                RoundedRectangle(cornerRadius: Self.radius + 0.5).stroke(StylePaint.graphite, lineWidth: 1).padding(-0.5)
            }
        case .glass:
            CornerFill(radius: Self.radius).fill(StylePaint.glassRim, style: FillStyle(eoFill: true))
        case .white, .retro:
            CornerFill(radius: Self.radius).fill(StylePaint.whiteRim, style: FillStyle(eoFill: true))
        }
    }
}
/// A frame's four corners outside a rounded one.
private struct CornerFill: Shape {
    var radius: Double
    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        path.addRoundedRect(in: rect, cornerSize: CGSize(width: radius, height: radius))
        return path
    }
}

/// Where an iPhone with no hinge has the console's fold: a line across.
struct StyleFoldLine: View {
    var style: AppStyle
    var body: some View {
        Rectangle().fill(style.rule).frame(height: 1).frame(maxHeight: .infinity)
    }
}

/// The hinge's barrel between the shoulder keys in one of the three looks.
struct StyleHingeBarrel: View {
    var style: AppStyle
    @Environment(\.wholeConsoleArt) private var whole
    var body: some View {
        GeometryReader { proxy in
            let h = Double(proxy.size.height)
            let r = h * 0.42
            ZStack {
                switch style {
                case .pencil:
                    if whole {
                        // (the model's: a cylinder lit from above, a line round it, as tall as the room between the halves)
                        Group {
                            RoundedRectangle(cornerRadius: 3, style: .continuous).fill(LinearGradient(stops: ModelPaint.barrel, startPoint: .top, endPoint: .bottom))
                            RoundedRectangle(cornerRadius: 3, style: .continuous).stroke(StylePaint.graphite, lineWidth: 1.2)
                        }
                        .padding(.vertical, -h * 0.14)
                    } else {
                        SketchShape.rounded(r).fill(StylePaint.graphiteWash)
                        SketchShape.rounded(r).stroke(StylePaint.graphite, lineWidth: 1.5).padding(0.75)
                        HStack(spacing: 0) {
                            Spacer()
                            Rectangle().fill(StylePaint.graphite.opacity(0.55)).frame(width: 1.2, height: h * 0.36)
                            Spacer()
                            Rectangle().fill(StylePaint.graphite.opacity(0.55)).frame(width: 1.2, height: h * 0.36)
                            Spacer()
                        }
                    }
                case .glass:
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .fill(StylePaint.navy.opacity(0.05).shadow(.inner(color: StylePaint.navy.opacity(0.14), radius: 2, x: 0, y: 1)))
                    RoundedRectangle(cornerRadius: r, style: .continuous).stroke(StylePaint.navy.opacity(0.10), lineWidth: 0.5)
                case .white, .retro:
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .fill(Color(shellRGB: 0xF0F0EE).shadow(.inner(color: Color.black.opacity(0.10), radius: 2, x: 0, y: 1)))
                    RoundedRectangle(cornerRadius: r, style: .continuous).stroke(Color.black.opacity(0.10), lineWidth: 0.5)
                }
            }
            .padding(.vertical, h * 0.14)
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .allowsHitTesting(false)
    }
}

/// A shoulder key on the hinge in one of the three looks.
struct StyleHingeKeyFace: View {
    var style: AppStyle
    var outer: HorizontalEdge?
    var held: Bool
    var label: String
    @Environment(\.wholeConsoleArt) private var whole
    var body: some View {
        GeometryReader { proxy in
            let h = Double(proxy.size.height)
            let shape = HingeKeyShape(outer: outer, radius: h * 0.5, inner: min(5, h * 0.2))
            ZStack {
                switch style {
                case .pencil:
                    if whole {
                        // (the model's: a piece of the hinge's cylinder, its end a little rounded)
                        let piece = HingeKeyShape(outer: outer, radius: min(7, h * 0.28), inner: min(3, h * 0.12))
                        Group {
                            piece.fill(LinearGradient(stops: ModelPaint.barrel, startPoint: .top, endPoint: .bottom))
                            piece.fill(Color.black.opacity(held ? 0.14 : 0))
                            piece.stroke(StylePaint.graphite, lineWidth: 1.2)
                        }
                        .padding(.vertical, -h * 0.1)
                    } else {
                        PencilKeyFace(outline: SketchShape.hingeKey(outer: outer, height: h), held: held)
                    }
                case .glass:
                    GlassFace(shape: shape, held: held, lift: 0.5)
                case .white, .retro:
                    WhiteKeyFace(shape: shape, held: held, lift: 0.5)
                }
                Text(label).font(.system(size: max(8, h * 0.40), weight: style == .pencil ? .semibold : style.letterWeight))
                    .foregroundStyle(style.ink ?? Color.black)
                    .offset(y: held ? 1 : 0)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }
}

// MARK: - Small things on the casing

/// The camera in a folding console's lid in one of the three looks.
struct StyleLens: View {
    var style: AppStyle
    @Environment(\.wholeConsoleArt) private var whole
    var body: some View {
        switch style {
        case .pencil:
            if whole {
                ZStack {
                    Circle().fill(Color.white)
                    Circle().stroke(StylePaint.graphite, lineWidth: 1.1).padding(0.55)
                    Circle().fill(ModelPaint.dark).padding(2.8)
                }
            } else {
                ZStack {
                    SketchShape.round.fill(StylePaint.paper)
                    SketchShape.round.stroke(StylePaint.graphite, lineWidth: 1.2).padding(0.6)
                    Circle().fill(StylePaint.graphite.opacity(0.55)).padding(4.5)
                }
            }
        case .glass, .white, .retro:
            ZStack {
                Circle().fill(style == .glass ? StylePaint.glassRim : StylePaint.whiteRim)
                Circle().fill(Color(red: 0.16, green: 0.26, blue: 0.36)).padding(4)
                Circle().fill(Color.white.opacity(0.5)).frame(width: 1.8, height: 1.8).offset(x: -1.6, y: -1.8)
            }
        }
    }
}

/// A speaker's holes in one of the three looks: the same pattern, flat.
struct StyleGrille: View {
    var style: AppStyle
    @Environment(\.wholeConsoleArt) private var whole
    /// The model's five holes: one in the middle, one each way from it.
    private static let five: [(x: Double, y: Double)] = [(0, -15), (-15, 0), (0, 0), (15, 0), (0, 15)]
    var body: some View {
        if style == .pencil, whole {
            ZStack {
                ForEach(0..<5, id: \.self) { index in
                    Circle().fill(ModelPaint.dark).frame(width: 7.5, height: 7.5).offset(x: Self.five[index].x, y: Self.five[index].y)
                }
            }
        } else {
            VStack(spacing: 5) {
                ForEach(0..<5) { row in
                    HStack(spacing: 5) {
                        ForEach(0..<3) { column in
                            Circle().fill((style.ink ?? Color.black).opacity(style == .pencil ? 0.7 : 0.26))
                                .frame(width: 3.6, height: 3.6)
                                .opacity((row == 0 || row == 4) && column != 1 ? 0 : 1)
                        }
                    }
                }
            }
        }
    }
}

/// A light on the casing in one of the three looks: a spot of colour while
/// it is lit, the place for one while it is not.
struct StyleLight: View {
    var style: AppStyle
    var color: Color
    var lit: Bool
    var body: some View {
        // (The power light is the first drawing's cyan; here it is green.)
        let shown = color == Color.cyan ? StylePaint.lightOn : color
        ZStack {
            Capsule().fill(lit ? shown : (style.ink ?? Color.black).opacity(style == .pencil ? 0.16 : 0.10))
            // (彩铅 outlines it only while it is lit: an outline alone, beside "3D", read as a nought.)
            if style == .pencil, lit { Capsule().stroke(StylePaint.graphite.opacity(0.9), lineWidth: 0.8) }
        }
    }
}

// MARK: - The screens' menus (round 33, the second part)

/// The look the screens' menus are drawn in: the stored one. What a screen
/// shows follows the look everywhere, also on a console whose body is still
/// drawn the first way (`styleLock` holds the body, not the screens).
@propertyWrapper struct ScreenStyle: DynamicProperty {
    @AppStorage(AppStyle.defaultsKey) private var stored = AppStyle.first.rawValue
    init() {}
    var wrappedValue: AppStyle { AppStyle(rawValue: stored) ?? AppStyle.first }
}

extension MenuPalette {
    /// The menus' colours in one of the looks; nil: the first look's (主题's
    /// palette). The dark bands (`status`, `bar`) stay dark, so that a page
    /// not drawn the look's way yet keeps its white print readable; the HOME
    /// menu draws its own bands light.
    static func of(_ style: AppStyle) -> MenuPalette? {
        switch style {
        case .retro: return nil
        case .pencil: return .pencil
        case .glass: return .glass
        case .white: return .white
        }
    }
    static let pencil = MenuPalette(
        paper: StylePaint.paper, paperDeep: Color(shellRGB: 0xF5F5F2),
        tile: StylePaint.paper, tileEdge: StylePaint.graphite,
        ink: StylePaint.graphite, inkSoft: Color(shellRGB: 0x4A4F58),
        accent: Color(shellRGB: 0x1F6FBF),
        bar: StylePaint.graphite, status: StylePaint.graphite,
        go: Color(shellRGB: 0x2E8B57), stop: Color(shellRGB: 0xD9503A))
    static let glass = MenuPalette(
        paper: Color.white, paperDeep: Color(shellRGB: 0xF4F6F9),
        tile: Color.white, tileEdge: Color(shellRGB: 0xC9CED6),
        ink: Color(shellRGB: 0x1D1D1F), inkSoft: Color(shellRGB: 0x515A66),
        accent: StylePaint.accent,
        bar: Color(shellRGB: 0x1D1D1F), status: Color(shellRGB: 0x1D1D1F),
        go: StylePaint.accent, stop: Color(shellRGB: 0xC2412B))
    static let white = MenuPalette(
        paper: Color.white, paperDeep: Color(shellRGB: 0xFAFAFA),
        tile: Color.white, tileEdge: Color(shellRGB: 0xD4D4D4),
        ink: Color.black, inkSoft: Color(shellRGB: 0x5C5C5C),
        accent: Color.black,
        bar: Color.black, status: Color.black,
        go: Color.black, stop: Color(shellRGB: 0xC2412B))
}

/// A stroke of coloured pencil laid wide: the mark under a chosen name and
/// in 彩铅's main button.
struct PencilMarker: View {
    var color = StylePaint.yellow
    var body: some View {
        Image(decorative: "StylePencilPatch").renderingMode(.template).resizable().interpolation(.high)
            .foregroundStyle(color)
            .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// 12-15: the ring round the chosen tile and small icon of 主菜单 in 玻璃 and
/// 白, over their plate (white on white alone, it was hard to find): 玻璃 in
/// its accent, 白 in black. 彩铅 draws its own box; the first look its own ring.
struct MenuChoiceRing: View {
    var style: AppStyle
    var corner: Double
    var body: some View {
        switch style {
        case .glass:
            RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(StylePaint.accent, lineWidth: 2)
        case .white:
            RoundedRectangle(cornerRadius: corner, style: .continuous).strokeBorder(StylePaint.whiteRim, lineWidth: 1.6)
        case .pencil, .retro:
            EmptyView()
        }
    }
}

/// What a chosen item stands on in one of the looks: 彩铅 draws a box round
/// it, 玻璃 and 白 lift it on a plate. (The first look rings it in the accent.)
struct MenuChoicePlate: View {
    var style: AppStyle
    var corner: Double
    var body: some View {
        switch style {
        case .pencil:
            SketchShape.rounded(corner).stroke(StylePaint.graphite, lineWidth: 1.5)
        case .glass:
            RoundedRectangle(cornerRadius: corner, style: .continuous).fill(Color.white)
                .shadow(color: StylePaint.navy.opacity(0.12), radius: 10, x: 0, y: 6)
                .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).stroke(StylePaint.navy.opacity(0.10), lineWidth: 0.5))
        case .white, .retro:
            RoundedRectangle(cornerRadius: corner, style: .continuous).fill(Color.white)
                .shadow(color: Color.black.opacity(0.10), radius: 8, x: 0, y: 6)
                .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).stroke(Color.black.opacity(0.14), lineWidth: 0.5))
        }
    }
}

/// A menu's button in one of the looks: the main one (继续, 开启) and the
/// others. 彩铅: an outline, the main one with a stroke of yellow in it;
/// 玻璃: white with a hairline, the main one in the accent; 白: outlined,
/// the main one black.
struct StyleMenuButtonFace: View {
    var style: AppStyle
    var primary: Bool
    var body: some View {
        GeometryReader { proxy in
            let h = Double(proxy.size.height)
            ZStack {
                switch style {
                case .pencil:
                    if primary { PencilMarker().padding(.horizontal, 6).padding(.vertical, 3) }
                    SketchShape.rounded(h / 2).stroke(StylePaint.graphite, lineWidth: 1.5).padding(0.75)
                case .glass:
                    if primary {
                        Capsule().fill(StylePaint.accent)
                    } else {
                        Capsule().fill(Color.white)
                            .shadow(color: StylePaint.navy.opacity(0.06), radius: 1, x: 0, y: 1)
                            .overlay(Capsule().stroke(StylePaint.navy.opacity(0.18), lineWidth: 0.5))
                    }
                case .white, .retro:
                    if primary {
                        Capsule().fill(Color.black)
                    } else {
                        Capsule().fill(Color.white).overlay(Capsule().stroke(Color.black, lineWidth: 1).padding(0.5))
                    }
                }
            }
        }
    }
    /// The print on it.
    static func ink(_ style: AppStyle, primary: Bool, stop: Bool = false) -> Color {
        if stop { return MenuPalette.of(style)?.stop ?? Color.red }
        switch style {
        case .pencil: return StylePaint.graphite
        case .glass: return primary ? Color.white : Color(shellRGB: 0x1D1D1F)
        case .white, .retro: return primary ? Color.white : Color.black
        }
    }
}

/// Round 33: a card over a screen in one of the looks (a question, the
/// camera's 手动调整 and 机型, the notes' inks): 彩铅 a sheet of the drawing
/// paper with a drawn edge and a pencil's shadow low under it; 玻璃 white, a
/// hairline, a soft shadow; 白 white with a black line.
struct StylePanelFace: View {
    var style: AppStyle
    var corner: Double
    var body: some View {
        switch style {
        case .pencil:
            GeometryReader { proxy in
                ZStack {
                    PencilShadow().opacity(0.45)
                        .frame(width: proxy.size.width * 0.92, height: min(44, proxy.size.height * 0.3))
                        .position(x: proxy.size.width * 0.5 + 6, y: proxy.size.height + 4)
                    // (The paper's grain takes no touch: a plain sheet under it does, as the
                    // first look's card does — a touch on the card is not one on what is under it.)
                    SketchShape.rounded(corner).fill(StylePaint.paper)
                    PaperSheet().clipShape(SketchShape.rounded(corner))
                    SketchShape.rounded(corner).stroke(StylePaint.graphite, lineWidth: 1.5).padding(0.75)
                }
            }
        case .glass:
            RoundedRectangle(cornerRadius: corner, style: .continuous).fill(Color.white)
                .shadow(color: StylePaint.navy.opacity(0.18), radius: 18, x: 0, y: 10)
                .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).stroke(StylePaint.navy.opacity(0.10), lineWidth: 0.5))
        case .white, .retro:
            RoundedRectangle(cornerRadius: corner, style: .continuous).fill(Color.white)
                .shadow(color: Color.black.opacity(0.12), radius: 14, x: 0, y: 8)
                .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous).stroke(Color.black, lineWidth: 1).padding(0.5))
        }
    }
    /// How dark the screen goes behind such a card (the first look's dim,
    /// lighter in the looks: their screens are light).
    static func dim(_ style: AppStyle, first: Double) -> Double { style.isDrawn ? first * 0.55 : first }
}

/// Round 33: the one chosen of a row of words (胶片, a size) in one of the
/// looks, behind it: 彩铅 a box drawn round it and a stroke of yellow
/// under the word; 玻璃 and 白 a plate it is lifted on. (A little larger as
/// well, where it is used.)
struct StyleChoiceMark: View {
    var style: AppStyle
    var corner: Double
    var body: some View {
        switch style {
        case .pencil:
            ZStack {
                PencilMarker().padding(.horizontal, 7).padding(.vertical, 5)
                SketchShape.rounded(corner).stroke(StylePaint.graphite, lineWidth: 1.5).padding(0.75)
            }
        case .glass, .white, .retro:
            MenuChoicePlate(style: style, corner: corner)
        }
    }
}

/// Round 33: a card or a picture that is the one chosen (a body in 机型 and
/// 冲洗, a saved copy, a photo to put up), in one of the looks, over it:
/// 彩铅 a box drawn round it (玻璃 and 白 lift it instead: `StyleCardGround`);
/// no ring of colour. `cursor`: where the D-pad is, not chosen: a faint line
/// round it.
struct StyleChosenOutline: View {
    var style: AppStyle
    var corner: Double
    var chosen: Bool
    var cursor = false
    var body: some View {
        if chosen {
            if style == .pencil {
                SketchShape.rounded(corner).stroke(StylePaint.graphite, lineWidth: 1.6)
            }
        } else if cursor {
            switch style {
            case .pencil:
                SketchShape.rounded(corner).stroke(StylePaint.graphite.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
            case .glass:
                RoundedRectangle(cornerRadius: corner, style: .continuous).stroke(StylePaint.navy.opacity(0.28), lineWidth: 1)
            case .white, .retro:
                RoundedRectangle(cornerRadius: corner, style: .continuous).stroke(Color.black.opacity(0.4), style: StrokeStyle(lineWidth: 1, dash: [3, 2.5]))
            }
        }
    }
}

/// Round 33: under a card of a grid in one of the looks: nothing (the card
/// is its picture and its name on the page), the chosen one 玻璃's or 白's
/// plate it is lifted on (彩铅 boxes it: `StyleChosenOutline`).
struct StyleCardGround: View {
    var style: AppStyle
    var corner: Double
    var chosen: Bool
    var body: some View {
        if chosen, style == .glass || style == .white {
            MenuChoicePlate(style: style, corner: corner)
        } else {
            Color.clear
        }
    }
}

/// Round 33: a colour to pick (a pen's ink, a doodle's colour) that is the
/// one chosen, in one of the looks: a ring round it in the look's ink
/// (彩铅 drawn), not the accent.
struct StyleSwatchRing: View {
    var style: AppStyle
    var body: some View {
        switch style {
        case .pencil: SketchShape.round.stroke(StylePaint.graphite, lineWidth: 1.6)
        case .glass: Circle().strokeBorder(Color(shellRGB: 0x1D1D1F), lineWidth: 1.6)
        case .white, .retro: Circle().strokeBorder(Color.black, lineWidth: 1.6)
        }
    }
}

/// A light band's edge in one of the looks: where the HOME menu's strip and
/// bar end.
struct MenuHairline: View {
    var style: AppStyle
    var body: some View {
        Rectangle().fill(style == .pencil ? StylePaint.graphite.opacity(0.35) : (style == .glass ? StylePaint.navy.opacity(0.09) : Color.black.opacity(0.08)))
            .frame(height: style == .pencil ? 1.2 : 1)
            .allowsHitTesting(false)
    }
}

// MARK: - The library's 设置 key

/// The library's 设置 key in its lower left (round 33): 系统设置 over the
/// whole display, 风格 its first row. Drawn the look's way; the first look's
/// is a ring in the library's own ink.
struct LibrarySettingsKey: View {
    var s: Double
    /// The library's ink (the first look's key).
    var ink: Color
    var open: () -> Void
    @ScreenStyle private var style
    /// How wide, as drawn in each look (彩铅 48, 玻璃 56, 白 44 points at a
    /// 390-point-wide display; the first look 46), never under 44.
    static func side(_ style: AppStyle, s: Double) -> Double {
        let base: Double
        switch style {
        case .retro: base = 46
        case .pencil: base = 48
        case .glass: base = 56
        case .white: base = 44
        }
        return max(44, base * s)
    }
    /// Its centre's distance from the display's left edge, in the same
    /// points (the wider glass disc stands a little further in).
    static func inset(_ style: AppStyle) -> Double {
        switch style {
        case .retro: return 34
        case .glass: return 46
        case .pencil, .white: return 40
        }
    }
    var body: some View {
        let side = Self.side(style, s: s)
        Button(action: open) {
            ZStack {
                face
                Image(systemName: "gearshape").font(.system(size: side * 0.46, weight: style == .white ? .light : .regular))
                    .foregroundStyle(style.ink ?? ink)
            }
            .frame(width: side, height: side)
            // (Its whole square takes a finger, not the drawn circle only: a
            // touch at its edge is meant for it too.)
            .contentShape(Rectangle())
        }
        .buttonStyle(MenuPressStyle())
        .accessibilityLabel(Text("设置"))
        .accessibilityIdentifier("library-settings")
    }
    @ViewBuilder private var face: some View {
        switch style {
        case .retro:
            Circle().fill(ink.opacity(0.06)).overlay(Circle().stroke(ink.opacity(0.28), lineWidth: 1))
        case .pencil:
            PencilKeyFace(outline: SketchShape.round)
        case .glass:
            GlassFace(shape: Circle(), lift: 0.7)
        case .white:
            Circle().stroke(Color.black, lineWidth: 1).padding(0.5)
        }
    }
}

// MARK: - The library's 相机 key

/// 相机 in the library's lower right, beside 铅笔盒: a small drawing of the camera it has now, lying where the box
/// lies and drawn the look's way as the box is. Where the body chosen in its 机型 has a back of its own
/// (CameraShellSkin), the drawing is that machine — in the colour chosen on its back, where it has colours
/// (CameraMachineIcon); the other bodies (原生, the disposables, 磁带 DV) are the kind of camera they are in the
/// body's own two colours, the drawing the 机型 cards have (CameraShellIcon). Touched, the camera opens as the
/// console's 相机 tile opens it.
struct LibraryCameraKey: View {
    var s: Double
    var style: AppStyle = .retro
    var open: () -> Void
    /// A picture of the key (the render tool's): the body and the colour it shows, whatever is kept.
    var shown: CameraBody? = nil
    var shownTint: String? = nil
    @AppStorage(CameraBody.defaultsKey) private var bodyID = CameraBody.native.rawValue
    /// The colour chosen on each back that has colours, as the camera keeps it (its name; none kept: the first).
    @AppStorage("FoldArc.camera.tint.digital") private var digitalTint = ""
    @AppStorage("FoldArc.camera.tint.phone") private var phoneTint = ""
    @AppStorage("FoldArc.camera.tint.mp4") private var playerTint = ""
    /// The body the camera opens with: the one kept, while it is open to use (one only Pro has, without Pro, is
    /// put aside by the store; 原生 till then).
    private var chosen: CameraBody {
        if let shown { return shown }
        let kept = CameraBody(rawValue: bodyID) ?? .native
        return kept.isOpen ? kept : .native
    }
    /// The machine that body's back is, in the colour chosen on it; none where the body has no back of its own.
    private func machineIcon(_ camera: CameraBody) -> CameraMachineIcon? {
        guard let skin = CameraShellSkin.worn(by: camera, album: false) else { return nil }
        let kept: String
        switch skin {
        case .digital: kept = digitalTint
        case .phone: kept = phoneTint
        case .mp4: kept = playerTint
        default: kept = ""
        }
        return CameraMachineIcon(skin: skin, light: camera.swatch.0, dark: camera.swatch.1, tint: shownTint ?? kept)
    }
    /// The camera's drawing in a frame `width` by `height`, which the kind of camera fills. A machine is taller:
    /// its box (60 by 48, `unit` points each) stands on the line the other drawing stands on, nine tenths down the
    /// frame; `inDisc`, what is drawn of it is in the frame's middle instead (玻璃's round key).
    @ViewBuilder private func picture(_ camera: CameraBody, width: Double, height: Double, unit: Double, inDisc: Bool = false) -> some View {
        if let machine = machineIcon(camera) {
            let middle = Double(CameraMachineIcon.box.height) / 2
            let down = inDisc ? middle - (CameraMachineIcon.top(machine.skin) + CameraMachineIcon.foot) / 2
                              : 0.4 * height / unit - (CameraMachineIcon.foot - middle)
            machine
                .frame(width: Double(CameraMachineIcon.box.width) * unit, height: Double(CameraMachineIcon.box.height) * unit)
                .offset(y: down * unit)
                .frame(width: width, height: height)
        } else {
            CameraShellIcon(shell: camera.shell, light: camera.swatch.0, dark: camera.swatch.1)
                .frame(width: width, height: height)
        }
    }
    /// How wide it stands in each look, its touch with it (the box beside it is placed by it), never under 44.
    static func width(_ style: AppStyle, s: Double) -> Double {
        switch style {
        case .retro, .glass: return max(44, 56 * s)
        case .pencil, .white: return max(44, 58 * s)
        }
    }
    var body: some View {
        let camera = chosen
        Button(action: open) {
            face(camera)
        }
        .buttonStyle(MenuPressStyle())
        .accessibilityLabel(Text("相机"))
        .accessibilityValue(Text(verbatim: camera.title))
        .accessibilityIdentifier("library-camera")
    }
    /// A machine's unit on the shelf (its box 60 by 48 of them), and in 玻璃's round key, where it is as large as
    /// the box beside it.
    private static let machineUnit = 0.83, discUnit = 0.764
    @ViewBuilder private func face(_ camera: CameraBody) -> some View {
        let wide = Self.width(style, s: s), high = max(44, 48 * s)
        switch style {
        case .retro:
            picture(camera, width: 50 * s, height: 33 * s, unit: Self.machineUnit * s)
                .shadow(color: .black.opacity(0.28), radius: 1.5 * s, x: 0, y: 1.5 * s)
                .frame(width: wide, height: high)
                .contentShape(Rectangle())
        case .pencil:
            ZStack {
                PencilShadow().opacity(0.6)
                    .frame(width: 54 * s, height: 14 * s)
                    .offset(y: 13 * s)
                picture(camera, width: 48 * s, height: 31 * s, unit: Self.machineUnit * s)
            }
            .frame(width: wide, height: high)
            .contentShape(Rectangle())
        case .glass:
            ZStack {
                GlassFace(shape: Circle(), lift: 0.7)
                // (the kind of camera as large as a machine is here: a third larger than it was, 34 by 22)
                picture(camera, width: 44 * s, height: 28.5 * s, unit: Self.discUnit * s, inDisc: true)
            }
            .frame(width: wide, height: wide)
            .contentShape(Rectangle())
        case .white:
            picture(camera, width: 48 * s, height: 31 * s, unit: Self.machineUnit * s)
                .shadow(color: .black.opacity(0.2), radius: 1.5 * s, x: 0, y: 2 * s)
                .frame(width: wide, height: high)
                .contentShape(Rectangle())
        }
    }
}

// MARK: - The library in the looks (round 33, the fourth part)

/// The library's colours: 主题's palette in the first drawing, the look's
/// own in one of the looks (its ground, its ink, the shadows on it).
struct LibraryLook: Equatable {
    var theme: LibraryTheme
    var style: AppStyle
    init(_ theme: LibraryTheme, style: AppStyle) {
        self.theme = theme
        self.style = style
    }
    var isDark: Bool { style.isDrawn ? false : theme.isDark }
    var paper: Color {
        switch style {
        case .retro: return theme.paper
        case .pencil: return StylePaint.paper
        case .glass: return StylePaint.glassGround
        case .white: return StylePaint.whiteGround
        }
    }
    var paperDeep: Color {
        switch style {
        case .retro: return theme.paperDeep
        case .pencil: return StylePaint.paper
        case .glass: return StylePaint.glassGroundDeep
        case .white: return StylePaint.whiteGround
        }
    }
    var ink: Color {
        switch style {
        case .retro: return theme.ink
        case .pencil: return StylePaint.graphite
        case .glass: return Color(shellRGB: 0x1D1D1F)
        case .white: return .black
        }
    }
    var inkSoft: Color {
        switch style {
        case .retro: return theme.inkSoft
        case .pencil: return Color(shellRGB: 0x4A4F58)
        case .glass: return Color(shellRGB: 0x5E6066)
        case .white: return Color(shellRGB: 0x5C5C5C)
        }
    }
    var accent: Color {
        switch style {
        case .retro: return theme.accent
        case .pencil: return StylePaint.blue
        case .glass: return StylePaint.accent
        case .white: return .black
        }
    }
    /// The dark capsule a part's name is shown on.
    var bar: Color { style.isDrawn ? ink : theme.bar }
    /// The console's shadow on the ground, and how deep it is (彩铅's a plain
    /// graphite grey: its pencil grey, laid smooth over so wide a shadow,
    /// read blue on the paper).
    var shadow: Color {
        switch style {
        case .retro: return theme.shadow
        case .pencil: return Color(shellRGB: 0x50545B)
        case .glass: return StylePaint.navy
        case .white: return .black
        }
    }
    var shadowStrength: Float {
        switch style {
        case .retro: return theme.shadowStrength
        case .pencil: return 0.42
        case .glass: return 0.3
        case .white: return 0.26
        }
    }
}

/// The library's ground in one of the looks: 彩铅 the drawing paper; 玻璃 a
/// pale cool grey, deeper toward the foot, a faint wash of its one colour
/// low down where the cards stand; 白 one white.
struct LibraryStyleGround: View {
    var style: AppStyle
    var body: some View {
        Group {
            switch style {
            case .pencil:
                PaperSheet()
            case .glass:
                GeometryReader { proxy in
                    ZStack {
                        LinearGradient(colors: [StylePaint.glassGround, StylePaint.glassGroundDeep], startPoint: .top, endPoint: .bottom)
                        EllipticalGradient(colors: [StylePaint.accent.opacity(0.10), StylePaint.accent.opacity(0)])
                            .frame(width: proxy.size.width * 0.98, height: proxy.size.height * 0.56)
                            .position(x: proxy.size.width * 0.5, y: proxy.size.height * 0.8)
                    }
                }
            case .white, .retro:
                StylePaint.whiteGround
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension ShellFinish {
    /// The library's console: in one of the looks a white one (瓷白), as the
    /// looks were drawn, whatever 机身配色 holds; else the finish chosen.
    static func library(_ stored: String?, style: AppStyle) -> ShellFinish {
        style.isDrawn ? .iceWhite : (ShellFinish(rawValue: stored ?? "") ?? .aqua)
    }
}

// MARK: - 系统设置 over the whole display (round 33, the third part)

extension AppStyle {
    /// 彩铅: the pencil under a row's icon, by the row's name.
    static func pencil(for id: String) -> Color {
        let box: [Color] = [StylePaint.blue, StylePaint.green, StylePaint.yellow, StylePaint.red,
                            Color(shellRGB: 0x8B6FE0), Color(shellRGB: 0x2BB5A8), Color(shellRGB: 0x8FA3B8)]
        return box[abs(id.unicodeScalars.reduce(0) { $0 &+ Int($1.value) }) % box.count]
    }
}

/// Under the row the cursor is on, in a list of 系统设置 over the whole
/// display: 彩铅 a band of yellow pencil, 玻璃 and 白 a white plate it is
/// lifted on.
struct StyleRowHighlight: View {
    var style: AppStyle
    var on: Bool
    var body: some View {
        if on {
            switch style {
            case .pencil: PencilMarker().padding(.vertical, 3)
            case .glass: MenuChoicePlate(style: .glass, corner: 20)
            case .white, .retro: MenuChoicePlate(style: .white, corner: 18)
            }
        }
    }
}

/// A short line that says what was just done (已保存), over a program's bar:
/// in one of the looks on the look's own card — 彩铅 a drawn edge on the
/// paper, 玻璃 white with a hairline, 白 white in a black line — in its ink;
/// the first look's dark capsule under white print. Never under a caption's
/// size (`size` is given at least that).
struct StyleToast: View {
    var text: String
    var size: Double
    var s: Double
    @ScreenStyle private var style
    var body: some View {
        Text(text).font(.system(size: size, weight: .bold, design: style.isDrawn ? .default : .rounded))
            .foregroundStyle(style.isDrawn ? SystemMenuStyle.ink : Color.white)
            .padding(.horizontal, (style.isDrawn ? 12 : 10) * s).padding(.vertical, (style.isDrawn ? 5 : 4) * s)
            .background { face }
    }
    @ViewBuilder private var face: some View {
        switch style {
        case .pencil:
            ZStack {
                SketchShape.rounded(10 * s).fill(StylePaint.paper)
                SketchShape.rounded(10 * s).stroke(StylePaint.graphite, lineWidth: 1.2).padding(0.6)
            }
        case .glass:
            Capsule().fill(Color.white)
                .shadow(color: StylePaint.navy.opacity(0.14), radius: 8, x: 0, y: 4)
                .overlay(Capsule().stroke(StylePaint.navy.opacity(0.12), lineWidth: 0.5))
        case .white:
            Capsule().fill(Color.white).overlay(Capsule().stroke(Color.black, lineWidth: 1).padding(0.5))
        case .retro:
            Capsule().fill(SystemMenuStyle.ink.opacity(0.85))
        }
    }
}

/// The line between two rows of such a list.
struct StyleRowRule: View {
    var style: AppStyle
    var body: some View {
        Rectangle()
            .fill(style == .pencil ? StylePaint.graphite.opacity(0.45) : (style == .glass ? StylePaint.navy.opacity(0.09) : Color.black.opacity(0.10)))
            .frame(height: style == .pencil ? 1.2 : 1)
            .allowsHitTesting(false)
    }
}

/// A small picture of the handheld in one of the looks (风格's cards): an
/// iPhone's 掌机模式 drawn by its own parts at 390 × 844 and made small.
struct StyleMiniHandheld: View {
    var style: AppStyle
    /// 复古's picture is the console in its 机身配色.
    @AppStorage("foldarc.finish") private var finishID = ShellFinish.aqua.rawValue
    var body: some View {
        GeometryReader { proxy in
            let k = Double(proxy.size.width) / 390
            Group {
                if style.isDrawn { drawn } else { retro }
            }
            .frame(width: 390, height: 844, alignment: .topLeading)
            .scaleEffect(k, anchor: .topLeading)
        }
        .aspectRatio(390.0 / 844.0, contentMode: .fit)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    private var drawn: some View {
            ZStack(alignment: .topLeading) {
                StyleBody(style: style).frame(width: 390, height: 844)
                screen(game: true).frame(width: 370, height: 222).offset(x: 10, y: 58)
                Rectangle().fill(style.rule).frame(width: 390, height: 1).offset(y: 291)
                screen(game: false).frame(width: 300, height: 226).offset(x: 45, y: 304)
                shoulder(60, x: 10); shoulder(66, x: 74); shoulder(66, x: 250); shoulder(60, x: 320)
                StyleStickFace(style: style, held: false, offset: .zero, isCStick: false).frame(width: 104, height: 104).offset(x: 14, y: 598)
                StyleCrossFace(style: style, held: false).frame(width: 100, height: 100).offset(x: 16, y: 714)
                StyleStickFace(style: style, held: false, offset: .zero, isCStick: true).frame(width: 32, height: 32).offset(x: 198, y: 618)
                StyleDot(style: style).frame(width: 16, height: 16).offset(x: 128, y: 612)
                StyleDot(style: style).frame(width: 16, height: 16).offset(x: 128, y: 642)
                key(.x, x: 287, y: 609); key(.y, x: 239, y: 655); key(.a, x: 335, y: 655); key(.b, x: 287, y: 701)
                StyleKeyFace(style: style, corner: 16, lift: 0.6).frame(width: 64, height: 32).offset(x: 146, y: 722)
                StyleKeyFace(style: style, corner: 13, lift: 0.6).frame(width: 42, height: 26).offset(x: 304, y: 784)
            }
    }
    /// 复古, as the handheld draws itself in it: the shell in the 机身配色
    /// chosen (the inside of the lid dark on a dark shell), the screens in
    /// black rims, the dark keys, A B X Y lettered in their colours.
    private var retro: some View {
        let finish = ShellFinish(rawValue: finishID) ?? .aqua
        return ZStack(alignment: .topLeading) {
            FullScreenShellSurface(finish: finish, upper: true).frame(width: 390, height: 292)
            FullScreenShellSurface(finish: finish, lowerHalf: true).frame(width: 390, height: 552).offset(y: 292)
            retroScreen(game: true).frame(width: 370, height: 222).offset(x: 10, y: 58)
            retroScreen(game: false).frame(width: 300, height: 226).offset(x: 45, y: 304)
            ForEach([(10.0, 60.0), (74, 66), (250, 66), (320, 60)], id: \.0) { x, width in
                darkKey(RoundedRectangle(cornerRadius: 12, style: .continuous)).frame(width: width, height: 40).offset(x: x, y: 540)
            }
            ZStack {
                darkKey(Circle())
                Circle().fill(LinearGradient(colors: [Color(white: 0.86), Color(white: 0.58)], startPoint: .top, endPoint: .bottom)).padding(20)
            }
            .frame(width: 104, height: 104).offset(x: 14, y: 598)
            ZStack {
                darkKey(RoundedRectangle(cornerRadius: 6, style: .continuous)).frame(width: 34, height: 100)
                darkKey(RoundedRectangle(cornerRadius: 6, style: .continuous)).frame(width: 100, height: 34)
            }
            .frame(width: 100, height: 100).offset(x: 16, y: 714)
            darkKey(Circle()).frame(width: 32, height: 32).offset(x: 198, y: 618)
            darkKey(Circle()).frame(width: 16, height: 16).offset(x: 128, y: 612)
            darkKey(Circle()).frame(width: 16, height: 16).offset(x: 128, y: 642)
            retroKey("X", RetroHardwareInk.blue, x: 287, y: 609)
            retroKey("Y", RetroHardwareInk.green, x: 239, y: 655)
            retroKey("A", RetroHardwareInk.red, x: 335, y: 655)
            retroKey("B", RetroHardwareInk.yellow, x: 287, y: 701)
            Capsule().fill(finish.dark.opacity(0.35)).overlay(Capsule().stroke(finish.light.opacity(0.5), lineWidth: 1.5))
                .frame(width: 64, height: 32).offset(x: 146, y: 722)
            Capsule().fill(finish.dark.opacity(0.35)).overlay(Capsule().stroke(finish.light.opacity(0.5), lineWidth: 1.5))
                .frame(width: 42, height: 26).offset(x: 304, y: 784)
        }
        .environment(\.styleLock, AppStyle.retro)
    }
    private func darkKey<S: Shape>(_ shape: S) -> some View {
        shape.fill(LinearGradient(colors: [Color(shellRGB: 0x3A3B40), Color(shellRGB: 0x141518)], startPoint: .top, endPoint: .bottom))
            .overlay(shape.stroke(Color.white.opacity(0.16), lineWidth: 1.5))
            .shadow(color: Color.black.opacity(0.45), radius: 3, x: 0, y: 3)
    }
    private func retroKey(_ letter: String, _ ink: Color, x: Double, y: Double) -> some View {
        ZStack {
            darkKey(Circle())
            Text(letter).font(.system(size: 18, weight: .bold)).foregroundStyle(ink)
        }
        .frame(width: 46, height: 46)
        .offset(x: x, y: y)
    }
    private func retroScreen(game: Bool) -> some View {
        ZStack {
            if game {
                LinearGradient(colors: [Color(shellRGB: 0x173532), Color(shellRGB: 0x0C1B1A)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().fill(Color(shellRGB: 0xF2994A)).frame(width: 26, height: 26).offset(x: -90, y: 30)
                Circle().fill(Color(shellRGB: 0x7BE0B5)).frame(width: 18, height: 18).offset(x: 20, y: 10)
            } else {
                LibraryTheme.chosen.menu.paper
                VStack(spacing: 14) {
                    ForEach(0..<2) { _ in
                        HStack(spacing: 18) {
                            ForEach(0..<4) { _ in
                                RoundedRectangle(cornerRadius: 8).fill(LibraryTheme.chosen.menu.ink.opacity(0.16)).frame(width: 44, height: 40)
                            }
                        }
                    }
                }
            }
        }
        .padding(6)
        .background { RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(shellRGB: 0x0C0D0F)) }
    }
    private func screen(game: Bool) -> some View {
        ZStack {
            if game {
                LinearGradient(colors: [Color(shellRGB: 0x173532), Color(shellRGB: 0x0C1B1A)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Circle().fill(Color(shellRGB: 0xF2994A)).frame(width: 26, height: 26).offset(x: -90, y: 30)
                Circle().fill(Color(shellRGB: 0x7BE0B5)).frame(width: 18, height: 18).offset(x: 20, y: 10)
            } else {
                (MenuPalette.of(style)?.paper ?? Color.white)
                VStack(spacing: 14) {
                    ForEach(0..<2) { _ in
                        HStack(spacing: 18) {
                            ForEach(0..<4) { _ in
                                RoundedRectangle(cornerRadius: 8).fill((style.ink ?? Color.black).opacity(0.14)).frame(width: 44, height: 40)
                            }
                        }
                    }
                }
            }
        }
        .overlay { ScreenCorners(style: style) }
        .padding(6)
        .background { ScreenRim(style: style) }
    }
    private func shoulder(_ width: Double, x: Double) -> some View {
        StyleKeyFace(style: style, corner: 12, lift: 0.6).frame(width: width, height: 40).offset(x: x, y: 540)
    }
    private func key(_ key: PadButton, x: Double, y: Double) -> some View {
        ZStack {
            StyleKeyFace(style: style, patch: key.pencil?.colour, turn: key.pencil?.turn ?? 0, lift: 0.8)
            Text(key.rawValue.uppercased()).font(.system(size: 16, weight: style.letterWeight)).foregroundStyle(style.ink ?? Color.black)
        }
        .frame(width: 46, height: 46)
        .offset(x: x, y: y)
    }
}
