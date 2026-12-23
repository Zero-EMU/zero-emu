import SwiftUI

// Round 34 (the next version): how 白's egg carton is drawn. The box of keepsakes in 白 is an empty egg carton of
// moulded paper pulp, kept as a child keeps one, for small treasures. Pulp is dry and rough: its colour a warm
// off-white, grains and broken fibres in it, its edge out of true all the way round. The tray is one moulded piece:
// two rows of four cups, nearly round, each an opening, a sloping wall and a floor (no line round any of them: the
// light from the upper left makes them, the far wall in shade, the near wall lit), a narrow ridge between two cups,
// and a low post pressed up where four of them meet. On the lid's inside, what a child keeps there, each thing held
// by something of paper: the timetable on a page torn from an exercise book, taped on; a small round mirror held by
// two tabs of pulp; the postcards between four paper corners; the photos and notes under an elastic cord; strips of
// paper for folding lucky stars, and three stars folded. A thing still to come is its shape pressed into its cup's
// floor (no words in the cup); one that is on the lid leaves a paler place and a small tag. It lies open and shut as
// the ice tray does and does what it does (IceTrayOpen, StyledBoxLid: the same layouts, the same keys); each of
// IceArt's parts draws its own of these when the box is an egg carton (the environment's boxKind). The look's tint
// (IceTrayLook.Tint, kept on its own for the carton) is the pulp's colour: EggArt.Pulp.

enum EggArt {
    static let ink = Color(shellRGB: 0x111111)
    /// The small words (at least 4.5 : 1 on every pulp they lie on).
    static let soft = Color(shellRGB: 0x555555)
    /// Words written in pencil on a tag of paper.
    static let pencil = Color(shellRGB: 0x5B5347)
    /// A shadow on pulp or paper: warm.
    static let shadow = Color(shellRGB: 0x40392E)
    /// The count on the hinge's key: a small round sticker, its number in pencil.
    static let sticker = Color(shellRGB: 0xF3DC8A)
    static let stickerInk = Color(shellRGB: 0x5B4A2E)

    /// A colour to mix: red, green and blue, 0 to 1.
    struct Tone: Equatable, Sendable {
        var r: Double
        var g: Double
        var b: Double
        init(_ hex: UInt32) {
            r = Double((hex >> 16) & 0xFF) / 255
            g = Double((hex >> 8) & 0xFF) / 255
            b = Double(hex & 0xFF) / 255
        }
        init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
        var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: 1) }
        func opacity(_ a: Double) -> Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }
        /// This one with `part` of the other in it.
        func mixed(_ other: Tone, _ part: Double) -> Tone {
            Tone(r: r + (other.r - r) * part, g: g + (other.g - g) * part, b: b + (other.b - b) * part)
        }
    }

    /// The pulp in a tint: its own colour; where the light falls full on it; a cup's floor; a wall turned from the
    /// light; where a wall meets a floor; the fibres and grains in it.
    struct Pulp: Equatable, Sendable {
        var main: Tone
        var light: Tone
        var floor: Tone
        var shade: Tone
        var deep: Tone
        var fibre: Tone
        init(_ tint: IceTrayLook.Tint) {
            switch tint {
            case .clear: self.init(0xEDEAE1, 0xF7F5EE, 0xE3DFD4, 0xB4AD9F, 0x847B6B, 0x938C7D)
            case .blue: self.init(0xCFDAE0, 0xE2EAEE, 0xC2CFD7, 0x93A4AF, 0x66788A, 0x74889A)
            case .mint: self.init(0xD3DECD, 0xE6EEE1, 0xC6D3BF, 0x98A98F, 0x6B7C62, 0x7C8F72)
            case .pink: self.init(0xE6D2CE, 0xF3E4E0, 0xDBC4BF, 0xB39892, 0x8A6D66, 0x9A7B74)
            case .grey: self.init(0xD8D3C8, 0xE8E3D9, 0xCCC6BA, 0x9F988A, 0x746C5E, 0x7E776A)
            }
        }
        private init(_ main: UInt32, _ light: UInt32, _ floor: UInt32, _ shade: UInt32, _ deep: UInt32, _ fibre: UInt32) {
            self.main = Tone(main)
            self.light = Tone(light)
            self.floor = Tone(floor)
            self.shade = Tone(shade)
            self.deep = Tone(deep)
            self.fibre = Tone(fibre)
        }
    }

    // MARK: Rough edges, grain

    /// A number to draw a thing's unevenness from: the same each time for a thing of that size.
    static func seed(_ size: CGSize, _ salt: UInt64 = 0) -> UInt64 {
        UInt64(max(0, Int(Double(size.width) * 7 + Double(size.height) * 13))) &+ salt &* 977
    }

    /// The points of a closed outline about `step` apart, its curves taken in short straight pieces (the path's
    /// first closed part).
    static func outline(_ path: Path, step: Double = 3) -> [CGPoint] {
        var raw: [CGPoint] = []
        var last = CGPoint.zero
        var done = false
        path.forEach { element in
            if done { return }
            switch element {
            case .move(to: let p):
                if raw.isEmpty { raw.append(p); last = p } else { done = true }
            case .line(to: let p):
                raw.append(p); last = p
            case .quadCurve(to: let p, control: let c):
                let x0 = Double(last.x), y0 = Double(last.y), cx = Double(c.x), cy = Double(c.y), x1 = Double(p.x), y1 = Double(p.y)
                for i in 1...8 {
                    let t = Double(i) / 8, u = 1 - t
                    raw.append(CGPoint(x: u * u * x0 + 2 * u * t * cx + t * t * x1, y: u * u * y0 + 2 * u * t * cy + t * t * y1))
                }
                last = p
            case .curve(to: let p, control1: let c1, control2: let c2):
                let x0 = Double(last.x), y0 = Double(last.y), x1 = Double(p.x), y1 = Double(p.y)
                let ax = Double(c1.x), ay = Double(c1.y), bx = Double(c2.x), by = Double(c2.y)
                for i in 1...10 {
                    let t = Double(i) / 10, u = 1 - t
                    let x = u * u * u * x0 + 3 * u * u * t * ax + 3 * u * t * t * bx + t * t * t * x1
                    let y = u * u * u * y0 + 3 * u * u * t * ay + 3 * u * t * t * by + t * t * t * y1
                    raw.append(CGPoint(x: x, y: y))
                }
                last = p
            case .closeSubpath:
                done = true
            }
        }
        guard raw.count > 2 else { return raw }
        // the same outline, its points evenly apart
        var lengths: [Double] = [0]
        for i in 0..<raw.count {
            let a = raw[i], b = raw[(i + 1) % raw.count]
            lengths.append(lengths[i] + hypot(Double(b.x - a.x), Double(b.y - a.y)))
        }
        let whole = lengths[raw.count]
        guard whole > 1 else { return raw }
        let count = max(8, Int(whole / max(0.5, step)))
        var out: [CGPoint] = []
        out.reserveCapacity(count)
        var piece = 0
        for i in 0..<count {
            let at = whole * Double(i) / Double(count)
            while piece < raw.count - 1, lengths[piece + 1] < at { piece += 1 }
            let a = raw[piece], b = raw[(piece + 1) % raw.count]
            let span = lengths[piece + 1] - lengths[piece]
            let t = span > 0 ? (at - lengths[piece]) / span : 0
            out.append(CGPoint(x: Double(a.x) + (Double(b.x) - Double(a.x)) * t, y: Double(a.y) + (Double(b.y) - Double(a.y)) * t))
        }
        return out
    }

    /// An outline as pulp has it: each point moved in or out a little (a slow wobble, a small jitter), now and then a
    /// nick. `scale` makes all of it smaller for a small thing.
    static func rough(_ path: Path, seed: UInt64, jitter: Double = 0.45, wobble: Double = 0.5, nick: Double = 1.2, nicks: Double = 0.035,
                      step: Double = 3, scale: Double = 1) -> Path {
        let points = outline(path, step: step)
        let count = points.count
        guard count > 7 else { return path }
        var twice = 0.0
        for i in 0..<count {
            let a = points[i], b = points[(i + 1) % count]
            twice += Double(a.x) * Double(b.y) - Double(b.x) * Double(a.y)
        }
        let out = twice >= 0 ? 1.0 : -1.0
        var g = SeededRandom(seed: seed)
        let first = g.next() * 6.28, second = g.next() * 6.28
        var moved: [CGPoint] = []
        moved.reserveCapacity(count)
        for i in 0..<count {
            let before = points[(i + count - 1) % count], after = points[(i + 1) % count], p = points[i]
            let tx = Double(after.x - before.x), ty = Double(after.y - before.y)
            let length = max(0.0001, hypot(tx, ty))
            let nx = ty / length * out, ny = -tx / length * out
            var d = wobble * (0.6 * sin(Double(i) * 0.21 + first) + 0.4 * sin(Double(i) * 0.083 + second)) + (g.next() * 2 - 1) * jitter
            if g.next() < nicks { d -= 0.5 + g.next() * max(0, nick - 0.5) }
            d *= scale
            moved.append(CGPoint(x: Double(p.x) + nx * d, y: Double(p.y) + ny * d))
        }
        var result = Path()
        result.addLines(moved)
        result.closeSubpath()
        return result
    }

    /// The pulp's grain over `rect` (clipped by the caller): places where it lies a little thicker or thinner, grains,
    /// broken fibres. The same every time for a seed.
    static func grain(_ context: GraphicsContext, in rect: CGRect, pulp: Pulp, seed: UInt64, density: Double = 1) {
        let w = Double(rect.width), h = Double(rect.height), x0 = Double(rect.minX), y0 = Double(rect.minY)
        guard w > 8, h > 8 else { return }
        var g = SeededRandom(seed: seed)
        let area = w * h
        let dark = Color(shellRGB: 0xADA796), pale = Color(shellRGB: 0xFFFEF7)
        for _ in 0..<min(90, Int(area / 2100)) {
            let x = x0 + g.next() * w, y = y0 + g.next() * h, r = 18 + g.next() * 17
            let isDark = g.next() < 0.5
            let a = isDark ? 0.03 + g.next() * 0.02 : 0.05 + g.next() * 0.03
            let colour = isDark ? dark : pale
            context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)),
                         with: .radialGradient(Gradient(colors: [colour.opacity(a), colour.opacity(0)]), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r))
        }
        // (grains and fibres gathered into a few paths: each path is drawn once)
        var grains = [Path(), Path(), Path(), Path()]
        for _ in 0..<min(9000, Int(area / 10000 * 420 * density)) {
            let x = x0 + g.next() * w, y = y0 + g.next() * h
            let ra = 0.2 + g.next() * 0.4, rb = 0.18 + g.next() * 0.27
            let isDark = g.next() < 0.66, strong = g.next() < 0.5
            grains[(isDark ? 0 : 2) + (strong ? 1 : 0)].addEllipse(in: CGRect(x: x - ra, y: y - rb, width: 2 * ra, height: 2 * rb))
        }
        context.fill(grains[0], with: .color(pulp.fibre.opacity(0.07)))
        context.fill(grains[1], with: .color(pulp.fibre.opacity(0.12)))
        context.fill(grains[2], with: .color(Color.white.opacity(0.11)))
        context.fill(grains[3], with: .color(Color.white.opacity(0.16)))
        var fibres = [Path(), Path(), Path(), Path()]
        for _ in 0..<min(900, Int(area / 10000 * 36 * density)) {
            let x = x0 + g.next() * w, y = y0 + g.next() * h
            let long = g.next() < 0.12
            let length = long ? 3.5 + g.next() * 2.5 : 1.2 + g.next() * 2.2
            let turn = g.next() * Double.pi, bend = (g.next() - 0.5) * 0.6 * length
            let isDark = g.next() < 0.62, strong = g.next() < 0.5
            let dx = cos(turn) * length / 2, dy = sin(turn) * length / 2
            let index = (isDark ? 0 : 2) + (strong ? 1 : 0)
            fibres[index].move(to: CGPoint(x: x - dx, y: y - dy))
            fibres[index].addQuadCurve(to: CGPoint(x: x + dx, y: y + dy), control: CGPoint(x: x - sin(turn) * bend, y: y + cos(turn) * bend))
        }
        context.stroke(fibres[0], with: .color(pulp.fibre.opacity(0.12)), style: StrokeStyle(lineWidth: 0.35, lineCap: .round))
        context.stroke(fibres[1], with: .color(pulp.fibre.opacity(0.17)), style: StrokeStyle(lineWidth: 0.45, lineCap: .round))
        context.stroke(fibres[2], with: .color(Color.white.opacity(0.14)), style: StrokeStyle(lineWidth: 0.35, lineCap: .round))
        context.stroke(fibres[3], with: .color(Color.white.opacity(0.19)), style: StrokeStyle(lineWidth: 0.45, lineCap: .round))
    }

    /// A drawing's own frame within a canvas that reaches `over` points past it on every side (a rough edge, a
    /// shadow): the context moved to the frame's corner, and the frame's size.
    static func within(_ context: GraphicsContext, _ size: CGSize, over: Double) -> (context: GraphicsContext, size: CGSize) {
        var inner = context
        inner.translateBy(x: over, y: over)
        return (inner, CGSize(width: max(0, Double(size.width) - 2 * over), height: max(0, Double(size.height) - 2 * over)))
    }

    /// A shape, and what tells it from another of its kind (its corners, its style): a drawing made from it is the
    /// same drawing while that is the same. (The pulp's drawings are kept, each drawn once: PieceArt, CupArt,
    /// PostArt, LidArt are made again only when their size, their shape or their pulp is another, whatever else
    /// about the box changes.)
    struct Form<S: InsettableShape>: Equatable {
        var shape: S
        var key: String
        init(_ shape: S) {
            self.shape = shape
            key = String(describing: shape)
        }
        static func == (a: Form, b: Form) -> Bool { a.key == b.key }
    }

    /// A piece of pulp in a shape, drawn (piece): reaching `over` points past its frame; `lip`, how far in from its
    /// edge a line is pressed (0: none).
    struct PieceArt<S: InsettableShape>: View, Equatable {
        var form: Form<S>
        var pulp: Pulp
        var lift: Double
        var lip = 0.0
        var darker = 0.0
        var over: Double
        var body: some View {
            Canvas { context, size in
                let own = EggArt.within(context, size, over: over)
                let rect = CGRect(origin: .zero, size: own.size)
                EggArt.piece(own.context, form.shape.path(in: rect), lipped: lip > 0 ? form.shape.inset(by: lip).path(in: rect) : nil,
                             size: own.size, pulp: pulp, lift: lift, darker: darker)
            }
            .padding(-over)
        }
    }

    /// A piece of pulp: its rough outline filled (a little lighter toward the upper left), its grain, its thickness
    /// showing along its lower right, a few fibres standing out of its edge; with `lip`, a line pressed a little way
    /// in from its edge; with `lift`, its shadow on what is under it.
    static func piece(_ context: GraphicsContext, _ smooth: Path, lipped: Path?, size: CGSize, pulp: Pulp, lift: Double, darker: Double = 0) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 2, h > 2 else { return }
        let small = min(1, min(w, h) / 90)
        let base = seed(size)
        let edge = rough(smooth, seed: base, scale: small)
        let top = pulp.light.mixed(pulp.shade, darker), foot = pulp.main.mixed(pulp.shade, darker)
        let fill = GraphicsContext.Shading.linearGradient(Gradient(colors: [top.color, foot.color]), startPoint: .zero, endPoint: CGPoint(x: w * 0.55, y: h * 0.55))
        if lift > 0 {
            var under = context
            under.addFilter(.shadow(color: shadow.opacity(0.22), radius: 7 * lift, x: 1.5 * lift, y: 5 * lift))
            under.fill(edge, with: fill)
        }
        context.fill(edge, with: fill)
        var inner = context
        inner.clip(to: edge)
        grain(inner, in: CGRect(x: 0, y: 0, width: w, height: h), pulp: pulp, seed: base &+ 11)
        if let lipped {
            let line = rough(lipped, seed: base &+ 5, jitter: 0.25, wobble: 0.35, nicks: 0, scale: small)
            var lit = context
            lit.translateBy(x: 0.9, y: 1.0)
            lit.stroke(line, with: .color(Color.white.opacity(0.55)), lineWidth: 0.9)
            context.stroke(line, with: .color(pulp.deep.opacity(0.22)), lineWidth: 0.9)
        }
        // its thickness: a hair of shade along the lower right
        context.drawLayer { layer in
            layer.fill(edge, with: .color(pulp.deep.opacity(0.30)))
            var cut = layer
            cut.blendMode = .destinationOut
            cut.fill(edge.offsetBy(dx: -0.8, dy: -1.0), with: .color(Color.black))
        }
        // a few fibres standing out of the edge
        let points = outline(edge, step: 3)
        if points.count > 20, small >= 0.6 {
            var g = SeededRandom(seed: base &+ 3)
            var hairs = Path()
            for _ in 0..<(points.count / 20) {
                let i = min(points.count - 1, Int(g.next() * Double(points.count)))
                let p = points[i], q = points[(i + 1) % points.count]
                let tx = Double(q.x - p.x), ty = Double(q.y - p.y), length = max(0.0001, hypot(tx, ty))
                let reach = 1.0 + g.next() * 1.6, lean = (g.next() - 0.5) * 1.6
                hairs.move(to: p)
                hairs.addLine(to: CGPoint(x: Double(p.x) + ty / length * reach + tx / length * lean, y: Double(p.y) - tx / length * reach + ty / length * lean))
            }
            context.stroke(hairs, with: .color(foot.opacity(0.9)), style: StrokeStyle(lineWidth: 0.4, lineCap: .round))
        }
    }

    // MARK: The boards

    /// The display's ground behind the carton: 白's.
    struct Ground: View {
        var body: some View { StylePaint.whiteGround }
    }

    /// A board of pulp (the lid's inside, a knuckle of the hinge): where it is the lid itself (`lift` 1), a line
    /// pressed a little way in from its edge.
    struct Board<S: InsettableShape>: View {
        var shape: S
        var lift = 1.0
        @Environment(\.icePalette) private var palette
        var body: some View {
            PieceArt(form: Form(shape), pulp: Pulp(palette.tint), lift: lift, lip: lift >= 1 ? 7 : 0, over: 26).equatable()
        }
    }

    /// A place on the board where things are kept (the postcards', the photos'): the pulp itself, nothing drawn (the
    /// corners that hold the postcards and the cord over the photos are the carton's own: Corners, Cord).
    struct Hollow<S: InsettableShape>: View {
        var shape: S
        var body: some View { Color.clear }
    }

    /// The tray: the carton's lower half, one moulded piece (its cups and posts lie on it: Cup, Post).
    struct Tray<S: InsettableShape>: View {
        var shape: S
        @Environment(\.icePalette) private var palette
        var body: some View {
            PieceArt(form: Form(shape), pulp: Pulp(palette.tint), lift: 1, over: 26).equatable()
        }
    }
    /// One of the two trays stacked under it, seen at its foot.
    struct TrayEdge<S: InsettableShape>: View {
        var shape: S
        @Environment(\.icePalette) private var palette
        var body: some View {
            PieceArt(form: Form(shape), pulp: Pulp(palette.tint), lift: 0.25, darker: 0.10, over: 8).equatable()
        }
    }

    // MARK: The cups, the posts

    /// A cup's opening in a well's frame: nearly round and a little out of true, reaching a little over the frame
    /// (the ridge between two cups is narrow), never much longer one way than the other (a low wide well, the
    /// carton held across, keeps a round cup in its middle). The path, and its half width and half height.
    static func opening(_ size: CGSize, seed: UInt64) -> (path: Path, a: Double, b: Double) {
        let w = Double(size.width), h = Double(size.height)
        let grow = min(w, h) * 0.035
        var a = w / 2 + grow, b = h / 2 + grow
        if a > b * 1.15 { a = b * 1.15 }
        if b > a * 1.15 { b = a * 1.15 }
        return (blob(CGPoint(x: w / 2, y: h / 2), a, b, power: 2.15, seed: seed, wobble: 0.014), a, b)
    }
    /// Where a cup's things lie in its well's frame: the frame itself, but never much longer one way than the other
    /// (in a low wide well, the carton held across, the cup keeps to the middle: opening), so that nothing lies out
    /// on the ridge.
    static func room(in rect: CGRect) -> CGRect {
        let w = Double(rect.width), h = Double(rect.height)
        let rw = min(w, h * 1.15), rh = min(h, w * 1.15)
        return CGRect(x: Double(rect.midX) - rw / 2, y: Double(rect.midY) - rh / 2, width: rw, height: rh)
    }
    /// A shape between an oval and a rounded square about a point, a little out of true.
    static func blob(_ middle: CGPoint, _ a: Double, _ b: Double, power: Double, seed: UInt64, wobble: Double) -> Path {
        var g = SeededRandom(seed: seed)
        let p1 = g.next() * 6.28, p2 = g.next() * 6.28, p3 = g.next() * 6.28
        var points: [CGPoint] = []
        points.reserveCapacity(96)
        for i in 0..<96 {
            let t = 2 * Double.pi * Double(i) / 96
            let c = cos(t), s = sin(t)
            var r = pow(pow(abs(c), power) + pow(abs(s), power), -1 / power)
            r *= 1 + wobble * sin(2 * t + p1) + wobble * 0.7 * sin(3 * t + p2) + wobble * 0.4 * sin(5 * t + p3)
            points.append(CGPoint(x: Double(middle.x) + a * r * c, y: Double(middle.y) + b * r * s))
        }
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }

    /// A cup of the carton, in its well's frame: its wall from shade at the upper left to light at the lower right,
    /// its floor flatter and nearer the lower right, the far wall's shade a crescent deepest where it meets the
    /// floor, the near wall lit along a narrow crescent, the ridge's own edge catching the light just outside the
    /// opening's upper left; the pulp's grain over all of it. No line anywhere.
    static func cup(_ context: GraphicsContext, size: CGSize, pulp: Pulp, seed: UInt64) {
        let w = Double(size.width), h = Double(size.height), s = min(w, h)
        guard s > 6 else { return }
        let o = opening(size, seed: seed)
        let open = o.path
        let from = CGPoint(x: w / 2 - o.a, y: h / 2 - o.b), to = CGPoint(x: w / 2 + o.a, y: h / 2 + o.b)
        context.fill(open, with: .linearGradient(Gradient(stops: [
            .init(color: pulp.floor.mixed(pulp.shade, 0.55).color, location: 0), .init(color: pulp.floor.color, location: 0.5), .init(color: pulp.light.color, location: 1)]),
                                                 startPoint: from, endPoint: to))
        let k = s / 75
        // the floor
        let bed = blob(CGPoint(x: w / 2 + 1.6 * k, y: h / 2 + 1.9 * k), o.a * 0.60, o.b * 0.60, power: 2.3, seed: seed &+ 7, wobble: 0.02)
        context.drawLayer { layer in
            layer.clip(to: open)
            layer.addFilter(.blur(radius: 2.6 * k))
            layer.fill(bed, with: .color(pulp.floor.opacity(0.8)))
        }
        // the far wall's shade
        context.drawLayer { layer in
            layer.clip(to: open)
            layer.addFilter(.blur(radius: 2.4 * k))
            layer.fill(open, with: .color(pulp.shade.opacity(0.5)))
            var cut = layer
            cut.blendMode = .destinationOut
            cut.fill(open.offsetBy(dx: 7.5 * k, dy: 8.5 * k), with: .color(Color.black))
        }
        // deepest where the wall meets the floor
        context.drawLayer { layer in
            layer.clip(to: open)
            layer.addFilter(.blur(radius: 2.0 * k))
            layer.fill(open.offsetBy(dx: 3.5 * k, dy: 4.0 * k),
                       with: .linearGradient(Gradient(colors: [pulp.deep.opacity(0.34), pulp.deep.opacity(0)]), startPoint: from, endPoint: CGPoint(x: w / 2, y: h / 2)))
            var cut = layer
            cut.blendMode = .destinationOut
            cut.fill(open.offsetBy(dx: 8.5 * k, dy: 9.5 * k), with: .color(Color.black))
        }
        // the near wall, lit
        context.drawLayer { layer in
            layer.clip(to: open)
            layer.addFilter(.blur(radius: 1.3 * k))
            layer.fill(open, with: .color(pulp.light.opacity(0.5)))
            var cut = layer
            cut.blendMode = .destinationOut
            cut.fill(open.offsetBy(dx: -3.6 * k, dy: -4.2 * k), with: .color(Color.black))
        }
        // the ridge's edge, lit just outside the opening's upper left
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 0.35 * k))
            layer.fill(open.offsetBy(dx: -0.9 * k, dy: -1.0 * k), with: .color(pulp.light.opacity(0.55)))
            var cut = layer
            cut.blendMode = .destinationOut
            cut.fill(open, with: .color(Color.black))
        }
        if s >= 30 {
            var inner = context
            inner.clip(to: open)
            grain(inner, in: CGRect(x: w / 2 - o.a, y: h / 2 - o.b, width: 2 * o.a, height: 2 * o.b), pulp: pulp, seed: seed &+ 77, density: 1.25)
        }
    }

    /// A cup of the carton (IceArt.Cell under an egg carton). `place`: which of the tray's cups it is (each is a
    /// little out of true in its own way, the same every time).
    struct Cup<S: InsettableShape>: View {
        var shape: S
        var place = 0
        @Environment(\.icePalette) private var palette
        var body: some View {
            CupArt(pulp: Pulp(palette.tint), place: place).equatable()
        }
    }
    /// A cup, drawn (cup).
    struct CupArt: View, Equatable {
        var pulp: Pulp
        var place: Int
        var body: some View {
            Canvas { context, size in
                let own = EggArt.within(context, size, over: 8)
                EggArt.cup(own.context, size: own.size, pulp: pulp, seed: UInt64(100 + place))
            }
            .padding(-8)
        }
    }

    /// The post of pulp pressed up where four cups meet: a low pyramid, its four ridges running along the gaps
    /// between the cups (up, right, down, left), its four faces looking into the four cups, a small flat top; lit
    /// from the upper left, its shadow falling toward the cup on its lower right. Drawn in a square frame, as large
    /// as the place between four cups (about 44 points at the design's size).
    struct Post: View {
        var place = 0
        @Environment(\.icePalette) private var palette
        var body: some View {
            PostArt(pulp: Pulp(palette.tint), place: place).equatable()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
    /// A post, drawn (post).
    struct PostArt: View, Equatable {
        var pulp: Pulp
        var place: Int
        var body: some View {
            Canvas { context, size in
                let own = EggArt.within(context, size, over: 8)
                EggArt.post(own.context, size: own.size, pulp: pulp, seed: UInt64(300 + place))
            }
            .padding(-8)
        }
    }
    static func post(_ context: GraphicsContext, size: CGSize, pulp: Pulp, seed: UInt64) {
        let d = Double(min(size.width, size.height))
        guard d > 6 else { return }
        let cx = Double(size.width) / 2, cy = Double(size.height) / 2
        let k = d / 44
        let reach = 17 * k, top = 6.2 * k
        var g = SeededRandom(seed: seed)
        func near(_ x: Double, _ y: Double, _ by: Double) -> CGPoint {
            CGPoint(x: x + (g.next() * 2 - 1) * by * k, y: y + (g.next() * 2 - 1) * by * k)
        }
        let north = near(cx, cy - reach, 0.9), east = near(cx + reach, cy, 0.9), south = near(cx, cy + reach, 0.9), west = near(cx - reach, cy, 0.9)
        let tn = near(cx, cy - top, 0.65), te = near(cx + top, cy, 0.65), ts = near(cx, cy + top, 0.65), tw = near(cx - top, cy, 0.65)
        /// A face: from one foot to the next along a line bowed a little toward the middle (the cup's rim there),
        /// then back along the top's edge.
        func face(_ a: CGPoint, _ b: CGPoint, _ tb: CGPoint, _ ta: CGPoint) -> Path {
            let mx = (Double(a.x) + Double(b.x)) / 2, my = (Double(a.y) + Double(b.y)) / 2
            var path = Path()
            path.move(to: a)
            path.addQuadCurve(to: b, control: CGPoint(x: mx + (cx - mx) * 0.2, y: my + (cy - my) * 0.2))
            path.addLine(to: tb)
            path.addLine(to: ta)
            path.closeSubpath()
            return path
        }
        let nw = face(west, north, tn, tw), ne = face(north, east, te, tn), se = face(east, south, ts, te), sw = face(south, west, tw, ts)
        var whole = Path()
        whole.addPath(nw); whole.addPath(ne); whole.addPath(se); whole.addPath(sw)
        var flat = Path()
        flat.addLines([tn, te, ts, tw])
        flat.closeSubpath()
        whole.addPath(flat)
        // its shadow, to the lower right
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 2.4 * k))
            layer.fill(whole.offsetBy(dx: 2.6 * k, dy: 3.4 * k), with: .color(pulp.deep.opacity(0.36)))
        }
        // the four faces, softened a little where they meet
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 0.55 * k))
            layer.fill(nw, with: .color(pulp.light.color))
            layer.fill(ne, with: .color(pulp.main.mixed(pulp.light, 0.45).color))
            layer.fill(sw, with: .color(pulp.main.mixed(pulp.shade, 0.38).color))
            layer.fill(se, with: .color(pulp.shade.mixed(pulp.deep, 0.20).color))
            layer.fill(flat, with: .color(pulp.light.mixed(pulp.main, 0.5).color))
        }
        // the top's edges: lit on its upper left, a hair of shade on its lower right
        context.drawLayer { layer in
            layer.fill(flat, with: .color(Color.white.opacity(0.6)))
            var cut = layer
            cut.blendMode = .destinationOut
            cut.fill(flat.offsetBy(dx: 0.8 * k, dy: 0.9 * k), with: .color(Color.black))
        }
        context.drawLayer { layer in
            layer.fill(flat, with: .color(pulp.deep.opacity(0.25)))
            var cut = layer
            cut.blendMode = .destinationOut
            cut.fill(flat.offsetBy(dx: -0.8 * k, dy: -0.9 * k), with: .color(Color.black))
        }
        if d >= 30 {
            var inner = context
            inner.clip(to: whole)
            grain(inner, in: CGRect(x: cx - reach, y: cy - reach, width: 2 * reach, height: 2 * reach), pulp: pulp, seed: seed &+ 5, density: 1.2)
        }
    }

    // MARK: What a cup holds besides a thing

    /// A thing still to come: its shape pressed into the pulp (its upper-left edge in shade, its lower-right edge
    /// lit), no colour. `picture`: the thing's own picture, whose shape it takes.
    struct Pressed: View {
        var picture: Image
        var width: Double
        var height: Double
        @Environment(\.icePalette) private var palette
        var body: some View {
            let pulp = Pulp(palette.tint)
            let lean = min(1.3, max(0.6, min(width, height) / 50))
            ZStack {
                pulp.shade.opacity(0.13).mask { picture.resizable() }
                ZStack {
                    pulp.deep.opacity(0.42).mask { picture.resizable() }
                    picture.resizable().offset(x: 1.1 * lean, y: 1.3 * lean).blendMode(.destinationOut)
                }
                .compositingGroup()
                ZStack {
                    pulp.light.opacity(0.85).mask { picture.resizable() }
                    picture.resizable().offset(x: -1.0 * lean, y: -1.2 * lean).blendMode(.destinationOut)
                }
                .compositingGroup()
            }
            .frame(width: width, height: height)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// Where a thing was, while it is on the lid: the place it left, a little paler than the floor.
    struct Trace: View {
        var picture: Image
        var width: Double
        var height: Double
        @Environment(\.icePalette) private var palette
        var body: some View {
            Pulp(palette.tint).light.opacity(0.55)
                .mask { picture.resizable() }
                .blur(radius: 0.8)
                .frame(width: width, height: height)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// Where a cube was (IceArt.Print under an egg carton, where no thing's picture is at hand): a paler place.
    struct Print<S: InsettableShape>: View {
        var shape: S
        @Environment(\.icePalette) private var palette
        var body: some View {
            shape.fill(Pulp(palette.tint).light.opacity(0.5)).blur(radius: 0.8)
        }
    }

    /// A small tag of paper with a word on it in pencil, lying a little askew.
    struct Tag: View {
        var text: String
        var size = 11.0
        var turn = -4.0
        var ink = EggArt.pencil
        var bold = false
        var body: some View {
            let shape = RoundedRectangle(cornerRadius: 1.6, style: .continuous)
            Text(verbatim: text)
                .font(.system(size: size, weight: bold ? .bold : .medium))
                .foregroundStyle(ink)
                .padding(.horizontal, 4.5).padding(.vertical, 2.5)
                .background(shape.fill(Color(shellRGB: 0xFBF6E6)).shadow(color: EggArt.shadow.opacity(0.28), radius: 0.9, x: 0.5, y: 1.1))
                .overlay(shape.strokeBorder(Color(shellRGB: 0xB9B09A).opacity(0.5), lineWidth: 0.5))
                .fixedSize()
                .rotationEffect(.degrees(turn))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// The small mark of something new: a tag, 新 in red pencil.
    struct NewMark: View {
        var body: some View {
            Text("新")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Color(shellRGB: 0xC8473C))
                .padding(.horizontal, 4.5).padding(.vertical, 2.5)
                .background(RoundedRectangle(cornerRadius: 1.6, style: .continuous).fill(Color(shellRGB: 0xFBF6E6))
                    .shadow(color: EggArt.shadow.opacity(0.28), radius: 0.9, x: 0.5, y: 1.1))
                .overlay(RoundedRectangle(cornerRadius: 1.6, style: .continuous).strokeBorder(Color(shellRGB: 0xB9B09A).opacity(0.5), lineWidth: 0.5))
                .fixedSize()
                .rotationEffect(.degrees(9))
                .accessibilityHidden(true)
        }
    }

    /// How a thing lies in its cup: put there by hand, a little askew, the same way every time.
    static func lean(_ name: String) -> Double {
        var g = SeededRandom(seed: name.unicodeScalars.reduce(UInt64(7)) { $0 &* 31 &+ UInt64($1.value) })
        return (g.next() - 0.5) * 11
    }

    /// Where the keys' cursor is: a black line round it (only when a key put it there).
    struct CursorRing<S: Shape>: View {
        var shape: S
        var body: some View {
            shape.fill(Color.black.opacity(0.05))
                .overlay(shape.stroke(Color.black.opacity(0.8), lineWidth: 2))
                .phaseAnimator([1.0, 0.5]) { view, phase in view.opacity(phase) } animation: { _ in .easeInOut(duration: 0.8) }
                .allowsHitTesting(false)
        }
    }

    // MARK: On the lid's inside

    /// A page torn from an exercise book: its top edge torn in small teeth, six holes half cut along its left.
    struct TornPage: Shape {
        var seed: UInt64 = 3
        func path(in rect: CGRect) -> Path {
            var g = SeededRandom(seed: seed)
            let x = Double(rect.minX), y = Double(rect.minY), w = Double(rect.width), h = Double(rect.height)
            var points: [CGPoint] = []
            let teeth = max(4, Int(w / 2.4))
            for i in 0...teeth {
                let dy = (i > 0 && i < teeth) ? g.next() * 1.3 : 0
                points.append(CGPoint(x: x + w * Double(i) / Double(teeth), y: y + dy))
            }
            points.append(CGPoint(x: x + w + (g.next() - 0.5) * 0.4, y: y + h * 0.5))
            points.append(CGPoint(x: x + w, y: y + h))
            points.append(CGPoint(x: x + w * 0.5, y: y + h + (g.next() - 0.5) * 0.5))
            points.append(CGPoint(x: x, y: y + h))
            let holes = 6
            let r = min(2.6, h / 30)
            for i in 0..<holes {
                let hy = y + h - h * (Double(i) + 0.5) / Double(holes)
                for step in 0...8 {
                    let a = Double.pi / 2 - Double.pi * Double(step) / 8
                    points.append(CGPoint(x: x + r * cos(a) * 0.9, y: hy + r * sin(a)))
                }
            }
            var path = Path()
            path.addLines(points)
            path.closeSubpath()
            return path
        }
    }

    /// A piece of tape: pale yellow, a little seen through, its two short ends torn.
    struct Tape: View {
        var seed: UInt64 = 1
        var body: some View {
            Canvas { context, size in
                let w = Double(size.width), h = Double(size.height)
                var g = SeededRandom(seed: seed)
                var points: [CGPoint] = [CGPoint(x: 1, y: 0), CGPoint(x: w - 1, y: 0)]
                for i in 1...4 { points.append(CGPoint(x: w - 1 + (g.next() * 2 - 1) * 0.9, y: h * Double(i) / 5)) }
                points.append(CGPoint(x: w - 1, y: h)); points.append(CGPoint(x: 1, y: h))
                for i in 1...4 { points.append(CGPoint(x: 1 + (g.next() * 2 - 1) * 0.9, y: h - h * Double(i) / 5)) }
                var path = Path()
                path.addLines(points)
                path.closeSubpath()
                context.fill(path, with: .color(Color(shellRGB: 0xE2CF95).opacity(0.62)))
                context.drawLayer { layer in
                    layer.fill(path, with: .color(Color.white.opacity(0.35)))
                    var cut = layer
                    cut.blendMode = .destinationOut
                    cut.fill(path.offsetBy(dx: 0.5, dy: 0.6), with: .color(Color.black))
                }
                context.drawLayer { layer in
                    layer.fill(path, with: .color(Color(shellRGB: 0xB79F5C).opacity(0.30)))
                    var cut = layer
                    cut.blendMode = .destinationOut
                    cut.fill(path.offsetBy(dx: -0.5, dy: -0.6), with: .color(Color.black))
                }
            }
            .shadow(color: EggArt.shadow.opacity(0.16), radius: 0.8, x: 0.4, y: 0.9)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// The timetable: a page torn from an exercise book, taped onto the lid a little askew — cream paper, ruled in a
    /// pale blue, its title in a serif face, a small red star someone drew by one lesson; what is written in it in
    /// the handwriting. Its parts lie where the ice tray's card has them.
    struct TimetableCard: View {
        var cells: [String]
        var s: Double
        var hand: (Double) -> Font
        private static let rule = Color(shellRGB: 0x86A3B1)
        var body: some View {
            GeometryReader { proxy in
                let w = Double(proxy.size.width), h = Double(proxy.size.height)
                let pad = 10 * s, titleH = 22 * s, headH = 16 * s
                let gridW = w - 2 * pad, gridTop = titleH + 3 * s
                let rowH = (h - gridTop - headH - 7 * s) / Double(PencilTimetable.lessons)
                let colW = gridW / Double(PencilTimetable.days)
                let page = TornPage()
                ZStack(alignment: .topLeading) {
                    page.fill(Color(shellRGB: 0xF8F2DE))
                        .shadow(color: EggArt.shadow.opacity(0.24), radius: 2 * s, x: 1 * s, y: 2 * s)
                    page.fill(LinearGradient(colors: [Color(shellRGB: 0xE9DFC2).opacity(0), Color(shellRGB: 0xE9DFC2).opacity(0.32)], startPoint: .top, endPoint: .bottom))
                    Path { p in
                        for j in 1..<PencilTimetable.lessons {
                            let y = gridTop + headH + rowH * Double(j)
                            p.move(to: CGPoint(x: pad - 2, y: y)); p.addLine(to: CGPoint(x: w - pad + 2, y: y))
                        }
                    }
                    .stroke(Self.rule.opacity(0.55), lineWidth: 0.5)
                    Path { p in
                        for y in [gridTop, gridTop + headH, gridTop + headH + rowH * Double(PencilTimetable.lessons)] {
                            p.move(to: CGPoint(x: pad - 2, y: y)); p.addLine(to: CGPoint(x: w - pad + 2, y: y))
                        }
                    }
                    .stroke(Self.rule.opacity(0.8), lineWidth: 0.6)
                    Path { p in
                        for i in 1..<PencilTimetable.days {
                            let x = pad + colW * Double(i)
                            p.move(to: CGPoint(x: x, y: gridTop)); p.addLine(to: CGPoint(x: x, y: gridTop + headH + rowH * Double(PencilTimetable.lessons)))
                        }
                    }
                    .stroke(Self.rule.opacity(0.32), lineWidth: 0.5)
                    Text("课程表").font(.system(size: max(13, 13.5 * s), weight: .medium, design: .serif)).foregroundStyle(Color(shellRGB: 0x42576B))
                        .frame(width: w, height: titleH).offset(y: 3 * s)
                    ForEach(0..<PencilTimetable.days, id: \.self) { day in
                        Text(verbatim: PencilTimetable.dayNames[day]).font(.system(size: max(11, 11 * s), weight: .medium)).foregroundStyle(Color(shellRGB: 0x50504B))
                            .frame(width: colW, height: headH)
                            .position(x: pad + colW * (Double(day) + 0.5), y: gridTop + headH / 2)
                    }
                    ForEach(0..<PencilTimetable.count, id: \.self) { index in
                        if index < cells.count, !cells[index].isEmpty {
                            let day = index % PencilTimetable.days, lesson = index / PencilTimetable.days
                            Text(verbatim: cells[index]).font(hand(max(11, 11.5 * s))).foregroundStyle(Color(shellRGB: 0x2E2E2A).opacity(0.92))
                                .lineLimit(1).minimumScaleFactor(0.6)
                                .frame(width: colW - 2, height: rowH)
                                .position(x: pad + colW * (Double(day) + 0.5), y: gridTop + headH + rowH * (Double(lesson) + 0.5))
                        }
                    }
                    Star(points: 5, inner: 0.45).fill(Color(shellRGB: 0xC8473C).opacity(0.8))
                        .frame(width: 7 * s, height: 7 * s)
                        .position(x: w - pad - colW * 0.16, y: gridTop + headH + rowH * (Double(PencilTimetable.lessons) - 0.5))
                    Tape(seed: 4).frame(width: 27 * s, height: 9.5 * s).rotationEffect(.degrees(-36)).position(x: 8 * s, y: 3 * s)
                    Tape(seed: 5).frame(width: 27 * s, height: 9.5 * s).rotationEffect(.degrees(-33)).position(x: w - 7 * s, y: h - 3 * s)
                }
                .rotationEffect(.degrees(-2))
            }
        }
    }

    /// A plain star of `points` points, its inner corners `inner` of the way out.
    struct Star: Shape {
        var points: Int
        var inner: Double
        func path(in rect: CGRect) -> Path {
            let cx = Double(rect.midX), cy = Double(rect.midY), r = Double(min(rect.width, rect.height)) / 2
            var path = Path()
            for i in 0..<(points * 2) {
                let a = -Double.pi / 2 + Double(i) * Double.pi / Double(points)
                let reach = i % 2 == 0 ? r : r * inner
                let p = CGPoint(x: cx + reach * cos(a), y: cy + reach * sin(a))
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.closeSubpath()
            return path
        }
    }

    /// The mirror's face, shut: a rim of old silver lit from the upper left, the glass pale toward the upper left and
    /// a cooler grey toward the lower right, the rim's shade on it, two bands of light across it from the lower left
    /// to the upper right. Open, the glass is what the camera sees (`glass`), the rim round it.
    struct MirrorFace<Glass: View>: View {
        var open: Bool
        var glass: Glass
        init(open: Bool, @ViewBuilder glass: () -> Glass) { self.open = open; self.glass = glass() }
        var body: some View {
            GeometryReader { proxy in
                let d = Double(min(proxy.size.width, proxy.size.height)), rim = max(2.4, d * 0.034)
                ZStack {
                    Circle().fill(LinearGradient(colors: [Color(shellRGB: 0xDDDAD2), Color(shellRGB: 0x8F8B82)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Circle().strokeBorder(Color(shellRGB: 0x6F6B63).opacity(0.35), lineWidth: 0.5)
                    ZStack {
                        if open {
                            glass
                        } else {
                            LinearGradient(colors: [Color(shellRGB: 0xF0F4F5), Color(shellRGB: 0xAEBCC5)], startPoint: .topLeading, endPoint: .bottomTrailing)
                            Canvas { context, size in
                                let w = Double(size.width), h = Double(size.height), r = min(w, h) / 2
                                var bands = context
                                bands.translateBy(x: w / 2, y: h / 2)
                                bands.rotate(by: .degrees(-45))
                                bands.addFilter(.blur(radius: r * 0.05))
                                bands.fill(Path(CGRect(x: -r * 1.2, y: -r * 0.18 - r * 0.12, width: r * 2.4, height: r * 0.24)), with: .color(Color.white.opacity(0.62)))
                                bands.fill(Path(CGRect(x: -r * 1.2, y: r * 0.14 - r * 0.028, width: r * 2.4, height: r * 0.056)), with: .color(Color.white.opacity(0.5)))
                            }
                        }
                        // the rim's shade on the glass along its upper left
                        Circle().strokeBorder(Color(shellRGB: 0x5C6A74).opacity(0.30), lineWidth: 2.4)
                            .blur(radius: 1.2)
                            .offset(x: 1.4, y: 1.6)
                    }
                    .clipShape(Circle())
                    .padding(rim)
                }
                .frame(width: d, height: d)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
            }
        }
    }
    /// The two tabs of pulp that hold the mirror, either side of it: each a strap of the board's own pulp, rising
    /// out of the board beside the mirror (no edge there: it is the board) and ending over the mirror's rim, its
    /// shadow on the glass. They reach a little past the mirror's frame.
    struct MirrorTabs: View {
        @Environment(\.icePalette) private var palette
        var body: some View {
            let pulp = Pulp(palette.tint)
            GeometryReader { proxy in
                let d = Double(min(proxy.size.width, proxy.size.height))
                let w = max(15, d * 0.23), h = max(8.5, d * 0.12)
                ForEach(0..<2, id: \.self) { side in
                    TabArt(pulp: pulp, left: side == 0).equatable()
                        .frame(width: w, height: h)
                        .position(x: Double(proxy.size.width) / 2 + (side == 0 ? -1 : 1) * (d / 2 + w * 0.08), y: Double(proxy.size.height) / 2 + (side == 0 ? -1.5 : 1.5))
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
    /// One of the mirror's tabs, drawn: `left`, the one on the mirror's left (its free end to the right).
    struct TabArt: View, Equatable {
        var pulp: Pulp
        var left: Bool
        var body: some View {
            Canvas { context, size in
                let own = EggArt.within(context, size, over: 6)
                let w = Double(own.size.width), h = Double(own.size.height)
                guard w > 4, h > 3 else { return }
                var g = own.context
                // (drawn as the left one; the right one is the same, turned over)
                if !left {
                    g.translateBy(x: w, y: 0)
                    g.scaleBy(x: -1, y: 1)
                }
                // the strap: square where it leaves the board (its left), round at its free end
                var strap = Path()
                strap.move(to: CGPoint(x: 0, y: h * 0.06))
                strap.addLine(to: CGPoint(x: w - h * 0.5, y: 0))
                strap.addQuadCurve(to: CGPoint(x: w, y: h * 0.5), control: CGPoint(x: w, y: 0))
                strap.addQuadCurve(to: CGPoint(x: w - h * 0.5, y: h), control: CGPoint(x: w, y: h))
                strap.addLine(to: CGPoint(x: 0, y: h * 0.94))
                strap.closeSubpath()
                let edge = EggArt.rough(strap, seed: left ? 41 : 43, jitter: 0.2, wobble: 0.25, nicks: 0, step: 2, scale: 0.8)
                // how much of it shows: nothing where it leaves the board, all of it from two fifths of the way along
                let rise = GraphicsContext.Shading.linearGradient(Gradient(stops: [.init(color: Color.black.opacity(0), location: 0), .init(color: Color.black, location: 1)]),
                                                                  startPoint: .zero, endPoint: CGPoint(x: w * 0.42, y: 0))
                // its shadow on the rim and the glass, under its free end
                g.drawLayer { layer in
                    layer.addFilter(.blur(radius: 1.4))
                    layer.fill(edge.offsetBy(dx: left ? 1.0 : -1.0, dy: 1.6), with: .color(EggArt.shadow.opacity(0.34)))
                    var cut = layer
                    cut.blendMode = .destinationIn
                    cut.fill(Path(CGRect(x: -8, y: -8, width: w + 16, height: h + 16)), with: rise)
                }
                // the strap itself, lighter along its upper side, a hair of shade along its lower
                g.drawLayer { layer in
                    layer.fill(edge, with: .linearGradient(Gradient(colors: [pulp.light.color, pulp.main.color]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
                    var inner = layer
                    inner.clip(to: edge)
                    EggArt.grain(inner, in: CGRect(x: 0, y: 0, width: w, height: h), pulp: pulp, seed: left ? 51 : 53, density: 1.2)
                    inner.stroke(Path { $0.move(to: CGPoint(x: 0, y: h - 0.4)); $0.addLine(to: CGPoint(x: w, y: h - 0.4)) }, with: .color(pulp.deep.opacity(0.30)), lineWidth: 0.9)
                    inner.stroke(Path { $0.move(to: CGPoint(x: 0, y: 0.4)); $0.addLine(to: CGPoint(x: w, y: 0.4)) }, with: .color(Color.white.opacity(0.55)), lineWidth: 0.8)
                    var cut = layer
                    cut.blendMode = .destinationIn
                    cut.fill(Path(CGRect(x: -8, y: -8, width: w + 16, height: h + 16)), with: rise)
                }
            }
            .padding(-6)
        }
    }

    /// Four corners of paper that hold a postcard on the lid (the postcards' place lies between them).
    struct Corners: View {
        var leg: Double
        var body: some View {
            Canvas { context, size in
                let w = Double(size.width), h = Double(size.height)
                let paper = Color(shellRGB: 0xF1E7CD), fold = Color(shellRGB: 0xBFAE86)
                for (x, y, sx, sy) in [(0.0, 0.0, 1.0, 1.0), (w, 0.0, -1.0, 1.0), (w, h, -1.0, -1.0), (0.0, h, 1.0, -1.0)] {
                    var corner = Path()
                    corner.move(to: CGPoint(x: x, y: y))
                    corner.addLine(to: CGPoint(x: x + sx * leg, y: y))
                    corner.addLine(to: CGPoint(x: x, y: y + sy * leg))
                    corner.closeSubpath()
                    var lifted = context
                    lifted.addFilter(.shadow(color: EggArt.shadow.opacity(0.26), radius: 0.9, x: 0.6, y: 1.2))
                    lifted.fill(corner, with: .color(paper))
                    var edge = Path()
                    edge.move(to: CGPoint(x: x + sx * leg, y: y))
                    edge.addLine(to: CGPoint(x: x, y: y + sy * leg))
                    context.stroke(edge, with: .color(fold.opacity(0.7)), lineWidth: 0.5)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// The postcards' place while it holds none: a card's shape pressed faintly into the pulp between the four
    /// corners.
    struct CardPlace: View, Equatable {
        var pulp: Pulp
        var body: some View {
            Canvas { context, size in
                let card = Path(roundedRect: CGRect(origin: .zero, size: size).insetBy(dx: 1.5, dy: 1.5), cornerRadius: 2.5, style: .continuous)
                context.fill(card, with: .color(pulp.shade.opacity(0.09)))
                context.drawLayer { layer in
                    layer.fill(card, with: .color(pulp.deep.opacity(0.36)))
                    var cut = layer
                    cut.blendMode = .destinationOut
                    cut.fill(card.offsetBy(dx: 1.0, dy: 1.2), with: .color(Color.black))
                }
                context.drawLayer { layer in
                    layer.fill(card, with: .color(pulp.light.opacity(0.9)))
                    var cut = layer
                    cut.blendMode = .destinationOut
                    cut.fill(card.offsetBy(dx: -0.9, dy: -1.1), with: .color(Color.black))
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// The elastic cord the photos and notes are tucked under: through a hole in the pulp at either end, sagging a
    /// little, lit along its upper side.
    struct Cord: View {
        var body: some View {
            Canvas { context, size in
                let w = Double(size.width), y = Double(size.height) / 2
                var cord = Path()
                cord.move(to: CGPoint(x: 2, y: y))
                cord.addQuadCurve(to: CGPoint(x: w - 2, y: y), control: CGPoint(x: w / 2, y: y + 3.2))
                var under = context
                under.addFilter(.shadow(color: EggArt.shadow.opacity(0.30), radius: 0.9, x: 0.5, y: 1.4))
                under.stroke(cord, with: .color(Color(shellRGB: 0xBF6654)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
                context.stroke(cord.offsetBy(dx: 0, dy: -0.55), with: .color(Color(shellRGB: 0xE9A593).opacity(0.8)), style: StrokeStyle(lineWidth: 0.7, lineCap: .round))
                for x in [2.0, w - 2] {
                    context.fill(Path(ellipseIn: CGRect(x: x - 2.4, y: y - 2.0, width: 4.8, height: 4.0)), with: .color(Color(shellRGB: 0x4B4338).opacity(0.85)))
                    var rim = Path()
                    rim.addArc(center: CGPoint(x: x, y: y), radius: 2.9, startAngle: .degrees(-20), endAngle: .degrees(110), clockwise: false)
                    context.stroke(rim, with: .color(Color.white.opacity(0.6)), lineWidth: 0.6)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// Strips of paper for folding lucky stars, a band of paper round them, and three stars folded: on the bare part
    /// of the lid's inside. Each strip and each star with a thin pencil line round it, as the carton's things have.
    struct StarStrips: View {
        private static let colours: [UInt32] = [0xDE796B, 0xEBC45C, 0x78A8C5, 0x8CBA82, 0xAD96D1, 0xF2A0A0]
        private static let line = Color(shellRGB: 0x5E5345)
        var body: some View {
            Canvas { context, size in
                let w = Double(size.width), h = Double(size.height)
                let k = min(w / 210, h / 62)
                Self.strips(context, middle: CGPoint(x: w * 0.27, y: h * 0.5), k: k)
                Self.star(context, middle: CGPoint(x: w * 0.60, y: h * 0.5 - 12 * k), r: 14 * k, colour: Tone(0xEBC45C), turn: 8, seed: 3)
                Self.star(context, middle: CGPoint(x: w * 0.75, y: h * 0.5 + 12 * k), r: 11.5 * k, colour: Tone(0xAD96D1), turn: -14, seed: 4)
                Self.star(context, middle: CGPoint(x: w * 0.54, y: h * 0.5 + 19 * k), r: 9 * k, colour: Tone(0xDE796B), turn: 20, seed: 5)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        private static func strips(_ context: GraphicsContext, middle: CGPoint, k: Double) {
            var g = SeededRandom(seed: 9)
            let count = colours.count, wide = 6.0 * k, gap = 0.9 * k
            let total = Double(count) * wide + Double(count - 1) * gap
            for i in 0..<count {
                let y = -total / 2 + Double(i) * (wide + gap)
                let off = (g.next() * 2 - 1) * 5 * k, length = (96 - g.next() * 9) * k
                var strip = context
                strip.translateBy(x: Double(middle.x), y: Double(middle.y))
                strip.rotate(by: .degrees(-8 + (Double(i) - Double(count - 1) / 2) * 1.5))
                let rect = CGRect(x: -length / 2 + off, y: y, width: length, height: wide)
                var lifted = strip
                lifted.addFilter(.shadow(color: EggArt.shadow.opacity(0.24), radius: 0.7 * k, x: 0.5 * k, y: 1.1 * k))
                lifted.fill(Path(rect), with: .color(Color(shellRGB: colours[i])))
                var inner = strip
                inner.clip(to: Path(rect))
                if i == 2 {
                    var dots = Path()
                    for n in 0..<14 { dots.addEllipse(in: CGRect(x: Double(rect.minX) + (5 + Double(n) * 6.3) * k - 1.1 * k, y: y + wide / 2 - 1.1 * k, width: 2.2 * k, height: 2.2 * k)) }
                    inner.fill(dots, with: .color(Color.white.opacity(0.9)))
                }
                if i == 4 {
                    var stripes = Path()
                    for n in 0..<32 {
                        let x = Double(rect.minX) + (2 + Double(n) * 3.1) * k
                        stripes.move(to: CGPoint(x: x, y: y)); stripes.addLine(to: CGPoint(x: x + 2.2 * k, y: y + wide))
                    }
                    inner.stroke(stripes, with: .color(Color.white.opacity(0.55)), lineWidth: 0.6 * k)
                }
                strip.stroke(Path(rect), with: .color(line.opacity(0.5)), lineWidth: 0.55)
            }
            // the band of paper round them
            var band = context
            band.translateBy(x: Double(middle.x), y: Double(middle.y))
            band.rotate(by: .degrees(-8))
            let rect = CGRect(x: -7.5 * k, y: -total / 2 - 2.5 * k, width: 11 * k, height: total + 5 * k)
            let shape = Path(roundedRect: rect, cornerRadius: 1.5 * k)
            var lifted = band
            lifted.addFilter(.shadow(color: EggArt.shadow.opacity(0.28), radius: 0.8 * k, x: 0.6 * k, y: 1.2 * k))
            lifted.fill(shape, with: .color(Color(shellRGB: 0xFBF8EE)))
            band.stroke(shape, with: .color(line.opacity(0.5)), lineWidth: 0.55)
        }
        /// A lucky star folded of a strip: plump (its inner corners far out), five short points cut a little blunt,
        /// a five-sided middle, the folds round it lit toward the upper left and shaded toward the lower right, the
        /// strip's end tucked in across the middle.
        private static func star(_ context: GraphicsContext, middle: CGPoint, r: Double, colour: Tone, turn: Double, seed: UInt64) {
            var g = SeededRandom(seed: seed)
            let cx = Double(middle.x), cy = Double(middle.y), start = turn * Double.pi / 180 - Double.pi / 2
            var tips: [CGPoint] = [], dents: [CGPoint] = [], mid: [CGPoint] = []
            for i in 0..<5 {
                let a = start + Double(i) * 2 * Double.pi / 5, reach = r * (0.96 + g.next() * 0.08)
                tips.append(CGPoint(x: cx + reach * cos(a), y: cy + reach * sin(a)))
                let b = a + Double.pi / 5
                dents.append(CGPoint(x: cx + r * 0.69 * cos(b), y: cy + r * 0.69 * sin(b)))
                mid.append(CGPoint(x: cx + r * 0.50 * cos(b), y: cy + r * 0.50 * sin(b)))
            }
            func toward(_ a: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint {
                CGPoint(x: Double(a.x) + (Double(b.x) - Double(a.x)) * t, y: Double(a.y) + (Double(b.y) - Double(a.y)) * t)
            }
            var shape = Path()
            for i in 0..<5 {
                let tip = tips[i], left = dents[(i + 4) % 5], right = dents[i]
                if i == 0 { shape.move(to: left) } else { shape.addLine(to: left) }
                shape.addLine(to: toward(tip, left, 0.16))
                shape.addLine(to: toward(tip, right, 0.16))
            }
            shape.closeSubpath()
            var lifted = context
            lifted.addFilter(.shadow(color: EggArt.shadow.opacity(0.30), radius: 1.4, x: 1.0, y: 2.0))
            lifted.fill(shape, with: .color(colour.color))
            var inner = context
            inner.clip(to: shape)
            for i in 0..<5 {
                let tip = tips[i]
                var fold = Path()
                fold.move(to: mid[(i + 4) % 5]); fold.addLine(to: tip); fold.addLine(to: mid[i]); fold.closeSubpath()
                let lit = -((Double(tip.x) - cx) + (Double(tip.y) - cy)) / (r * 1.42)
                if lit > 0 {
                    inner.fill(fold, with: .color(Color.white.opacity(0.34 * lit)))
                } else {
                    inner.fill(fold, with: .color(Color(shellRGB: 0x261A1A).opacity(0.34 * -lit)))
                }
            }
            var middleShape = Path()
            middleShape.addLines(mid)
            middleShape.closeSubpath()
            inner.fill(middleShape, with: .color(Color.white.opacity(0.20)))
            let dark = colour.mixed(Tone(0x000000), 0.38)
            inner.stroke(middleShape, with: .color(dark.opacity(0.75)), lineWidth: 0.5)
            var tuck = Path()
            tuck.move(to: toward(mid[1], middle, 0.25)); tuck.addLine(to: toward(mid[3], middle, 0.45))
            inner.stroke(tuck, with: .color(dark.opacity(0.8)), lineWidth: 0.6)
            context.stroke(shape, with: .color(line.opacity(0.7)), lineWidth: 0.6)
        }
    }

    /// A photo or a note in the photos' place: it lies on the pulp, its shadow under it.
    struct Sheet<Content: View>: View {
        var s: Double
        var content: Content
        init(s: Double, @ViewBuilder content: () -> Content) { self.s = s; self.content = content() }
        var body: some View {
            content
                .padding(6 * s)
                .shadow(color: EggArt.shadow.opacity(0.28), radius: 2.2 * s, x: 1.2 * s, y: 2.5 * s)
        }
    }

    /// The maker's mark pressed into the pulp, white on white (`tone`: the pulp there, a touch deeper): on the lid's
    /// outside, and on the bare part of its inside.
    struct Mark: View {
        var size: Double
        var tone: Color
        var body: some View {
            ZStack {
                Text(verbatim: "Z E R O").foregroundStyle(Color(shellRGB: 0x847B6B).opacity(0.34)).offset(x: -0.55, y: -0.65)
                Text(verbatim: "Z E R O").foregroundStyle(Color.white.opacity(0.62)).offset(x: 0.6, y: 0.7)
                Text(verbatim: "Z E R O").foregroundStyle(tone)
            }
            .font(.system(size: size, weight: .medium, design: .serif))
            .fixedSize()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// The carton shut, its outside: the lid's flat top of pulp, a line pressed round it, the maker's mark pressed
    /// into it. Over the whole display (`corner` 0) it has no edge of its own; on a cover, its rough edge. 12-16: ribs
    /// pressed into its top; with `front`, it ends at the foot at its front edge, a notch for a thumb cut into it, the
    /// box's own front under it (LidArt).
    struct LidOutside: View {
        var corner: Double
        var front: IceArt.LidFront? = nil
        @Environment(\.icePalette) private var palette
        var body: some View {
            let pulp = Pulp(palette.tint)
            GeometryReader { proxy in
                let w = Double(proxy.size.width), h = Double(proxy.size.height)
                ZStack {
                    LidArt(pulp: pulp, corner: corner, front: front).equatable()
                    Mark(size: max(12, w * 0.037), tone: pulp.main.mixed(pulp.shade, 0.06).color)
                        .position(x: w * 0.47, y: h * 0.445)
                }
                .frame(width: w, height: h)
            }
        }
    }

    /// The lid's outside, drawn: its pulp and grain, the line pressed round it. 12-16: the ribs pressed into it; with
    /// `front`, the lid's own part ends at its front edge there (the line pressed round that part), the notch cut into
    /// the edge and the box's front under it (frontEdge).
    struct LidArt: View, Equatable {
        var pulp: Pulp
        var corner: Double
        var front: IceArt.LidFront? = nil
        var body: some View {
            Canvas { context, size in
                let w = Double(size.width), h = Double(size.height)
                let rect = CGRect(origin: .zero, size: size)
                let shape = Path(roundedRect: rect, cornerRadius: corner, style: .continuous)
                context.fill(shape, with: .linearGradient(Gradient(colors: [pulp.light.color, pulp.main.color]), startPoint: .zero,
                                                          endPoint: CGPoint(x: w * 0.55, y: h * 0.55)))
                var inner = context
                inner.clip(to: shape)
                EggArt.grain(inner, in: rect, pulp: pulp, seed: EggArt.seed(size, 2))
                // (12-16) the lid's own part: down to its front edge, where it has one in the canvas's lower half
                var edge: Double? = nil
                if let front, front.y > h * 0.5, front.y < h - 1 { edge = front.y }
                let lid = CGRect(x: 0, y: 0, width: w, height: edge ?? h)
                let inset = w * 0.03, round = max(corner, w * 0.086)
                let pressed = Path(roundedRect: lid.insetBy(dx: inset, dy: inset), cornerRadius: round, style: .continuous)
                let line = EggArt.rough(pressed, seed: EggArt.seed(size, 5), jitter: 0.25, wobble: 0.35, nicks: 0)
                var lit = context
                lit.translateBy(x: 1.0, y: 1.1)
                lit.stroke(line, with: .color(Color.white.opacity(0.6)), lineWidth: 0.9)
                context.stroke(line, with: .color(pulp.deep.opacity(0.24)), lineWidth: 0.9)
                let s = min(w, h) / 390
                EggArt.ribs(inner, lid: lid, inset: inset, round: round, s: s, pulp: pulp, seed: EggArt.seed(size, 7))
                if let front, let edge {
                    EggArt.frontEdge(inner, size: size, y: edge, notch: front.notch, radius: front.radius, s: s, pulp: pulp)
                }
                if corner > 0 { context.stroke(shape, with: .color(pulp.deep.opacity(0.35)), lineWidth: 0.6) }
            }
        }
    }

    /// (12-16) Ribs pressed into the lid's top, as a carton's lid is moulded: two across near its back and two near
    /// its front, two up and down near each side between them, all inside the line pressed round it (`inset` in, its
    /// corners `round`); each a low ridge, lit along its upper (or left) side, in shade along the other. `s`: the
    /// canvas's shorter side's part of 390.
    static func ribs(_ context: GraphicsContext, lid: CGRect, inset: Double, round: Double, s: Double, pulp: Pulp, seed: UInt64) {
        let w = Double(lid.width), h = Double(lid.height)
        guard w > 160, h > 300 else { return }
        var g = SeededRandom(seed: seed)
        var lit = Path(), shaded = Path()
        // (a little uneven: pulp is pressed, not cut)
        func rib(_ a: CGPoint, _ b: CGPoint, across: Bool) {
            let length = hypot(Double(b.x - a.x), Double(b.y - a.y))
            let count = max(2, Int(length / 6))
            var top: [CGPoint] = [], foot: [CGPoint] = []
            for i in 0...count {
                let t = Double(i) / Double(count), wobble = (g.next() - 0.5) * 0.5
                let x = Double(a.x) + Double(b.x - a.x) * t, y = Double(a.y) + Double(b.y - a.y) * t
                top.append(across ? CGPoint(x: x, y: y + wobble) : CGPoint(x: x + wobble, y: y))
                foot.append(across ? CGPoint(x: x, y: y + wobble + 2 * s) : CGPoint(x: x + wobble + 2 * s, y: y))
            }
            lit.addLines(top)
            shaded.addLines(foot)
        }
        let left = inset + round * 0.55, right = w - left
        for y in [70 * s, 86.7 * s, h - 82.7 * s, h - 66 * s] {
            rib(CGPoint(x: left, y: y), CGPoint(x: right, y: y), across: true)
        }
        for x in [left + 6.7 * s, left + 23.3 * s, right - 23.3 * s, right - 6.7 * s] {
            rib(CGPoint(x: x, y: 106.7 * s), CGPoint(x: x, y: h - 102.7 * s), across: false)
        }
        let style = StrokeStyle(lineWidth: 1.5 * s, lineCap: .round, lineJoin: .round)
        context.stroke(shaded, with: .color(pulp.shade.opacity(0.42)), style: style)
        context.stroke(lit, with: .color(Color.white.opacity(0.55)), style: style)
    }

    /// (12-16) The lid's front edge across a canvas of `size` at `y`: under it the box's own front, a touch deeper and
    /// in the lid's shadow; along it the lid's thickness, a band of shade, and round the notch cut into it for a thumb
    /// (its middle at `notch`, `radius` round), the box's dark inside showing through the notch; the lid's top lit
    /// along its edge.
    static func frontEdge(_ context: GraphicsContext, size: CGSize, y: Double, notch: Double, radius: Double, s: Double, pulp: Pulp) {
        let w = Double(size.width), h = Double(size.height)
        let r = radius, band = 2 * s
        // the box's front under the lid, the lid's shadow on it
        context.fill(Path(CGRect(x: 0, y: y, width: w, height: h - y)), with: .color(pulp.shade.opacity(0.09)))
        context.fill(Path(CGRect(x: 0, y: y, width: w, height: 8 * s)),
                     with: .linearGradient(Gradient(colors: [shadow.opacity(0.16), shadow.opacity(0)]),
                                           startPoint: CGPoint(x: 0, y: y), endPoint: CGPoint(x: 0, y: y + 8 * s)))
        // the lid's thickness along its front
        context.fill(Path(CGRect(x: 0, y: y, width: w, height: band)), with: .color(pulp.shade.color))
        // the notch, cut through the lid and its thickness: the box's inside, dark, through it
        var hole = Path()
        hole.move(to: CGPoint(x: notch - r, y: y + band))
        hole.addArc(center: CGPoint(x: notch, y: y), radius: r, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        hole.addLine(to: CGPoint(x: notch + r, y: y + band))
        hole.closeSubpath()
        context.fill(hole, with: .color(pulp.deep.mixed(Tone(0x000000), 0.15).color))
        // round the notch, the lid's thickness again; the lid's top lit along its edge and round the notch
        var rim = Path()
        rim.addArc(center: CGPoint(x: notch, y: y), radius: r - s, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        context.stroke(rim, with: .color(pulp.shade.color), lineWidth: band)
        var shine = Path()
        shine.addArc(center: CGPoint(x: notch, y: y), radius: r + 0.6 * s, startAngle: .degrees(190), endAngle: .degrees(350), clockwise: false)
        shine.move(to: CGPoint(x: 0, y: y - 0.7 * s))
        shine.addLine(to: CGPoint(x: notch - r - s, y: y - 0.7 * s))
        shine.move(to: CGPoint(x: notch + r + s, y: y - 0.7 * s))
        shine.addLine(to: CGPoint(x: w, y: y - 0.7 * s))
        context.stroke(shine, with: .color(Color.white.opacity(0.62)), lineWidth: s)
    }

    /// A photo, a note or a postcard laid on the lid: its shadow on the pulp. `s`: its picture's points to the
    /// display's; `lift`, picked up, its shadow falls farther and softer.
    struct Laid<Content: View>: View {
        var width: Double
        var height: Double
        var s: Double
        var lift: Double
        var content: Content
        init(width: Double, height: Double, s: Double, lift: Double = 1, @ViewBuilder content: () -> Content) {
            self.width = width; self.height = height; self.s = s; self.lift = lift; self.content = content()
        }
        var body: some View {
            content
                // (12-16) one whole (its print casts no shadow on its own paper), seated by a tight shadow where it
                // meets the pulp (lifted, it all but goes), under the soft one it casts
                .compositingGroup()
                .shadow(color: EggArt.shadow.opacity(lift > 1 ? 0.07 : 0.26), radius: 1.0 * s * lift, x: 0.9 * s * lift, y: 1.7 * s * lift)
                .shadow(color: EggArt.shadow.opacity(0.30), radius: 3.5 * s * lift, x: 1.5 * s * lift, y: 3.5 * s * lift)
                .frame(width: width, height: height)
        }
    }

    /// A look, small (the lid's looks beside it, IceLidLooks): the carton's tray in its pulp's colour, two rows of
    /// four cups, a post where four meet.
    struct CartonThumb: View {
        var look: IceTrayLook
        var body: some View {
            GeometryReader { proxy in
                let w = Double(proxy.size.width), h = Double(proxy.size.height)
                let board = RoundedRectangle(cornerRadius: h * 0.16, style: .continuous)
                let pad = h * 0.13, gap = h * 0.07
                let cw = (w - 2 * pad - 3 * gap) / 4, ch = (h - 2 * pad - gap) / 2
                let side = min(cw, ch)
                ZStack(alignment: .topLeading) {
                    Tray(shape: board)
                    ForEach(0..<8, id: \.self) { index in
                        let column = Double(index % 4), row = Double(index / 4)
                        Cup(shape: IceCubeShape(.square, corner: EggArt.cupCorner), place: index)
                            .frame(width: side, height: side)
                            .position(x: pad + column * (cw + gap) + cw / 2, y: pad + row * (ch + gap) + ch / 2)
                    }
                    ForEach(0..<3, id: \.self) { index in
                        Post(place: index)
                            .frame(width: side * 0.5, height: side * 0.5)
                            .position(x: pad + Double(index + 1) * (cw + gap) - gap / 2, y: h / 2)
                    }
                }
                .frame(width: w, height: h)
            }
            .environment(\.icePalette, IceArt.Palette(look.tint, in: .eggCarton))
            .environment(\.boxKind, .eggCarton)
            .accessibilityHidden(true)
        }
    }

    /// A cup's corners: a part of its shorter side (nearly round). The touch's shape and the cursor's; the cup
    /// itself is drawn rounder (opening).
    static let cupCorner = 0.42

    /// Where the posts of pulp stand in a tray of wells laid in rows and columns: in the middle of every four wells
    /// that meet.
    static func posts(among wells: [CGRect]) -> [CGPoint] {
        let columns = Array(Set(wells.map { Double($0.minX).rounded() })).sorted()
        let rows = Array(Set(wells.map { Double($0.minY).rounded() })).sorted()
        guard columns.count > 1, rows.count > 1, let first = wells.first else { return [] }
        let w = Double(first.width), h = Double(first.height)
        var points: [CGPoint] = []
        for row in 0..<(rows.count - 1) {
            for column in 0..<(columns.count - 1) {
                points.append(CGPoint(x: (columns[column] + w + columns[column + 1]) / 2, y: (rows[row] + h + rows[row + 1]) / 2))
            }
        }
        return points
    }
}
