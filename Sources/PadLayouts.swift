import Foundation
import CoreGraphics

// Layouts for an iPad's window with no fold: the iPad full screen, or a window of it (iPadOS
// resizes any app's window). Chosen by the room the window gives; where they do not fit, the
// layouts drawn before are drawn (the phone's console, the controller's). Pure geometry, Foundation
// and CoreGraphics only, so that the checks (Tests/PadLayoutsMain.swift) build with swiftc alone,
// as FoldGeometry's do. Which device may use them at all is PadLayoutGate's (PadPlay.swift).

// MARK: - How much room the window gives

enum WindowRoom: String, CaseIterable, Equatable {
    /// An iPad full screen, or a window as large.
    case large
    /// Half a large display, a middling window: the tablet's layouts where they fit.
    case medium
    /// A phone, a small window, a quarter of a display: the phone's layouts.
    case compact
    /// A display with a fold (the iPhone Duo's inner display): its own layouts, whatever its
    /// size (669 × 951 would read as medium).
    case folding

    static let largeShort = 700.0, largeLong = 900.0
    static let mediumShort = 520.0, mediumLong = 700.0

    static func of(_ size: CGSize, hasFold: Bool = false) -> WindowRoom {
        if hasFold { return .folding }
        let short = Double(min(size.width, size.height))
        let long = Double(max(size.width, size.height))
        if short >= largeShort && long >= largeLong { return .large }
        if short >= mediumShort && long >= mediumLong { return .medium }
        return .compact
    }
    var usesPadLayouts: Bool { self == .large || self == .medium }
}

/// The window's own corner: iPadOS draws a window's controls (close, minimise, arrange) at its
/// top leading corner. The app reads where they are from the system
/// (GeometryProxy.containerCornerInsets, zero where none are shown); `corner` is a generous
/// stand-in for the checks and the pictures only.
enum PadWindowControls {
    static let corner = CGRect(x: 0, y: 0, width: 96, height: 44)
    /// The least window asked for on an iPad (PadWindow): the controller's layouts have their room in it.
    static let minimumWindow = CGSize(width: 390, height: 560)
    /// The region to keep clear, from the top leading corner inset the system reports.
    static func region(topLeading: CGSize) -> CGRect? {
        guard topLeading.width > 0.5, topLeading.height > 0.5 else { return nil }
        return CGRect(origin: .zero, size: topLeading)
    }
}

// MARK: - Whole device pixels

enum PixelSnap {
    /// The largest scale not over `scale` that puts a whole number of device pixels under each of
    /// the console's pixels (`displayScale` device pixels a point) — unless that gives up more
    /// than a tenth of the size: then `scale` as it is.
    static func scale(_ scale: Double, displayScale: Double, keep: Double = 0.9) -> Double {
        guard scale > 0, displayScale > 0 else { return max(0, scale) }
        let whole = (scale * displayScale + 0.000000001).rounded(.down) / displayScale
        let keepsSize = whole >= scale * keep
        return whole > 0 && keepsSize ? whole : scale
    }
    static func isWhole(_ scale: Double, displayScale: Double) -> Bool {
        let pixels = scale * displayScale
        return abs(pixels - pixels.rounded()) < 0.000001
    }
}

private func padClamp(_ value: Double, _ low: Double, _ high: Double) -> Double { max(low, min(high, value)) }
/// Two rects share some area (touching edges do not count).
private func padOverlaps(_ a: CGRect, _ b: CGRect) -> Bool {
    let both = a.intersection(b)
    return !both.isNull && both.width > 0.000001 && both.height > 0.000001
}
private func padRect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect {
    CGRect(x: x, y: y, width: w, height: h)
}
fileprivate extension CGRect {
    var left: Double { Double(minX) }
    var top: Double { Double(minY) }
    var right: Double { Double(maxX) }
    var bottom: Double { Double(maxY) }
    var centerX: Double { Double(midX) }
    var centerY: Double { Double(midY) }
    var w: Double { Double(width) }
    var h: Double { Double(height) }
}

// MARK: - The console on an iPad's window

/// The console laid out for an iPad's window. The iPad in the hands is the console's body, so
/// nothing of a console is drawn round the screens (no speaker grilles, sliders, name or lights):
/// two screens as large as whole pixels allow, a line for the hinge, and the keys where the thumbs
/// are. The keys are sized for thumbs, not for the display: A B X Y is 64 points on every iPad
/// full screen held across, and never under 48; every place a finger presses takes a touch 44
/// points or more across (`touchTargets`).
///
/// Wider than tall (掌机模式 chosen across, and 手柄模式 · 经典 across): the screens one over the
/// other in the middle, a column of keys either side at the height a hand holding the side comes
/// to (a little under the middle): L ZL, the Circle Pad, the cross on the left; ZR R, A B X Y (the
/// C Stick at its upper left), SELECT START, and the microphone, HOME and POWER in a row on the
/// right.
/// Taller than wide (掌机模式): the upper screen across the top, the touch screen under it with a
/// column of keys either side; the microphone, HOME and POWER in the middle of the foot. The keys
/// come down in size only as far as the touch screen needs to stay 1.25 times the console's own;
/// where it cannot, `fits` is false and the phone's console is drawn instead (an iPad mini upright,
/// half of a 13-inch display).
///
/// `upper` and `lower` are the pictures, at whole device pixels where that costs a tenth or less;
/// each screen's rim (LCDFrame: the picture stands `rim` points in) is round them (`upperFrame`,
/// `lowerFrame`, what the views are drawn at), and `between` parts the two pictures: both rims and
/// a band for the fold line. Where the window is too small for any console to have its room and it is
/// not taller than wide by a tenth, `fallback` lays the arrangement across with smaller screens.
struct PadPlayLayout: Equatable {
    /// The keys' sizes at `unit`. The parts drawn at a fixed height (HOME, POWER, the microphone,
    /// START and SELECT) keep it, as their views have it.
    struct Sizes: Equatable {
        var unit: Double
        var key: Double
        var cluster: Double { key * 3.05 }
        var pad: Double { 132 * unit }
        var cross: Double { 148 * unit }
        var stick: Double { max(PadPlayLayout.touch, 48 * unit) }
        var shoulder: CGSize { CGSize(width: 96 * unit, height: max(PadPlayLayout.touch, 46 * unit)) }
        var small: CGSize { CGSize(width: 92 * unit, height: 36) }
        var home: CGSize { CGSize(width: 96 * unit, height: 56) }
        var power: CGSize { CGSize(width: 48, height: 34) }
        var mic: CGSize { CGSize(width: 64, height: 30) }
        /// What a column of keys needs across: the widest of its parts, two shoulder keys side by side.
        var column: Double {
            let shoulders = 2 * Double(shoulder.width) + 8
            return max(cluster, pad, cross, shoulders)
        }
        init(unit: Double, keys: Double = 1) {
            self.unit = unit
            key = PadPlayLayout.keySize * unit * max(1, keys)
        }
    }

    var size: CGSize
    var wide: Bool
    var unit: Double
    /// One of A B X Y, across.
    var key: Double
    var upper: CGRect
    var lower: CGRect
    /// Between the two screens: a line, nothing to press.
    var hinge: CGRect
    var left: CGRect
    var right: CGRect
    var l: CGRect
    var zl: CGRect
    var zr: CGRect
    var r: CGRect
    var pad: CGRect
    var cross: CGRect
    var abxy: CGRect
    var cStick: CGRect
    var start: CGRect
    var select: CGRect
    var home: CGRect
    var power: CGRect
    var mic: CGRect
    /// Everything has its room: both screens at least 1.25 times the console's own (0.4 for
    /// `fallback`), the columns wide and high enough, A B X Y not under 48. Where not, the layouts
    /// drawn before.
    var fits: Bool

    /// Upper and lower screens' scales against the console's own (400 × 240, 320 × 240).
    var upperScale: Double { upper.w / 400 }
    var lowerScale: Double { lower.w / 320 }
    /// The screens as drawn: the pictures with their rims round them.
    var upperFrame: CGRect { upper.insetBy(dx: -Self.rim, dy: -Self.rim) }
    var lowerFrame: CGRect { lower.insetBy(dx: -Self.rim, dy: -Self.rim) }
    /// Everything pressed, by name, as drawn.
    var controls: [(String, CGRect)] {
        [("L", l), ("ZL", zl), ("ZR", zr), ("R", r), ("Circle Pad", pad), ("cross", cross), ("A B X Y", abxy),
         ("C Stick", cStick), ("START", start), ("SELECT", select), ("HOME", home), ("POWER", power), ("MIC", mic)]
    }
    /// The four face keys round A B X Y's middle (ControllerModeView.abxy: 1.02 keys apart).
    var faces: [(String, CGRect)] {
        let gap = key * 1.02, half = key / 2
        let x = abxy.centerX, y = abxy.centerY
        return [("X", padRect(x - half, y - gap - half, key, key)), ("A", padRect(x + gap - half, y - half, key, key)),
                ("B", padRect(x - half, y + gap - half, key, key)), ("Y", padRect(x - gap - half, y - half, key, key))]
    }
    /// Every place a finger presses, as large as its view takes a touch: START 8 points over its
    /// 36, SELECT 8 under (SmallKey), POWER 5 over and under its 34, the microphone 7 over and
    /// under its 30 (MicHole); the others as drawn.
    var touchTargets: [(String, CGRect)] {
        var all: [(String, CGRect)] = [("L", l), ("ZL", zl), ("ZR", zr), ("R", r), ("Circle Pad", pad), ("cross", cross),
                                       ("C Stick", cStick)]
        all += faces
        let s = Self.self
        all.append(("START", padRect(start.left, start.top - s.startRoom, start.w, start.h + s.startRoom)))
        all.append(("SELECT", padRect(select.left, select.top, select.w, select.h + s.selectRoom)))
        all.append(("HOME", home))
        all.append(("POWER", padRect(power.left, power.top - s.powerRoom, power.w, power.h + 2 * s.powerRoom)))
        all.append(("MIC", padRect(mic.left, mic.top - s.micRoom, mic.w, mic.h + 2 * s.micRoom)))
        return all
    }

    static let keySize = 64.0
    static let leastUnit = 0.75
    static let leastScreen = 1.25
    /// A small window's screens (`fallback`): not under 0.4 times the console's.
    static let leastFallbackScreen = 0.4
    /// LCDFrame: the picture 6 points in from the screen's edge.
    static let rim = 6.0
    /// Between the two pictures: both rims and an 8-point band for the fold line.
    static let between = 2 * rim + 8
    static let margin = 12.0
    /// A finger's touch, the least any place pressed takes.
    static let touch = 44.0
    /// Where a hand holding the side comes to, as a part of the height (wide; tall: of the room
    /// under the touch screen's top).
    static let wideAnchor = 0.58, tallAnchor = 0.52
    /// The room the views add round what they draw (ControllerModeView's startKey, selectKey,
    /// powerKey; MicHole's own).
    static let startRoom = 8.0, selectRoom = 8.0, powerRoom = 5.0, micRoom = 7.0

    /// Held across, the keys keep their size on any iPad full screen (the shorter side 744 points
    /// or more, a mini's) and come down only in a smaller window.
    static func wideUnit(_ size: CGSize) -> Double {
        padClamp(Double(min(size.width, size.height)) / 744, leastUnit, 1)
    }

    /// The tablet's console for a window, where the window has a tablet's room, no fold and the
    /// layout fits; nil keeps the layouts drawn before.
    static func choose(size: CGSize, top: Double = 0, bottom: Double = 0, leading: Double = 0, trailing: Double = 0,
                       avoid: [CGRect] = [], displayScale: Double = 2, hasFold: Bool = false) -> Self? {
        guard WindowRoom.of(size, hasFold: hasFold).usesPadLayouts else { return nil }
        let layout = calculate(size: size, top: top, bottom: bottom, leading: leading, trailing: trailing,
                               avoid: avoid, displayScale: displayScale)
        return layout.fits ? layout : nil
    }

    /// A window no console has its room in, and not taller than wide by a tenth (a small window, a
    /// square one): the arrangement across — the screens in the middle, the keys either side, as large
    /// as the window leaves them (not under 0.4 times the console's), the keys as across (48 and more).
    /// Nil with a fold, in a window taller than that (the phone's console, or 手柄模式's upright, has
    /// it), and where even this does not fit.
    static func fallback(size: CGSize, top: Double = 0, bottom: Double = 0, leading: Double = 0, trailing: Double = 0,
                         avoid: [CGRect] = [], displayScale: Double = 2, hasFold: Bool = false) -> Self? {
        guard !hasFold, Double(size.width) * 1.1 >= Double(size.height) else { return nil }
        let across = layout(size: size, unit: wideUnit(size), wide: true, top: top, bottom: bottom, leading: leading,
                            trailing: trailing, avoid: avoid, displayScale: displayScale, keys: 1, least: leastFallbackScreen)
        return across.fits ? across : nil
    }

    static func calculate(size: CGSize, top: Double = 0, bottom: Double = 0, leading: Double = 0, trailing: Double = 0,
                          avoid: [CGRect] = [], displayScale: Double = 2, keys: Double = 1) -> Self {
        let wide = Double(size.width) >= Double(size.height) * 1.05
        if wide {
            return layout(size: size, unit: wideUnit(size), wide: true, top: top, bottom: bottom, leading: leading,
                          trailing: trailing, avoid: avoid, displayScale: displayScale, keys: keys, least: leastScreen)
        }
        // Upright: the largest keys (1, 0.95, … 0.75) that leave the touch screen its room.
        var tried: Self?
        for step in 0...5 {
            let unit = 1 - 0.05 * Double(step)
            let p = layout(size: size, unit: unit, wide: false, top: top, bottom: bottom, leading: leading,
                           trailing: trailing, avoid: avoid, displayScale: displayScale, keys: keys, least: leastScreen)
            if p.fits { return p }
            tried = p
        }
        return tried!
    }

    /// Laid out from the top; only where something would be under a region to avoid (the window's
    /// controls, top leading) is it laid out again from under that region. (Across, the screens
    /// are in the middle and the keys low: the corner is clear, nothing moves.)
    private static func layout(size: CGSize, unit u: Double, wide: Bool, top: Double, bottom: Double, leading: Double,
                               trailing: Double, avoid: [CGRect], displayScale: Double, keys: Double, least: Double) -> Self {
        let first = place(size: size, unit: u, wide: wide, top: top, bottom: bottom, leading: leading, trailing: trailing,
                          floor: 0, displayScale: displayScale, keys: keys, least: least)
        let parts = [first.upperFrame, first.lowerFrame] + first.touchTargets.map { $0.1 }
        let covered = avoid.contains { a in parts.contains { padOverlaps(a, $0) } }
        guard covered else { return first }
        let floor = avoid.map { $0.bottom + 6 }.max() ?? 0
        return place(size: size, unit: u, wide: wide, top: top, bottom: bottom, leading: leading, trailing: trailing,
                     floor: floor, displayScale: displayScale, keys: keys, least: least)
    }

    private static func place(size: CGSize, unit u: Double, wide: Bool, top: Double, bottom: Double, leading: Double,
                              trailing: Double, floor: Double, displayScale: Double, keys: Double, least: Double) -> Self {
        let w = Double(max(0, size.width)), h = Double(max(0, size.height)), m = margin
        let z = Sizes(unit: u, keys: keys)
        let y0 = max(max(0, top) + m, floor)
        let y1 = h - max(0, bottom) - m
        let x0 = max(0, leading) + m, x1 = w - max(0, trailing) - m
        if wide {
            return placeWide(size: size, z: z, x0: x0, x1: x1, y0: y0, y1: y1, displayScale: displayScale, least: least)
        }
        return placeTall(size: size, z: z, x0: x0, x1: x1, y0: y0, y1: y1, displayScale: displayScale, least: least)
    }

    private static func placeWide(size: CGSize, z: Sizes, x0: Double, x1: Double, y0: Double, y1: Double,
                                  displayScale: Double, least: Double) -> Self {
        let u = z.unit, gap = between, column = z.column + 16
        let sh = z.shoulder, sm = z.small, hm = z.home, pw = z.power, mc = z.mic
        // The screens: as large as the height and the two columns leave, at whole pixels.
        let acrossRoom = (x1 - x0 - 2 * column) / 400
        let highRoom = (y1 - y0 - gap) / 480
        let s = PixelSnap.scale(max(0, min(highRoom, acrossRoom)), displayScale: displayScale)
        let upperWidth = 400 * s, lowerWidth = 320 * s, screenHeight = 240 * s
        let stack = 2 * screenHeight + gap
        let sy = y0 + max(0, (y1 - y0 - stack) / 2)
        let cx = (x0 + x1) / 2
        let upper = padRect(cx - upperWidth / 2, sy, upperWidth, screenHeight)
        let lower = padRect(cx - lowerWidth / 2, sy + screenHeight + gap, lowerWidth, screenHeight)
        let hinge = padRect(cx - upperWidth / 2, upper.bottom, upperWidth, gap)
        let left = padRect(x0, y0, max(0, upper.left - 8 - x0), y1 - y0)
        let right = padRect(upper.right + 8, y0, max(0, x1 - upper.right - 8), y1 - y0)
        let anchor = y0 + (y1 - y0) * wideAnchor
        // The left column: L ZL, the Circle Pad, the cross.
        let lStack = sh.h + 18 * u + z.pad + 22 * u + z.cross
        let lTop = padClamp(anchor - lStack / 2, y0, max(y0, y1 - lStack))
        let lx = left.centerX
        let l = padRect(lx - sh.w - 4, lTop, sh.w, sh.h)
        let zl = padRect(lx + 4, lTop, sh.w, sh.h)
        let pad = padRect(lx - z.pad / 2, l.bottom + 18 * u, z.pad, z.pad)
        let cross = padRect(lx - z.cross / 2, pad.bottom + 22 * u, z.cross, z.cross)
        // The right column: ZR R, A B X Y with the C Stick, SELECT START, then the microphone, HOME and
        // POWER in a row (in the middle of the column) — or, where the column is too narrow for that row
        // (a small window), HOME over the microphone and POWER.
        let rx = right.centerX
        let footGap = 12 * u
        let footWidth = mc.w + footGap + hm.w + footGap + pw.w
        let stacked = footWidth > right.w
        let footHeight = hm.h + (stacked ? 12 * u + mc.h + 2 * micRoom : 0)
        let rStack = sh.h + 18 * u + z.cluster + 20 * u + sm.h + 14 * u + footHeight
        let rTop = padClamp(anchor - rStack / 2, y0, max(y0, y1 - rStack))
        let zr = padRect(rx - sh.w - 4, rTop, sh.w, sh.h)
        let r = padRect(rx + 4, rTop, sh.w, sh.h)
        let abxy = padRect(rx - z.cluster / 2 + 10 * u, r.bottom + 18 * u, z.cluster, z.cluster)
        // In A B X Y's upper left corner, clear of X and Y (as AcrossPlayLayout has it).
        let cStick = padRect(abxy.left + 4 * u, abxy.top - 2 * u, z.stick, z.stick)
        let row = abxy.bottom + 20 * u
        let select = padRect(rx - sm.w - 5, row, sm.w, sm.h)
        let start = padRect(rx + 5, row, sm.w, sm.h)
        let footTop = start.bottom + 14 * u
        let foot = wideFoot(rx: rx, top: footTop, stacked: stacked, gap: footGap, z: z)
        let mic = foot.mic, home = foot.home, power = foot.power
        let columnsFit = left.w >= z.column && right.w >= z.column
        let footInside = mic.left >= right.left && power.right <= x1 && home.left >= right.left && home.right <= x1
        let rowsFit = lStack <= y1 - y0 && rStack <= y1 - y0
        let screensFit = s >= least
        let keysFit = z.key >= 48 - 0.000001
        let fits = columnsFit && footInside && rowsFit && screensFit && keysFit
        return Self(size: size, wide: true, unit: u, key: z.key, upper: upper, lower: lower, hinge: hinge, left: left, right: right,
                    l: l, zl: zl, zr: zr, r: r, pad: pad, cross: cross, abxy: abxy, cStick: cStick, start: start, select: select,
                    home: home, power: power, mic: mic, fits: fits)
    }

    /// The microphone, HOME and POWER under START and SELECT, across: in a row, or HOME over the other two.
    private static func wideFoot(rx: Double, top: Double, stacked: Bool, gap: Double, z: Sizes) -> (mic: CGRect, home: CGRect, power: CGRect) {
        let hm = z.home, pw = z.power, mc = z.mic
        if !stacked {
            let width = mc.w + gap + hm.w + gap + pw.w
            let mic = padRect(rx - width / 2, top + (hm.h - mc.h) / 2, mc.w, mc.h)
            let home = padRect(mic.right + gap, top, hm.w, hm.h)
            let power = padRect(home.right + gap, top + (hm.h - pw.h) / 2, pw.w, pw.h)
            return (mic, home, power)
        }
        let home = padRect(rx - hm.w / 2, top, hm.w, hm.h)
        let pair = mc.w + 2 * gap + pw.w
        let second = home.bottom + gap + micRoom
        let mic = padRect(rx - pair / 2, second, mc.w, mc.h)
        let power = padRect(mic.right + 2 * gap, second + (mc.h - pw.h) / 2, pw.w, pw.h)
        return (mic, home, power)
    }

    private static func placeTall(size: CGSize, z: Sizes, x0: Double, x1: Double, y0: Double, y1: Double,
                                  displayScale: Double, least: Double) -> Self {
        let u = z.unit, gap = between, column = z.column + 16
        let sh = z.shoulder, sm = z.small, hm = z.home, pw = z.power, mc = z.mic
        // The upper screen nearly edge to edge (8 points from the sides, as the phone's), at most
        // 46% of the height, at whole pixels.
        let upperAcross = (x1 - x0 + 8) / 400
        let upperHigh = (y1 - y0) * 0.46 / 240
        let su = PixelSnap.scale(max(0, min(upperAcross, upperHigh)), displayScale: displayScale)
        let upper = padRect((x0 + x1) / 2 - 200 * su, y0, 400 * su, 240 * su)
        let hinge = padRect(upper.left, upper.bottom, 400 * su, gap)
        let ly = hinge.bottom
        // The touch screen between the two columns, over the foot.
        let lowerAcross = (x1 - x0 - 2 * column) / 320
        let lowerHigh = (y1 - ly - hm.h - 24 * u) / 240
        let sl = PixelSnap.scale(max(0, min(lowerAcross, lowerHigh)), displayScale: displayScale)
        let lower = padRect((x0 + x1) / 2 - 160 * sl, ly, 320 * sl, 240 * sl)
        let left = padRect(x0, ly, max(0, lower.left - 8 - x0), y1 - ly)
        let right = padRect(lower.right + 8, ly, max(0, x1 - lower.right - 8), y1 - ly)
        let anchor = ly + (y1 - ly) * tallAnchor
        let lx = left.centerX
        let lStack = sh.h + 16 * u + z.pad + 20 * u + z.cross
        let lTop = padClamp(anchor - lStack / 2, ly, max(ly, y1 - lStack))
        let l = padRect(lx - sh.w - 4, lTop, sh.w, sh.h)
        let zl = padRect(lx + 4, lTop, sh.w, sh.h)
        let pad = padRect(lx - z.pad / 2, l.bottom + 16 * u, z.pad, z.pad)
        let cross = padRect(lx - z.cross / 2, pad.bottom + 20 * u, z.cross, z.cross)
        let rx = right.centerX
        let rStack = sh.h + 16 * u + z.cluster + 18 * u + 2 * sm.h + 6 * u
        let rTop = padClamp(anchor - rStack / 2, ly, max(ly, y1 - rStack))
        let zr = padRect(rx - sh.w - 4, rTop, sh.w, sh.h)
        let r = padRect(rx + 4, rTop, sh.w, sh.h)
        let abxy = padRect(rx - z.cluster / 2, r.bottom + 16 * u, z.cluster, z.cluster)
        let cStick = padRect(abxy.left + 4 * u, abxy.top - 2 * u, z.stick, z.stick)
        let start = padRect(rx - sm.w / 2, abxy.bottom + 18 * u, sm.w, sm.h)
        let select = padRect(rx - sm.w / 2, start.bottom + 6 * u, sm.w, sm.h)
        // The foot: HOME in the middle, the microphone left of it, POWER right.
        let home = padRect((x0 + x1) / 2 - hm.w / 2, y1 - hm.h, hm.w, hm.h)
        let power = padRect(home.right + 14 * u, home.centerY - pw.h / 2, pw.w, pw.h)
        let mic = padRect(home.left - 14 * u - mc.w, home.centerY - mc.h / 2, mc.w, mc.h)
        // (Touched as the views take a touch: SELECT 8 under, the microphone 7 and POWER 5 round.)
        let selectTouch = padRect(select.left, select.top, select.w, select.h + selectRoom)
        let micTouch = padRect(mic.left, mic.top - micRoom, mic.w, mic.h + 2 * micRoom)
        let powerTouch = padRect(power.left, power.top - powerRoom, power.w, power.h + 2 * powerRoom)
        let columnKeys = [l, zl, pad, cross, zr, r, abxy, cStick, start, selectTouch]
        let foot = [micTouch, home, powerTouch]
        let footClear = !columnKeys.contains { key in foot.contains { padOverlaps($0, key) } }
        let columnsFit = left.w >= z.column && right.w >= z.column
        let rowsFit = cross.bottom <= y1 + 0.000001 && select.bottom <= y1 + 0.000001 && footClear
        let screensFit = su >= least && sl >= least && lower.bottom <= home.top - 8
        let keysFit = z.key >= 48 - 0.000001
        let fits = columnsFit && rowsFit && screensFit && keysFit
        return Self(size: size, wide: false, unit: u, key: z.key, upper: upper, lower: lower, hinge: hinge, left: left, right: right,
                    l: l, zl: zl, zr: zr, r: r, pad: pad, cross: cross, abxy: abxy, cStick: cStick, start: start, select: select,
                    home: home, power: power, mic: mic, fits: fits)
    }
}

// MARK: - The other layouts on an iPad: whole pixels

/// What the other layouts draw on an iPad (手柄模式 upright, a controller connected, 沉浸模式, 桌面模式),
/// at whole device pixels where that costs a tenth of the size or less (PixelSnap) — on a phone and on
/// the iPhone Duo they are drawn as before (their callers ask only on an iPad).
enum PadScreens {
    /// Two framed screens one over the other (ControllerModeView.screens), the upper `width` wide with
    /// its rim: the pictures' scale, at whole pixels, and the frames that give them. (A frame of
    /// 0.6 × its width, as the phone's are drawn, would leave the picture 4.8 points short of 5:3.)
    static func stacked(width: Double, displayScale: Double) -> (scale: Double, upper: CGSize, lower: CGSize) {
        let rim = PadPlayLayout.rim
        let s = PixelSnap.scale(max(0, (width - 2 * rim) / 400), displayScale: displayScale)
        return (s, CGSize(width: 400 * s + 2 * rim, height: 240 * s + 2 * rim), CGSize(width: 320 * s + 2 * rim, height: 240 * s + 2 * rim))
    }

    /// The widest `stacked` may be given in `room`: its width the most the upper frame may take, its
    /// height the most the two frames and the 8 points between them may take. (The frames' own
    /// heights, 240 × the scale and the rims, are more than the 0.6 × width a phone's layout allows.)
    static func stackedWidth(room: CGSize) -> Double {
        let rim = PadPlayLayout.rim
        let across = (Double(room.width) - 2 * rim) / 400
        let high = (Double(room.height) - 8 - 4 * rim) / 480
        return 400 * max(0, min(across, high)) + 2 * rim
    }

    /// A bare picture (沉浸模式) in `rect`, `native` points wide at 1×: as large as whole pixels allow,
    /// kept against the edge toward the middle (`edge`: 0 leading, 1 trailing; for top / bottom
    /// the same along y), its other side moving in.
    static func bare(_ rect: CGRect, native: CGSize, alongX: Bool, edge: Double, displayScale: Double) -> CGRect {
        let s = PixelSnap.scale(max(0, Double(rect.width) / Double(native.width)), displayScale: displayScale)
        let w = Double(native.width) * s, h = Double(native.height) * s
        let x = alongX ? Double(rect.minX) + (Double(rect.width) - w) * edge : Double(rect.midX) - w / 2
        let y = alongX ? Double(rect.midY) - h / 2 : Double(rect.minY) + (Double(rect.height) - h) * edge
        return CGRect(x: x, y: y, width: w, height: h)
    }

    /// 桌面模式's whole console (HardwareConsole: 760 points wide as drawn, its upper LCD's picture 500
    /// of them, so 1.25 × the console's scale against the native 400): the widest it may be in `room`
    /// (width; `height` the room for it under the title and over its shoulder keys), its pictures at
    /// whole pixels where that costs a tenth or less.
    static func tabletopWidth(room: CGSize, displayScale: Double) -> Double {
        let design = CGSize(width: 760, height: 912)
        let fit = max(0, min(Double(room.width) / Double(design.width), Double(room.height) / Double(design.height)))
        let picture = PixelSnap.scale(fit * 1.25, displayScale: displayScale)
        return Double(design.width) * picture / 1.25
    }
}

fileprivate extension CGSize {
    var w: Double { Double(width) }
    var h: Double { Double(height) }
}
