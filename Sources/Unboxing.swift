import SwiftUI
import Combine

// 开箱仪式: the moment a 典藏卡带 has been bought. An old paper box rises
// on the upper screen; its seal hangs on down into the lower one, where a
// finger pulls it down and it tears through the middle of its stamp (a
// swipe across, or A, tears it too; left alone, it tears by itself a little
// after the box has risen); the lid comes off, light comes out of the box,
// the card rises, turns once in the air and drops into the console's slot
// with a click. Then its films begin, with their opening. Each metal has its
// own box and seal: 金 a yellowed gold one with a red band and seal on cream
// paper, 银 grey-blue with blue on pale paper, 铜 kraft paper with dark green.

/// Where the ceremony is: since when, and when the seal tore.
@MainActor final class UnboxRun: ObservableObject {
    static let shared = UnboxRun()
    @Published private(set) var cartridge = Cartridge.gold
    @Published private(set) var began = Date()
    @Published private(set) var tornAt: Date?
    /// The card has clicked into the slot.
    @Published private(set) var seated = false
    /// (12-15) The lid is seen off (a moment after the tear): the lower screen says the box is open from then.
    @Published private(set) var lidOff = false
    /// Since when the ceremony stands still (FoldArc away, its screen gone
    /// while the Duo opens or closes): it goes on from the same moment after,
    /// not all at once — the chime and the click together, the seal torn by
    /// itself unseen.
    @Published private(set) var pausedAt: Date?
    /// (12-16) A finger is pulling the seal on the lower screen (it began to
    /// drag): the seal does not tear by itself meanwhile.
    @Published private(set) var pulling = false
    /// Seconds into the ceremony the wait before the seal tears by itself is
    /// counted from: the box's landing, or a finger let go untorn since.
    private var waitFrom = UnboxTimes.boxRise
    private var sounded: Set<String> = []
    private var over = false
    /// A debug build's `--foldarc-unbox=off`: a purchase goes straight on,
    /// as before there was a ceremony (the tests written before it). The
    /// last such argument counts.
    static var enabled: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.last(where: { $0.hasPrefix("--foldarc-unbox=") }) != "--foldarc-unbox=off"
        #else
        return true
        #endif
    }
    func start(_ cartridge: Cartridge) {
        self.cartridge = cartridge
        began = Date()
        tornAt = nil
        seated = false
        lidOff = false
        sounded = []
        over = false
        pausedAt = nil
        pulling = false
        waitFrom = UnboxTimes.boxRise
        NSLog("[unbox] the %@ box", cartridge.rawValue)
    }
    /// Held where it is (UnboxScreen: the app away, the screen gone).
    func pause() {
        guard pausedAt == nil, !over else { return }
        pausedAt = Date()
        NSLog("[unbox] held")
    }
    /// On from where it was held: its clock moved on by the time it stood.
    func resume() {
        guard let since = pausedAt else { return }
        let held = Date().timeIntervalSince(since)
        began = began.addingTimeInterval(held)
        tornAt = tornAt?.addingTimeInterval(held)
        pausedAt = nil
        NSLog("[unbox] on again after %.1f s", held)
        // (12-16: a finger that pulled as it was held went with its screen: the wait begins again from here)
        if pulling { pull(false) }
    }
    /// (12-16) A finger began to drag on the seal (`on`), or let go of it.
    /// While it pulls, the seal does not tear by itself; let go untorn, it
    /// tears by itself the usual two seconds after.
    func pull(_ on: Bool, at now: Date = Date()) {
        guard on != pulling else { return }
        if on, tornAt != nil { return }
        pulling = on
        guard tornAt == nil else { return }
        if !on { waitFrom = max(UnboxTimes.boxRise, times(now).t) }
        NSLog("[unbox] %@", on ? "a finger pulls the seal: it does not tear by itself meanwhile" : "let go untorn: it tears by itself in two seconds")
    }
    /// The seal torn (a finger, A, or the wait run out).
    func tear(by finger: Bool) {
        guard tornAt == nil else { return }
        tornAt = Date()
        ConsoleSounds.shared.play(.rip)
        ConsoleHaptics.shared.play(.lidOpen, .press)
        NSLog("[unbox] the seal torn (%@)", finger ? "a finger" : "by itself")
    }
    /// Seconds into the ceremony, and since the tear (nil: not torn yet).
    func times(_ now: Date) -> (t: Double, torn: Double?) {
        let at = pausedAt ?? now
        return (at.timeIntervalSince(began), tornAt.map { at.timeIntervalSince($0) })
    }
    /// The clock's tick: the box landing, the seal tearing by itself, the
    /// lid's chime, the card's click. True once, when it is all over.
    func tick(_ now: Date) -> Bool {
        guard pausedAt == nil else { return false }
        let (t, torn) = times(now)
        if t >= UnboxTimes.boxRise - 0.12, sounded.insert("land").inserted { ConsoleHaptics.shared.play(.lidShut, .press) }
        // (12-16: not while a finger pulls the seal; two seconds after it let go untorn)
        if tornAt == nil, !pulling, t >= waitFrom + UnboxTimes.wait { tear(by: false) }
        guard let torn else { return false }
        if torn >= UnboxTimes.lid, sounded.insert("lid").inserted { ConsoleSounds.shared.play(.chime) }
        if torn >= UnboxTimes.lidOff, !lidOff { lidOff = true }
        if torn >= UnboxTimes.seated, sounded.insert("seat").inserted {
            seated = true
            ConsoleSounds.shared.play(.click)
            ConsoleHaptics.shared.play(.shoulder, .press)
            NSLog("[unbox] the %@ card in the slot", cartridge.rawValue)
        }
        if torn >= UnboxTimes.over, !over {
            over = true
            return true
        }
        return false
    }
    /// B: the ceremony left at once (its films begin all the same).
    func skip() {
        guard !over else { return }
        over = true
        NSLog("[unbox] skipped")
    }
    #if RENDER_PREVIEW
    /// A source render's still: the ceremony held `t` seconds in, `torn` seconds after the tear.
    func still(t: Double, torn: Double?) {
        let now = Date()
        began = now.addingTimeInterval(-t)
        tornAt = torn.map { now.addingTimeInterval(-$0) }
        lidOff = (torn ?? -1) >= UnboxTimes.lidOff
        seated = (torn ?? -1) >= UnboxTimes.seated
        pausedAt = now
    }
    #endif
    /// The step as VoiceOver says it (`phase` is the tests' name for it).
    var spokenPhase: String {
        switch phase {
        case "rising": return String(localized: "盒子正在升起")
        case "waiting": return String(localized: "等你撕开封条")
        case "opening": return lidOff ? String(localized: "盒子打开了") : String(localized: "封条撕开了")
        case "dropping": return String(localized: "卡带正落进掌机")
        default: return String(localized: "卡带进掌机了")
        }
    }
    var phase: String {
        let (t, torn) = times(Date())
        guard let torn else { return t < UnboxTimes.boxRise ? "rising" : "waiting" }
        return torn < UnboxTimes.drop ? "opening" : (torn < UnboxTimes.seated ? "dropping" : "seated")
    }
}

/// The ceremony's times (seconds): the box's rise, the wait before the seal
/// tears by itself; after the tear, each step, and the end.
enum UnboxTimes {
    static let boxRise = 0.9, wait = 2.0
    // (12-15: the card's turn a little quicker, then its face held 0.8 s, its glint whole, before it drops)
    static let seal = 0.0, lid = 0.3, rise = 0.75, sink = 1.35, spin = 1.3, slot = 1.5, drop = 2.7, seated = 3.05, over = 3.5
    /// The turn's length; when the lid is seen off (the lower screen's words change then, not at the tear).
    static let turn = 0.6, lidOff = 0.45
}

/// One box's colours.
struct UnboxStyle {
    var box: (Double, Double, Double), boxDeep: (Double, Double, Double), frame: (Double, Double, Double)
    var band: (Double, Double, Double), seal: (Double, Double, Double), sealInk: (Double, Double, Double)
    var glow: (Double, Double, Double)
    static func of(_ cartridge: Cartridge) -> UnboxStyle {
        switch cartridge {
        case .gold:
            return UnboxStyle(box: (0.85, 0.69, 0.33), boxDeep: (0.66, 0.50, 0.20), frame: (0.55, 0.40, 0.14),
                              band: (0.66, 0.17, 0.16), seal: (0.97, 0.93, 0.84), sealInk: (0.66, 0.17, 0.16), glow: (1.0, 0.86, 0.50))
        case .silver:
            return UnboxStyle(box: (0.66, 0.71, 0.77), boxDeep: (0.48, 0.53, 0.61), frame: (0.82, 0.85, 0.89),
                              band: (0.20, 0.33, 0.56), seal: (0.93, 0.95, 0.98), sealInk: (0.20, 0.33, 0.56), glow: (0.86, 0.92, 1.0))
        case .bronze:
            return UnboxStyle(box: (0.75, 0.59, 0.40), boxDeep: (0.58, 0.43, 0.27), frame: (0.70, 0.42, 0.24),
                              band: (0.16, 0.36, 0.28), seal: (0.83, 0.70, 0.50), sealInk: (0.16, 0.36, 0.28), glow: (1.0, 0.80, 0.56))
        }
    }
}

/// The ceremony drawn at a moment: `t` seconds in, `torn` seconds after the
/// tear (nil: not yet); the card's face comes in as a resolved symbol. The
/// sheet is 400 × 240, fitted to the screen.
struct UnboxPainter {
    var cartridge: Cartridge
    var t: Double
    var torn: Double?
    var title: String
    var subtitle: String
    /// (12-17) The year on the box's small seal, in the box's own figures (yearWords): the year the cartridge came.
    var year = "二〇二六"

    /// A date's year as the box's art writes it: its figures in 〇一二三四五六七八九.
    static func yearWords(_ date: Date) -> String {
        let year = Calendar(identifier: .gregorian).component(.year, from: date)
        let figures = Array("〇一二三四五六七八九")
        return String(String(year).compactMap { $0.wholeNumberValue.map { figures[$0] } })
    }

    private func c(_ v: (Double, Double, Double), _ a: Double = 1) -> Color { Color(red: v.0, green: v.1, blue: v.2).opacity(a) }
    private static func clamp(_ v: Double) -> Double { min(1, max(0, v)) }
    private static func smooth(_ v: Double) -> Double { let k = clamp(v); return k * k * (3 - 2 * k) }
    private static func back(_ v: Double) -> Double { // ease out with a small overshoot
        let k = clamp(v) - 1, s = 1.6
        return 1 + (s + 1) * k * k * k + s * k * k
    }
    private static func easeIn(_ v: Double) -> Double { let k = clamp(v); return k * k * k }

    func draw(_ context: GraphicsContext, size: CGSize, card: GraphicsContext.ResolvedSymbol?) {
        // The scene is 400 × 240; everything in it that moves (the box, its
        // lid, the light, the card, the slot) is in its middle 280, the warm
        // light's own width. A screen narrower than 5:3 (a phone's taller
        // upper screen) cuts the sides and keeps the box large.
        let unit = min(Double(size.width) / 280, Double(size.height) / 240)
        var g = context
        g.translateBy(x: (Double(size.width) - 400 * unit) / 2, y: (Double(size.height) - 240 * unit) / 2)
        g.scaleBy(x: unit, y: unit)
        let style = UnboxStyle.of(cartridge)
        // The room: dark, a warm light from above.
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.12, green: 0.085, blue: 0.075)))
        g.fill(Path(ellipseIn: CGRect(x: 60, y: -140, width: 280, height: 360)),
               with: .radialGradient(Gradient(colors: [Color(red: 1, green: 0.85, blue: 0.62).opacity(0.22), .clear]), center: CGPoint(x: 200, y: 40), startRadius: 4, endRadius: 190))
        let after = torn ?? -1
        // Where the box is: rising, at rest, sinking away.
        let riseOffset = 200 * (1 - Self.back(t / UnboxTimes.boxRise))
        let sinkOffset = after > UnboxTimes.sink ? 230 * Self.easeIn((after - UnboxTimes.sink) / 0.6) : 0
        let boxY = riseOffset + sinkOffset
        let top = 72.0 + boxY, left = 152.0, w = 96.0, h = 112.0, depth = (24.0, -14.0), lidH = 22.0
        // With the lid off, the box opens at the top of its body.
        let mouthY = top + lidH
        // The shadow under it.
        g.fill(Path(ellipseIn: CGRect(x: left - 10, y: top + h - 8, width: w + 52, height: 18)), with: .color(.black.opacity(0.35 * (1 - Self.clamp(boxY / 120)))))
        // The light coming out of the open box.
        let open = after >= UnboxTimes.lid ? Self.smooth((after - UnboxTimes.lid) / 0.4) : 0
        let light = open * (1 - Self.smooth((after - UnboxTimes.sink) / 0.5))
        if light > 0.01 {
            let mouth = CGPoint(x: left + w / 2 + depth.0 / 2, y: mouthY + depth.1 / 2)
            for k in 0..<7 {
                let a = (-0.5 + Double(k) / 6) * 1.25 - Double.pi / 2
                var ray = Path()
                ray.move(to: CGPoint(x: mouth.x - 16, y: mouth.y))
                ray.addLine(to: CGPoint(x: mouth.x + cos(a - 0.08) * 170, y: mouth.y + sin(a - 0.08) * 170))
                ray.addLine(to: CGPoint(x: mouth.x + cos(a + 0.08) * 170, y: mouth.y + sin(a + 0.08) * 170))
                ray.addLine(to: CGPoint(x: mouth.x + 16, y: mouth.y))
                ray.closeSubpath()
                g.fill(ray, with: .linearGradient(Gradient(colors: [c(style.glow, 0.42 * light), c(style.glow, 0)]), startPoint: mouth,
                                                  endPoint: CGPoint(x: mouth.x + cos(a) * 170, y: mouth.y + sin(a) * 170)))
            }
            g.fill(Path(ellipseIn: CGRect(x: mouth.x - 70, y: mouth.y - 40, width: 140, height: 80)),
                   with: .radialGradient(Gradient(colors: [c(style.glow, 0.55 * light), c(style.glow, 0)]), center: mouth, startRadius: 2, endRadius: 70))
        }
        // The box's inside, seen when the lid is off.
        if open > 0 {
            var inside = Path()
            inside.move(to: CGPoint(x: left + 3, y: mouthY))
            inside.addLine(to: CGPoint(x: left + 3 + depth.0, y: mouthY + depth.1 + 2))
            inside.addLine(to: CGPoint(x: left + w - 3 + depth.0, y: mouthY + depth.1 + 2))
            inside.addLine(to: CGPoint(x: left + w - 3, y: mouthY))
            inside.closeSubpath()
            g.fill(inside, with: .color(c(style.boxDeep, 1).opacity(0.9)))
            g.fill(inside, with: .color(c(style.glow, 0.35 * light)))
        }
        // The card: rising out of the box, turning, dropping into the slot.
        let slotY = 214.0
        if after >= UnboxTimes.rise, let card {
            let rise = Self.smooth((after - UnboxTimes.rise) / 0.6)
            let drop = Self.easeIn((after - UnboxTimes.drop) / (UnboxTimes.seated - UnboxTimes.drop))
            let restY = 66.0
            let startY = mouthY + 40
            let cy = after < UnboxTimes.drop ? startY + (restY - startY) * rise : restY + (slotY + 40 - restY) * drop
            let spin = Self.smooth((after - UnboxTimes.spin) / UnboxTimes.turn) * 2 * Double.pi
            let face = cos(spin)
            var cardContext = g
            if after < UnboxTimes.sink + 0.1 {
                // Still in the box: only what is above its mouth shows.
                cardContext.clip(to: Path(CGRect(x: 0, y: -200, width: 400, height: mouthY + 200)))
            }
            if after >= UnboxTimes.drop - 0.05 {
                // Into the slot: what is below its line is inside the console.
                cardContext.clip(to: Path(CGRect(x: 0, y: -200, width: 400, height: slotY + 200)))
            }
            // Larger while it is out in the air, its own size again going into the slot.
            let big = 1 + 0.45 * Self.smooth((after - UnboxTimes.rise) / 0.6) - 0.45 * Self.smooth((after - UnboxTimes.drop) / 0.25)
            cardContext.translateBy(x: 200, y: cy)
            cardContext.scaleBy(x: big * max(0.04, abs(face)), y: big)
            if face >= 0 {
                cardContext.draw(card, at: .zero, anchor: .center)
            } else {
                // Its back: plain moulded plastic in the card's metal.
                let tint = cartridge.tint.metal
                cardContext.fill(Path(roundedRect: CGRect(x: -31, y: -29.5, width: 62, height: 59), cornerRadius: 5),
                                 with: .color(Color(red: tint.0 * 0.85, green: tint.1 * 0.85, blue: tint.2 * 0.85)))
                cardContext.stroke(Path(roundedRect: CGRect(x: -25, y: -23, width: 50, height: 40), cornerRadius: 3), with: .color(.black.opacity(0.18)), lineWidth: 1)
            }
            // A glint when the turn is done.
            let glint = after - (UnboxTimes.spin + UnboxTimes.turn)
            if glint > 0, glint < 0.45, after < UnboxTimes.drop {
                let x = -40 + glint / 0.45 * 80
                var streak = Path()
                streak.move(to: CGPoint(x: x - 8, y: -32)); streak.addLine(to: CGPoint(x: x + 6, y: -32))
                streak.addLine(to: CGPoint(x: x - 6, y: 32)); streak.addLine(to: CGPoint(x: x - 20, y: 32)); streak.closeSubpath()
                var shine = cardContext
                shine.clip(to: Path(roundedRect: CGRect(x: -31, y: -29.5, width: 62, height: 59), cornerRadius: 5))
                shine.fill(streak, with: .color(.white.opacity(0.55)))
            }
        }
        // The console's slot, below.
        let slotShown = Self.smooth((after - UnboxTimes.slot) / 0.5)
        if slotShown > 0 {
            var slot = g
            slot.opacity = slotShown
            // (12-15: the click: the slot gives a little as the card goes home, and comes back)
            let home = after - UnboxTimes.seated
            if home > 0, home < 0.32 { slot.translateBy(x: 0, y: 2.6 * sin(home / 0.32 * Double.pi) * (1 - home / 0.32)) }
            let rim = Path(roundedRect: CGRect(x: 150, y: slotY - 7, width: 100, height: 22), cornerRadius: 7)
            slot.fill(rim, with: .color(Color(red: 0.20, green: 0.42, blue: 0.53)))
            slot.fill(Path(roundedRect: CGRect(x: 160, y: slotY - 2, width: 80, height: 7), cornerRadius: 3), with: .color(Color(red: 0.04, green: 0.04, blue: 0.05)))
            let flash = after - UnboxTimes.seated
            if flash > 0, flash < 0.6 {
                slot.fill(Path(ellipseIn: CGRect(x: 120, y: slotY - 30, width: 160, height: 60)),
                          with: .radialGradient(Gradient(colors: [c(style.glow, 0.7 * (1 - flash / 0.6)), c(style.glow, 0)]), center: CGPoint(x: 200, y: slotY), startRadius: 2, endRadius: 80))
            }
        }
        // The box's body (its front below the lid, its side) and the lid.
        if boxY < 235 {
            drawBody(g, style: style, left: left, top: top, w: w, h: h, depth: depth, lidH: lidH)
            if open > 0 {
                var rim = Path()
                rim.move(to: CGPoint(x: left, y: mouthY)); rim.addLine(to: CGPoint(x: left + w, y: mouthY))
                rim.addLine(to: CGPoint(x: left + w + depth.0, y: mouthY + depth.1))
                g.stroke(rim, with: .color(.white.opacity(0.35)), lineWidth: 1.2)
            }
            drawSeal(g, style: style, left: left, top: top, w: w, lidH: lidH, after: after, lower: true)
            let lift = after >= UnboxTimes.lid ? Self.smooth((after - UnboxTimes.lid) / 0.45) : 0
            let gone = after >= UnboxTimes.lid + 0.35 ? Self.smooth((after - UnboxTimes.lid - 0.35) / 0.35) : 0
            if gone < 1 {
                var lid = g
                lid.opacity = 1 - gone
                lid.translateBy(x: left + w + depth.0, y: top + depth.1)
                lid.rotate(by: .degrees(14 * lift))
                lid.translateBy(x: -(left + w + depth.0) + 26 * lift, y: -(top + depth.1) - 46 * lift)
                drawLid(lid, style: style, left: left, top: top, w: w, depth: depth, lidH: lidH)
                drawSeal(lid, style: style, left: left, top: top, w: w, lidH: lidH, after: after, lower: false)
            }
        }
        // Bits of the seal flying off as it tears.
        if after >= 0, after < 0.9 {
            var bits = ReelRandom(seed: 0x5EA1)
            for k in 0..<10 {
                let vx = (bits.unit() - 0.5) * 140, vy = -60 - 80 * bits.unit(), spin = (bits.unit() - 0.5) * 12
                let x = left + w / 2 + vx * after, y = top + lidH + vy * after + 260 * after * after
                var bit = g
                bit.opacity = 1 - after / 0.9
                bit.translateBy(x: x, y: y)
                bit.rotate(by: .radians(spin * after))
                bit.fill(Path(CGRect(x: -2.5, y: -1.5, width: 5, height: 3)), with: .color(k % 3 == 0 ? c(style.sealInk) : c(style.seal)))
            }
        }
    }

    /// The front below the lid, and the side.
    private func drawBody(_ g: GraphicsContext, style: UnboxStyle, left: Double, top: Double, w: Double, h: Double, depth: (Double, Double), lidH: Double) {
        let y0 = top + lidH
        // the side
        var side = Path()
        side.move(to: CGPoint(x: left + w, y: y0)); side.addLine(to: CGPoint(x: left + w + depth.0, y: y0 + depth.1))
        side.addLine(to: CGPoint(x: left + w + depth.0, y: top + h + depth.1)); side.addLine(to: CGPoint(x: left + w, y: top + h)); side.closeSubpath()
        g.fill(side, with: .color(c(style.boxDeep)))
        g.stroke(side, with: .color(.black.opacity(0.25)), lineWidth: 0.6)
        // the front
        let front = Path(CGRect(x: left, y: y0, width: w, height: h - lidH))
        g.fill(front, with: .linearGradient(Gradient(colors: [c(style.box), c(style.boxDeep, 1).opacity(0.95)]), startPoint: CGPoint(x: left, y: y0), endPoint: CGPoint(x: left + w, y: top + h)))
        // foil frame, worn corners
        g.stroke(Path(CGRect(x: left + 4, y: y0 + 2, width: w - 8, height: h - lidH - 6)), with: .color(c(style.frame, 0.8)), lineWidth: 0.9)
        for (x, y) in [(left, top + h), (left + w, top + h)] {
            g.fill(Path(ellipseIn: CGRect(x: x - 4, y: y - 4, width: 8, height: 8)), with: .color(.white.opacity(0.13)))
        }
        // the label: cream, a thin frame in the band's colour, the console (open) in white on a
        // rounded square in the middle, a small four-pointed sparkle either side (no rays, no disc)
        let label = CGRect(x: left + 12, y: y0 + 8, width: w - 24, height: 44)
        g.fill(Path(label), with: .color(Color(red: 0.96, green: 0.92, blue: 0.82)))
        g.stroke(Path(label.insetBy(dx: 2.5, dy: 2.5)), with: .color(c(style.band, 0.75)), lineWidth: 0.6)
        g.stroke(Path(label), with: .color(c(style.frame, 0.7)), lineWidth: 0.7)
        let center = CGPoint(x: label.midX, y: label.midY)
        let tile = CGRect(x: center.x - 13, y: center.y - 13, width: 26, height: 26)
        g.fill(Path(roundedRect: tile, cornerRadius: 5, style: .continuous), with: .color(c(style.band)))
        g.stroke(Path(roundedRect: tile.insetBy(dx: 2, dy: 2), cornerRadius: 3.5, style: .continuous), with: .color(.white.opacity(0.6)), style: StrokeStyle(lineWidth: 0.6, dash: [1.5, 1.5]))
        for side in [-1.0, 1.0] {
            let sx = center.x + side * 24, sy = center.y - 3, r = 3.5
            var spark = Path()
            spark.move(to: CGPoint(x: sx, y: sy - r))
            spark.addLine(to: CGPoint(x: sx + r * 0.25, y: sy - r * 0.25))
            spark.addLine(to: CGPoint(x: sx + r, y: sy))
            spark.addLine(to: CGPoint(x: sx + r * 0.25, y: sy + r * 0.25))
            spark.addLine(to: CGPoint(x: sx, y: sy + r))
            spark.addLine(to: CGPoint(x: sx - r * 0.25, y: sy + r * 0.25))
            spark.addLine(to: CGPoint(x: sx - r, y: sy))
            spark.addLine(to: CGPoint(x: sx - r * 0.25, y: sy - r * 0.25))
            spark.closeSubpath()
            g.fill(spark, with: .color(c(style.band, 0.7)))
        }
        // the console: its lid and its base in white; the lid's wide screen, the base's small one,
        // the round pad above the cross at the left and the four buttons at the right in the band's colour
        var shell = Path()
        shell.addRoundedRect(in: CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 7.6), cornerSize: CGSize(width: 1.8, height: 1.8))
        shell.addRoundedRect(in: CGRect(x: center.x - 8, y: center.y + 0.6, width: 16, height: 7.6), cornerSize: CGSize(width: 1.8, height: 1.8))
        g.fill(shell, with: .color(.white))
        var marks = Path()
        marks.addRect(CGRect(x: center.x - 5.4, y: center.y - 6.4, width: 10.8, height: 4.6))
        marks.addRect(CGRect(x: center.x - 3.2, y: center.y + 2.1, width: 6.4, height: 4.4))
        marks.addEllipse(in: CGRect(x: center.x - 6.85, y: center.y + 2.05, width: 1.9, height: 1.9))
        marks.addRect(CGRect(x: center.x - 6.4, y: center.y + 4.8, width: 1, height: 2.6))
        marks.addRect(CGRect(x: center.x - 7.2, y: center.y + 5.6, width: 2.6, height: 1))
        for (bx, by) in [(5.9, 3.2), (6.8, 4.4), (5.0, 4.4), (5.9, 5.6)] {
            marks.addEllipse(in: CGRect(x: center.x + bx - 0.55, y: center.y + by - 0.55, width: 1.1, height: 1.1))
        }
        g.fill(marks, with: .color(c(style.band)))
        // the band, its words (the box's art, as the seal's 封 and date: the same in every language)
        let band = CGRect(x: left, y: y0 + 58, width: w, height: 13)
        g.fill(Path(band), with: .color(c(style.band)))
        g.draw(Text(verbatim: "典藏卡带").font(.system(size: 7.5, weight: .heavy, design: .serif)).foregroundStyle(Color(red: 1, green: 0.96, blue: 0.86)),
               at: CGPoint(x: band.midX, y: band.midY), anchor: .center)
        // (12-17: no wider than the front: drawn smaller where its words are long)
        let words = g.resolve(Text(verbatim: "\(title) · \(subtitle)").font(.system(size: 5.5, weight: .bold)).foregroundStyle(c(style.frame).opacity(0.95)))
        let wide = Double(words.measure(in: CGSize(width: 1000, height: 100)).width)
        let fit = min(1, (w - 10) / max(1, wide))
        var line = g
        line.translateBy(x: left + w / 2, y: y0 + 80)
        line.scaleBy(x: fit, y: fit)
        line.draw(words, at: .zero, anchor: .center)
    }

    /// The lid: its front band (the wordmark on it), its top, its side band.
    private func drawLid(_ g: GraphicsContext, style: UnboxStyle, left: Double, top: Double, w: Double, depth: (Double, Double), lidH: Double) {
        var topFace = Path()
        topFace.move(to: CGPoint(x: left, y: top)); topFace.addLine(to: CGPoint(x: left + depth.0, y: top + depth.1))
        topFace.addLine(to: CGPoint(x: left + w + depth.0, y: top + depth.1)); topFace.addLine(to: CGPoint(x: left + w, y: top)); topFace.closeSubpath()
        g.fill(topFace, with: .color(c(style.box).opacity(1)))
        g.fill(topFace, with: .color(.white.opacity(0.12)))
        var side = Path()
        side.move(to: CGPoint(x: left + w, y: top)); side.addLine(to: CGPoint(x: left + w + depth.0, y: top + depth.1))
        side.addLine(to: CGPoint(x: left + w + depth.0, y: top + lidH + depth.1)); side.addLine(to: CGPoint(x: left + w, y: top + lidH)); side.closeSubpath()
        g.fill(side, with: .color(c(style.boxDeep)))
        let front = Path(CGRect(x: left, y: top, width: w, height: lidH))
        g.fill(front, with: .color(c(style.box)))
        g.stroke(front, with: .color(.black.opacity(0.22)), lineWidth: 0.6)
        g.stroke(Path(CGRect(x: left + 3, y: top + 3, width: w - 6, height: lidH - 6)), with: .color(c(style.frame, 0.7)), lineWidth: 0.7)
        // the wordmark: the arc and ZERO
        var arc = Path()
        arc.addArc(center: CGPoint(x: left + 14, y: top + 13), radius: 4.2, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        g.stroke(arc, with: .color(Color(red: 0.25, green: 0.16, blue: 0.10)), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
        g.draw(Text(verbatim: "ZERO").font(.system(size: 6.5, weight: .bold, design: .rounded)).foregroundStyle(Color(red: 0.25, green: 0.16, blue: 0.10)),
               at: CGPoint(x: left + 22, y: top + 12), anchor: .leading)
        g.stroke(topFace, with: .color(.black.opacity(0.2)), lineWidth: 0.6)
    }

    /// The seal over the lid's edge: its upper part on the lid, its lower on
    /// the box; the stamp across the line where it tears.
    private func drawSeal(_ g: GraphicsContext, style: UnboxStyle, left: Double, top: Double, w: Double, lidH: Double, after: Double, lower: Bool) {
        let x = left + w / 2 + 14, sw = 13.0
        let line = top + lidH
        var part = g
        if lower {
            // Torn: the lower part swings down and falls.
            if after >= 0 {
                let u = after / 0.7
                guard u < 1 else { return }
                part.opacity = 1 - Self.smooth((u - 0.5) / 0.5)
                part.translateBy(x: x - sw / 2, y: line)
                part.rotate(by: .degrees(-70 * Self.smooth(u)))
                part.translateBy(x: -(x - sw / 2) - 10 * u, y: -line + 60 * u * u)
            }
            part.clip(to: Path(CGRect(x: x - sw / 2 - 1, y: line, width: sw + 2, height: 40)))
        } else {
            part.clip(to: Path(CGRect(x: x - sw / 2 - 1, y: top - 12, width: sw + 2, height: lidH + 12)))
        }
        // over the lid's top, then down the front
        var onTop = Path()
        onTop.move(to: CGPoint(x: x - sw / 2, y: top)); onTop.addLine(to: CGPoint(x: x - sw / 2 + 9, y: top - 5.25))
        onTop.addLine(to: CGPoint(x: x + sw / 2 + 9, y: top - 5.25)); onTop.addLine(to: CGPoint(x: x + sw / 2, y: top)); onTop.closeSubpath()
        part.fill(onTop, with: .color(c(style.seal)))
        let strip = Path(CGRect(x: x - sw / 2, y: top, width: sw, height: lidH + 26))
        part.fill(strip, with: .color(c(style.seal)))
        part.stroke(Path(CGRect(x: x - sw / 2 + 1.2, y: top - 1, width: sw - 2.4, height: lidH + 28)), with: .color(c(style.sealInk, 0.8)), lineWidth: 0.6)
        // the stamp, 封, right on the line
        part.fill(Path(ellipseIn: CGRect(x: x - 5.8, y: line - 5.8, width: 11.6, height: 11.6)), with: .color(c(style.sealInk)))
        part.draw(Text(verbatim: "封").font(.system(size: 6.5, weight: .heavy, design: .serif)).foregroundStyle(Color(red: 1, green: 0.96, blue: 0.88)),
                  at: CGPoint(x: x, y: line), anchor: .center)
        part.draw(Text(verbatim: year).font(.system(size: 3.6, weight: .bold, design: .serif)).foregroundStyle(c(style.sealInk)),
                  at: CGPoint(x: x, y: line + 14), anchor: .center)
        if !lower || after >= 0 {
            // the torn edge: a ragged white line
            if after >= 0 {
                var rag = Path()
                rag.move(to: CGPoint(x: x - sw / 2, y: line))
                for i in 1...6 { rag.addLine(to: CGPoint(x: x - sw / 2 + Double(i) * sw / 6, y: line + (i % 2 == 0 ? 0.9 : -0.9))) }
                part.stroke(rag, with: .color(.white.opacity(0.9)), lineWidth: 0.8)
            }
        }
    }
}

/// The upper screen while the box is opened.
struct UnboxScreen: View {
    @ObservedObject var model: ConsoleAppModel
    @ObservedObject private var run = UnboxRun.shared
    // (On iOS the app's own phase: UIKit's scene life cycle does not drive
    // SwiftUI's scenePhase.)
    #if os(iOS)
    @ObservedObject private var appPhase = AppScenePhase.shared
    private var phase: ScenePhase { appPhase.phase }
    #else
    @Environment(\.scenePhase) private var phase
    #endif
    private let clock = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()
    var body: some View {
        let cartridge = run.cartridge
        // (12-17: the year the seal on the lower screen dates itself by)
        let year = UnboxPainter.yearWords(CartridgeRecord.since(cartridge) ?? Date())
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let moment = run.times(timeline.date)
            Canvas { context, size in
                UnboxPainter(cartridge: cartridge, t: moment.t, torn: moment.torn, title: cartridge.title, subtitle: cartridge.subtitle, year: year)
                    .draw(context, size: size, card: context.resolveSymbol(id: 0))
            } symbols: {
                GameCardFace(card: GameCardInfo.card(for: cartridge), s: 1).frame(width: 62, height: 59).tag(0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.12, green: 0.085, blue: 0.075))
        .onReceive(clock) { now in
            if run.tick(now) { UnboxScreen.finish(model) }
        }
        // Held while its screen is gone or FoldArc away, on from the same moment after.
        .onAppear { if phase == .active { run.resume() } }
        .onDisappear { run.pause() }
        .onChange(of: phase) { _, now in if now == .active { run.resume() } else { run.pause() } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(cartridge.title)"))
        .accessibilityValue(Text(verbatim: ReelSpeech.value(run.spokenPhase, key: run.phase)))
        .accessibilityIdentifier("unbox-screen")
    }
    /// Over: the card's films, from their opening.
    static func finish(_ model: ConsoleAppModel) {
        guard model.page == .unbox else { return }
        GoldReel.shared.rewind(UnboxRun.shared.cartridge)
        model.replace(with: .reel)
    }
}

/// (12-16) The seal on the lower screen: the box's own paper strip, hanging
/// on down from the upper screen, its stamp (封 in two rings, the card's
/// number; the day it came under it) across the line it tears along, a pull
/// tab with an arrow at its foot. A finger pulls it: the paper gives a little
/// and a tear runs in from its right edge straight through the middle of the
/// stamp; torn, the part below, the stamp's lower half on it, drops away
/// turning, and the top springs back and stays. Each metal its own paper: 金
/// cream with red; 银 pale with blue and a dot for each season, the winter's
/// a pale ice blue; 铜 kraft paper with dark green, creased, a 正 begun in
/// pencil. The strip is 290 × 500 units; its first 60 are out of sight, above
/// the lower screen's top edge.
struct UnboxSealPainter {
    var cartridge: Cartridge
    /// The card's number and the day on the stamp (the box's art, as its 封:
    /// the same in every language).
    var number: String
    var day: String
    /// How far it is pulled now (0 … 1: 1 tears it); how far a tear had run
    /// in before a finger let go of it untorn.
    var pull: Double
    var crack = 0.0
    /// Seconds since the tear (nil: not torn yet); how far it was pulled as
    /// it tore (1 by a finger; 0 by itself, by A or by a swipe across).
    var torn: Double?
    var pullAtTear = 0.0

    static let width = 290.0, length = 500.0, hidden = 60.0
    /// The tear's line: across the stamp's middle, a little ragged, its ends
    /// on the line itself.
    static let stampY = 205.0
    private static let rag: [Double] = [0, 5.5, -4, 7, -6.5, 3, -7.5, 6, -3, 7.5, -5, 4, 0]
    static let tearLine: [CGPoint] = rag.enumerated().map { index, dy in
        CGPoint(x: width * Double(index) / Double(rag.count - 1), y: stampY + dy)
    }
    /// How far the paper gives under a whole pull (units down).
    static let give = 34.0
    /// How far the tear has run in from the right edge (0 … 1) at a pull:
    /// at first the paper only gives.
    static func front(_ pull: Double) -> Double { clamp((pull - 0.12) / 0.88) }

    func draw(_ context: GraphicsContext, strip: CGRect) {
        let unit = Double(strip.width) / Self.width
        guard unit > 0 else { return }
        let style = UnboxStyle.of(cartridge)
        let space = Self.inUnits(context, strip: strip, unit: unit)
        let parts = self.parts()
        // One shadow for the parts together (none falls from one onto the
        // other), set in points.
        var shade = context
        shade.addFilter(.shadow(color: Color(red: 0.24, green: 0.16, blue: 0.12).opacity(0.3), radius: 8 * unit, x: 9 * unit, y: 13 * unit))
        shade.drawLayer { layer in
            let inLayer = Self.inUnits(layer, strip: strip, unit: unit)
            for part in parts {
                Self.place(part, in: inLayer).fill(Self.sheet, with: .color(c(style.seal)))
            }
        }
        for part in parts {
            let g = Self.place(part, in: space)
            drawStrip(g, style: style)
            if part.lower != nil { drawEdge(g, front: part.front) }
        }
        if let torn {
            drawBits(space, torn: torn, from: Self.give * pullAtTear, style: style)
        } else {
            // A tear begun and let go of: a slit in from the right edge, as
            // far as it ran.
            let reach = max(Self.front(pull), crack)
            if reach > 0 {
                let g = Self.place(Part(lower: nil, shift: Self.give * Self.clamp(pull)), in: space)
                var slit = Path()
                slit.addLines(Self.span(from: Self.width * (1 - reach)))
                g.stroke(slit, with: .color(Color(red: 0.25, green: 0.17, blue: 0.12).opacity(0.5)), lineWidth: 1.8)
            }
        }
    }

    /// One part of the strip as drawn now: the whole strip (`lower` nil), or
    /// the part above the tear or the part below it; moved down by `shift`,
    /// the part below turned by `turn` degrees about `pivot`, where the tear
    /// has got to (`front`); `opacity` fading it.
    private struct Part {
        var lower: Bool?
        var shift: Double
        var turn = 0.0
        var pivot = CGPoint.zero
        var front = 1.0
        var opacity = 1.0
    }
    private func parts() -> [Part] {
        if let torn {
            let sag = Self.give * pullAtTear
            // The tear runs the rest of the way across at once.
            let f0 = Self.front(pullAtTear)
            let f = f0 + (1 - f0) * Self.smooth(torn / 0.12)
            var result: [Part] = []
            let fade = 1 - Self.smooth((torn - 0.35) / 0.4)
            if fade > 0 {
                // The part below drops away, turning about its last hold.
                let turn = 7 * f + 10 * Self.smooth((torn - 0.06) / 0.35) + 16 * max(0, torn - 0.25)
                let drop = sag + 20 * Self.smooth(torn / 0.2) + 600 * pow(max(0, torn - 0.1), 2)
                result.append(Part(lower: true, shift: drop, turn: turn, pivot: Self.point(at: Self.width * (1 - f)), front: f, opacity: fade))
            }
            // The top: what pulled at it is gone; it springs back up and stays.
            let back = sag * exp(-torn / 0.09) * cos(torn * 2 * Double.pi / 0.3)
            result.append(Part(lower: false, shift: back, front: f))
            return result
        }
        let sag = Self.give * Self.clamp(pull)
        let f = Self.front(pull)
        guard f > 0 else { return [Part(lower: nil, shift: sag)] }
        // Tearing: the part below hangs from where the tear has got to.
        return [Part(lower: true, shift: sag, turn: 7 * f, pivot: Self.point(at: Self.width * (1 - f)), front: f),
                Part(lower: false, shift: sag, front: f)]
    }
    private static func place(_ part: Part, in space: GraphicsContext) -> GraphicsContext {
        var g = space
        g.opacity = part.opacity
        g.translateBy(x: 0, y: part.shift)
        if part.turn != 0 {
            g.translateBy(x: part.pivot.x, y: part.pivot.y)
            g.rotate(by: .degrees(part.turn))
            g.translateBy(x: -part.pivot.x, y: -part.pivot.y)
        }
        if let lower = part.lower { g.clip(to: side(lower)) }
        return g
    }
    private static func inUnits(_ context: GraphicsContext, strip: CGRect, unit: Double) -> GraphicsContext {
        var g = context
        g.translateBy(x: strip.minX, y: strip.minY - hidden * unit)
        g.scaleBy(x: unit, y: unit)
        return g
    }

    /// The strip itself: its paper (on up out of sight), its fibres, the two
    /// printed rules, each metal's own marks, the stamp and the tab.
    private func drawStrip(_ g: GraphicsContext, style: UnboxStyle) {
        let paper = style.seal, ink = c(style.sealInk)
        g.fill(Self.sheet, with: .color(c(paper)))
        for (k, fibre) in Self.fibres.enumerated() {
            let d = (5 + 4 * Double(k)) / 255
            g.stroke(fibre, with: .color(Color(red: paper.0 - d, green: paper.1 - d, blue: paper.2 - d).opacity(0.47)), lineWidth: 1)
        }
        g.fill(Path(CGRect(x: 12, y: -Self.hidden - 40, width: 4, height: Self.length + Self.hidden + 40)), with: .color(ink))
        g.fill(Path(CGRect(x: Self.width - 17, y: -Self.hidden - 40, width: 4, height: Self.length + Self.hidden + 40)), with: .color(ink))
        switch cartridge {
        case .bronze:
            // kraft paper's creases, and a tally begun in pencil
            for crease in Self.creases {
                g.stroke(crease.ridge, with: .color(Color(red: 236 / 255, green: 210 / 255, blue: 170 / 255).opacity(0.55)), lineWidth: 3)
                g.stroke(crease.fold, with: .color(Color(red: 170 / 255, green: 132 / 255, blue: 88 / 255).opacity(0.47)), lineWidth: 2)
            }
            g.draw(Text(verbatim: "正").font(.system(size: 40, weight: .light)).foregroundStyle(Color(red: 90 / 255, green: 80 / 255, blue: 70 / 255).opacity(0.8)),
                   at: CGPoint(x: 44, y: 386), anchor: .topLeading)
        case .silver:
            // the four seasons, the winter's a pale ice blue
            for (i, dot) in Self.seasons.enumerated() {
                let r = CGRect(x: 66 + 44 * Double(i), y: 367, width: 26, height: 26)
                g.fill(Path(ellipseIn: r), with: .color(Color(red: dot.0 / 255, green: dot.1 / 255, blue: dot.2 / 255)))
                g.stroke(Path(ellipseIn: r.insetBy(dx: 1, dy: 1)), with: .color(ink), lineWidth: 2)
            }
        case .gold:
            break
        }
        // the stamp, across the line it tears along; the day under it
        let x = Self.width / 2, y = Self.stampY
        g.stroke(Path(ellipseIn: CGRect(x: x - 82.5, y: y - 82.5, width: 165, height: 165)), with: .color(ink), lineWidth: 7)
        g.stroke(Path(ellipseIn: CGRect(x: x - 70.5, y: y - 70.5, width: 141, height: 141)), with: .color(ink), lineWidth: 3)
        g.draw(Text(verbatim: "封").font(.system(size: 77, weight: .heavy, design: .serif)).foregroundStyle(ink), at: CGPoint(x: x, y: y - 10), anchor: .center)
        g.draw(Text(verbatim: "No. \(number)").font(.system(size: 17, weight: .bold)).foregroundStyle(ink), at: CGPoint(x: x, y: y + 47), anchor: .center)
        g.draw(Text(verbatim: day).font(.system(size: 19, weight: .medium)).foregroundStyle(ink), at: CGPoint(x: x, y: y + 120), anchor: .center)
        // the pull tab, an arrow down on it
        g.fill(Path(roundedRect: CGRect(x: 75, y: 436, width: 140, height: 50), cornerRadius: 22, style: .continuous), with: .color(ink))
        var arrow = Path()
        arrow.move(to: CGPoint(x: x, y: 447))
        arrow.addLine(to: CGPoint(x: x, y: 474))
        arrow.move(to: CGPoint(x: x - 11, y: 463))
        arrow.addLine(to: CGPoint(x: x, y: 474))
        arrow.addLine(to: CGPoint(x: x + 11, y: 463))
        g.stroke(arrow, with: .color(Color(red: 1, green: 0.98, blue: 0.94)), style: StrokeStyle(lineWidth: 4.5, lineCap: .round, lineJoin: .round))
    }
    /// A torn edge: the paper's fibres white along the part of the line torn
    /// so far (the half inside the part shows).
    private func drawEdge(_ g: GraphicsContext, front: Double) {
        let span = Self.span(from: Self.width * (1 - front))
        guard span.count > 1 else { return }
        var edge = Path()
        edge.addLines(span)
        g.stroke(edge, with: .color(.white.opacity(0.8)), lineWidth: 2.4)
    }
    /// Bits of paper and of the stamp flying off the tear.
    private func drawBits(_ g: GraphicsContext, torn: Double, from shift: Double, style: UnboxStyle) {
        guard torn >= 0, torn < 0.7 else { return }
        var random = ReelRandom(seed: 0x5EA2)
        for k in 0..<8 {
            let x0 = Self.width * (Double(k) + 0.5) / 8 + random.range(-10, 10)
            let vx = random.range(-70, 70), vy = random.range(-150, -40), spin = random.range(-9, 9)
            var bit = g
            bit.opacity = 1 - torn / 0.7
            bit.translateBy(x: x0 + vx * torn, y: Self.stampY + shift + vy * torn + 700 * torn * torn)
            bit.rotate(by: .radians(spin * torn))
            let paper = style.seal
            bit.fill(Path(CGRect(x: -3.5, y: -2, width: 7, height: 4)),
                     with: .color(k % 3 == 0 ? c(style.sealInk) : Color(red: paper.0 - 0.08, green: paper.1 - 0.08, blue: paper.2 - 0.08)))
        }
    }

    private static let sheet = Path(CGRect(x: 0, y: -hidden - 40, width: width, height: length + hidden + 40))
    /// What is above the tear's line, or below it (wide of the strip either side).
    private static func side(_ lower: Bool) -> Path {
        let far = lower ? length + 140 : -hidden - 140
        var path = Path()
        path.move(to: CGPoint(x: -30, y: far))
        path.addLine(to: CGPoint(x: -30, y: stampY))
        // (point by point: addLines would begin a separate subpath)
        for point in tearLine { path.addLine(to: point) }
        path.addLine(to: CGPoint(x: width + 30, y: stampY))
        path.addLine(to: CGPoint(x: width + 30, y: far))
        path.closeSubpath()
        return path
    }
    /// The tear's line at `x`.
    static func point(at x: Double) -> CGPoint {
        let line = tearLine
        guard let i = line.firstIndex(where: { Double($0.x) >= x }) else { return line[line.count - 1] }
        guard i > 0 else { return line[0] }
        let a = line[i - 1], b = line[i]
        let k = (x - Double(a.x)) / Double(b.x - a.x)
        return CGPoint(x: x, y: Double(a.y) + Double(b.y - a.y) * k)
    }
    /// The tear's line from `x` to the right edge.
    static func span(from x: Double) -> [CGPoint] {
        guard x < width else { return [] }
        return [point(at: x)] + tearLine.filter { Double($0.x) > x }
    }
    /// The paper's fibres: short strokes in three shades, the same on every strip.
    private static let fibres: [Path] = {
        var random = ReelRandom(seed: 0xF1B2)
        var paths = [Path(), Path(), Path()]
        for _ in 0..<170 {
            let x = random.range(0, width), y = random.range(-hidden, length)
            let dx = random.range(-6, 6), dy = random.range(4, 14)
            let k = random.int(3)
            paths[k].move(to: CGPoint(x: x, y: y))
            paths[k].addLine(to: CGPoint(x: x + dx, y: y + dy))
        }
        return paths
    }()
    /// 铜's creases: a light ridge and the fold's shadow beside it, each a little askew.
    private static let creases: [(ridge: Path, fold: Path)] = [(38.0, 18.0, 22.0), (132, -26, -20), (268, 31, 27), (341, -12, -16), (452, 22, 25)].map { item in
        let (y, a, b) = item
        var ridge = Path(), fold = Path()
        ridge.move(to: CGPoint(x: 0, y: y))
        ridge.addLine(to: CGPoint(x: width, y: y + a))
        fold.move(to: CGPoint(x: 0, y: y + 4))
        fold.addLine(to: CGPoint(x: width, y: y + 4 + b))
        return (ridge: ridge, fold: fold)
    }
    /// 银's seasons: spring, summer, autumn, winter.
    private static let seasons: [(Double, Double, Double)] = [(120, 186, 120), (90, 150, 220), (226, 140, 70), (190, 224, 244)]
    private static func clamp(_ v: Double) -> Double { min(1, max(0, v)) }
    private static func smooth(_ v: Double) -> Double { let k = clamp(v); return k * k * (3 - 2 * k) }
    private func c(_ v: (Double, Double, Double), _ a: Double = 1) -> Color { Color(red: v.0, green: v.1, blue: v.2).opacity(a) }
}

/// (12-16) Where the seal hangs on the lower screen (from its top edge, in
/// the middle, as long as the room above the words allows) and how far a
/// finger pulls it down to tear it.
struct UnboxSealFit {
    /// The strip's part in sight.
    let strip: CGRect
    /// The finger's travel down that tears it (points).
    let threshold: Double
    init(size: CGSize, s: Double) {
        let height = Double(size.height), width = Double(size.width)
        let sight = UnboxSealPainter.length - UnboxSealPainter.hidden
        let tall = max(40, min(height * 0.6, height - 46 * s))
        let wide = min(UnboxSealPainter.width * tall / sight, width * 0.8)
        let shown = wide / UnboxSealPainter.width * sight
        strip = CGRect(x: (width - wide) / 2, y: 0, width: wide, height: shown)
        threshold = max(28, shown * 0.32)
    }
    /// A finger's drag as a pull (0 … 1): down, and more down than across.
    func fraction(_ drag: CGSize) -> Double {
        let down = Double(drag.height)
        guard down > 0, down >= abs(Double(drag.width)) else { return 0 }
        return min(1, down / threshold)
    }
}

/// A finger let go of the seal untorn: when, and how far it had pulled.
private struct UnboxLetGo {
    var at: Date
    var pull: Double
}

/// The lower screen (12-16: the seal hanging there, UnboxSealPainter): a
/// finger pulls it down and it tears; a swipe across tears it too, as A
/// does; B leaves the ceremony for the films at once. While a finger drags,
/// the seal does not tear by itself; let go untorn, it goes back up, and the
/// two seconds begin again.
struct UnboxPage: View {
    @ObservedObject var model: ConsoleAppModel
    var s: Double
    @ObservedObject private var run = UnboxRun.shared
    @Environment(\.appWhole) private var whole
    /// A finger's drag on the seal so far (nil: none).
    @GestureState private var drag: CGSize? = nil
    /// How far a tear had run when a finger let go of it untorn (it stays);
    /// how far it was pulled as it tore.
    @State private var crack = 0.0
    @State private var pullAtTear = 0.0
    /// A finger let go untorn: the strip goes back up from where it was.
    @State private var letGo: UnboxLetGo?
    #if RENDER_PREVIEW
    /// A source render's still: a finger's pull held there (0 … 1), and a
    /// tear let go of that far.
    static var stillPull: Double?
    static var stillCrack = 0.0
    #endif
    var body: some View {
        register()
        let cartridge = run.cartridge
        let number = GoldReel.shared.ownPlan(cartridge).code
        let day = Self.day(CartridgeRecord.since(cartridge) ?? Date())
        // (The keys' cursor on the seal: in a console's screen as on every
        // page; over the whole display only while keys move it, in every look,
        // a touch needing none there; gone once the seal is torn.)
        let ring = run.tornAt == nil && model.showsCursor(on: "unbox.tear", whole: whole, drawn: true)
        return VStack(spacing: 8 * s) {
            GeometryReader { proxy in
                let fit = UnboxSealFit(size: proxy.size, s: s)
                let held = heldPull(fit)
                let words = self.words(pulling: (held ?? 0) > 0.1)
                ZStack(alignment: .top) {
                    // (Still until something moves on its own: the tear, or the strip going back up after a let-go;
                    // a finger's pull draws it again as it goes.)
                    TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: run.tornAt == nil && letGo == nil)) { timeline in
                        let moment = run.times(timeline.date)
                        let pull = held ?? springBack(at: timeline.date)
                        Canvas { context, _ in
                            UnboxSealPainter(cartridge: cartridge, number: number, day: day, pull: pull, crack: crackSoFar,
                                             torn: moment.torn, pullAtTear: pullAtTear)
                                .draw(context, strip: fit.strip)
                        }
                    }
                    if ring {
                        MenuCursorRing(shape: RoundedRectangle(cornerRadius: 5 * s, style: .continuous), s: s)
                            .frame(width: fit.strip.width + 12 * s, height: fit.strip.height + 4 * s)
                            .position(x: fit.strip.midX, y: fit.strip.midY + 4 * s)
                    }
                    VStack(spacing: 4 * s) {
                        Text(words.title)
                            .font(.system(size: 13 * s, weight: .bold, design: .rounded))
                        Text(words.note)
                            .font(.system(size: 9 * s, weight: .medium)).foregroundStyle(SystemMenuStyle.inkSoft)
                    }
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
                .contentShape(Rectangle())
                .gesture(tearing(fit))
                .onTapGesture { model.focus = "unbox.tear" }
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { run.tear(by: true) }
                .accessibilityIdentifier("unbox-swipe")
            }
            AppNote(text: String(localized: "B 跳过，直接放片子。"), s: s)
        }
        .padding([.horizontal, .bottom], 10 * s)
        .onChange(of: drag != nil) { _, dragging in run.pull(dragging) }
        .onDisappear { run.pull(false) }
    }
    /// What the pad says: before the tear (a finger pulling, or not), while
    /// the card is in the air, once it has clicked in.
    private func words(pulling: Bool) -> (title: String, note: String) {
        guard run.tornAt != nil else {
            return pulling ? (String(localized: "再往下拉一点"), String(localized: "封条正从盒盖下面撕开"))
                : (String(localized: "往下拉封条，把它撕开"), String(localized: "不想拉也行：等两秒，它自己开。"))
        }
        if run.seated { return (String(localized: "卡带进掌机了"), String(localized: "接着就是开场。")) }
        // (12-15: the seal torn first; the box open once its lid is seen off, not at the tear)
        return run.lidOff ? (String(localized: "盒子打开了"), String(localized: "卡带马上就进掌机。"))
            : (String(localized: "封条撕开了"), String(localized: "盒子马上打开。"))
    }
    /// How far a finger pulls the seal now (nil: no finger on it).
    private func heldPull(_ fit: UnboxSealFit) -> Double? {
        #if RENDER_PREVIEW
        if let still = Self.stillPull { return still }
        #endif
        return drag.map { fit.fraction($0) }
    }
    private var crackSoFar: Double {
        #if RENDER_PREVIEW
        return max(crack, Self.stillCrack)
        #else
        return crack
        #endif
    }
    /// Let go untorn: the strip going back up.
    private func springBack(at now: Date) -> Double {
        guard let letGo, run.tornAt == nil else { return 0 }
        let k = now.timeIntervalSince(letGo.at) / 0.3
        return k >= 1 ? 0 : letGo.pull * (1 - k) * (1 - k)
    }
    /// A finger on the seal: pulled down far enough, it tears under the
    /// finger; a swipe across tears it, as it always did; let go untorn, it
    /// goes back up and the tear stays as far as it ran.
    private func tearing(_ fit: UnboxSealFit) -> some Gesture {
        DragGesture(minimumDistance: 6 * s)
            .updating($drag) { value, state, _ in state = value.translation }
            .onChanged { value in
                guard run.tornAt == nil, fit.fraction(value.translation) >= 1 else { return }
                pullAtTear = 1
                run.tear(by: true)
            }
            .onEnded { value in
                guard run.tornAt == nil else { return }
                let moved = value.translation
                if abs(moved.width) > abs(moved.height), abs(moved.width) >= 16 * s {
                    run.tear(by: true)
                    return
                }
                let pull = fit.fraction(moved)
                crack = max(crack, UnboxSealPainter.front(pull))
                letGo = UnboxLetGo(at: Date(), pull: pull)
            }
    }
    /// The day on the stamp, as the box's art prints it: year, month and day
    /// in figures, with points between.
    static func day(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d.%02d.%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
    private func register() {
        guard model.page == .unbox else { return }
        model.layout = [["unbox.tear"], [ConsoleAppModel.barLeft]]
        model.handlers = ["unbox.tear": { run.tear(by: true) }, ConsoleAppModel.barLeft: { leave() }]
        model.adjusters = ["unbox.tear": { _ in run.tear(by: true) }]
        model.registered(initial: "unbox.tear")
    }
    private func leave() {
        run.skip()
        UnboxScreen.finish(model)
    }
}
