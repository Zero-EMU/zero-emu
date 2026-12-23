import SwiftUI
#if os(iOS)
import AVFoundation
import UIKit
#endif

// Round 34 (the next version): how 玻璃's ice tray is drawn (IceTrayOpen, its lid shut: StyledBoxLid). All pale:
// frosted boards, a tray of moulded wells, cubes of clear ice with a thing frozen in each, water not frozen yet. A
// cube has an even bright rim and a few small bubbles, no streak of shine. The light comes from the upper left as
// everywhere in the app. The look (IceTrayLook) gives the wells and cubes their shape (IceCubeShape) and the frost its
// faint colour (IceArt.Palette, handed down as the environment's icePalette); the words and lines keep theirs.
// 白's egg carton lies and works as the ice tray does: under an egg carton (the environment's boxKind) each part here
// draws the carton's own instead (EggArt, EggCartonArt.swift), the palette holding its pulp's colours.

enum IceArt {
    static let ink = Color(shellRGB: 0x1D1D1F)
    /// The small words (at least 4.5 : 1 on the pale blues and greys they lie on).
    static let soft = Color(shellRGB: 0x515A66)
    static let accent = StylePaint.accent
    static let navy = StylePaint.navy

    /// The surfaces' colours in a look's tint: the frost, the tray and its wells, the water, the ice.
    struct Palette: Equatable, Sendable {
        var frostTop: Color
        var frostFoot: Color
        var trayTop: Color
        var trayFoot: Color
        var cell: Color
        var waterTop: Color
        var waterFoot: Color
        var iceTint: Color
        /// The tint itself (the egg carton's pulp is mixed from it: EggArt.Pulp).
        var tint = IceTrayLook.Tint.clear
        init(_ tint: IceTrayLook.Tint) {
            switch tint {
            case .clear: self.init(0xF5F8FB, 0xE8EDF2, 0xEEF2F6, 0xE2E8EE, 0xE1E8EF, 0xD5E7F4, 0xC3D9EC, 0xD9EBF6)
            case .blue: self.init(0xF1F6FC, 0xE0EAF5, 0xE8F0F9, 0xD9E5F2, 0xD8E4F1, 0xCBE1F5, 0xB7D2EE, 0xCFE3F6)
            case .mint: self.init(0xF2F9F6, 0xE1F0EA, 0xE8F4EF, 0xD9EBE3, 0xD9EAE3, 0xCDE9E0, 0xB7DDD1, 0xD2EEE4)
            case .pink: self.init(0xFBF5F7, 0xF2E6EB, 0xF6EDF1, 0xEDDFE6, 0xECDFE5, 0xF0D8E2, 0xE6C6D4, 0xF3DDE6)
            case .grey: self.init(0xF5F6F7, 0xE6E8EA, 0xEEF0F2, 0xE0E3E6, 0xE0E3E6, 0xD7DDE2, 0xC5CDD4, 0xDDE2E6)
            }
            self.tint = tint
        }
        private init(_ frostTop: UInt32, _ frostFoot: UInt32, _ trayTop: UInt32, _ trayFoot: UInt32, _ cell: UInt32,
                     _ waterTop: UInt32, _ waterFoot: UInt32, _ iceTint: UInt32) {
            self.frostTop = Color(shellRGB: frostTop)
            self.frostFoot = Color(shellRGB: frostFoot)
            self.trayTop = Color(shellRGB: trayTop)
            self.trayFoot = Color(shellRGB: trayFoot)
            self.cell = Color(shellRGB: cell)
            self.waterTop = Color(shellRGB: waterTop)
            self.waterFoot = Color(shellRGB: waterFoot)
            self.iceTint = Color(shellRGB: iceTint)
        }
        static let clear = Palette(.clear)
        /// The look's tint in a box of that kind: the ice tray's, or the egg carton's pulp. The carton's own parts mix
        /// their colours from the tint (EggArt.Pulp); what is kept here of it is the pulp lit and in its own colour
        /// (top and foot), a cup's floor, and, where the water's deeper tone is, the tone of the tint's dot among the
        /// looks.
        init(_ tint: IceTrayLook.Tint, in box: BoxKind) {
            guard box == .eggCarton else { self.init(tint); return }
            switch tint {
            case .clear: self.init(0xF7F5EE, 0xEDEAE1, 0xF7F5EE, 0xEDEAE1, 0xE3DFD4, 0xF7F5EE, 0xCFC9BB, 0xF7F5EE)
            case .blue: self.init(0xE2EAEE, 0xCFDAE0, 0xE2EAEE, 0xCFDAE0, 0xC2CFD7, 0xE2EAEE, 0xA9BAC5, 0xE2EAEE)
            case .mint: self.init(0xE6EEE1, 0xD3DECD, 0xE6EEE1, 0xD3DECD, 0xC6D3BF, 0xE6EEE1, 0xAEC0A5, 0xE6EEE1)
            case .pink: self.init(0xF3E4E0, 0xE6D2CE, 0xF3E4E0, 0xE6D2CE, 0xDBC4BF, 0xF3E4E0, 0xC9AEA8, 0xF3E4E0)
            case .grey: self.init(0xE8E3D9, 0xD8D3C8, 0xE8E3D9, 0xD8D3C8, 0xCCC6BA, 0xE8E3D9, 0xB8B1A3, 0xE8E3D9)
            }
            self.tint = tint
        }
    }

    /// The display's ground behind the tray.
    struct Ground: View {
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton {
                EggArt.Ground()
            } else {
                LinearGradient(colors: [StylePaint.glassGround, StylePaint.glassGroundDeep], startPoint: .top, endPoint: .bottom)
            }
        }
    }

    /// A frosted board (the lid, its inside or its outside): pale, a little deeper toward its foot, a lit edge along
    /// its upper left, a hairline round it and a soft shadow under it.
    struct Board<S: InsettableShape>: View {
        var shape: S
        var lift = 1.0
        @Environment(\.icePalette) private var palette
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { EggArt.Board(shape: shape, lift: lift) } else { ice }
        }
        @ViewBuilder private var ice: some View {
            ZStack {
                if lift > 0 { OuterShadow(shape: shape, color: navy.opacity(0.10), radius: 12 * lift, y: 6 * lift) }
                shape.fill(LinearGradient(colors: [palette.frostTop, palette.frostFoot], startPoint: .topLeading, endPoint: .bottomTrailing))
                shape.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.95), location: 0), .init(color: .white.opacity(0), location: 0.5)],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1.5)
                shape.strokeBorder(navy.opacity(0.10), lineWidth: 0.5)
            }
        }
    }

    /// A shallow place pressed into a board (the postcards' slot, the photos' tray): its far wall in shade.
    struct Hollow<S: InsettableShape>: View {
        var shape: S
        var depth = 1.0
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { EggArt.Hollow(shape: shape) } else { ice }
        }
        @ViewBuilder private var ice: some View {
            ZStack {
                shape.fill(navy.opacity(0.045))
                shape.strokeBorder(navy.opacity(0.13 * depth), lineWidth: 3)
                    .blur(radius: 2.5)
                    .offset(x: 1.5, y: 2)
                    .mask { shape }
                shape.strokeBorder(Color.white.opacity(0.85), lineWidth: 1)
                    .offset(x: 0.6, y: 0.8)
                    .mask { shape }
                shape.strokeBorder(navy.opacity(0.08), lineWidth: 0.5)
            }
        }
    }

    /// The tray: a moulded board a little deeper in tone than the lid.
    struct Tray<S: InsettableShape>: View {
        var shape: S
        @Environment(\.icePalette) private var palette
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { EggArt.Tray(shape: shape) } else { ice }
        }
        @ViewBuilder private var ice: some View {
            ZStack {
                OuterShadow(shape: shape, color: navy.opacity(0.12), radius: 10, y: 5)
                shape.fill(LinearGradient(colors: [palette.trayTop, palette.trayFoot], startPoint: .top, endPoint: .bottom))
                shape.strokeBorder(Color.white.opacity(0.9), lineWidth: 1.2)
                shape.strokeBorder(navy.opacity(0.10), lineWidth: 0.5)
            }
        }
    }
    /// One of the two trays stacked under it, seen at its foot.
    struct TrayEdge<S: InsettableShape>: View {
        var shape: S
        @Environment(\.icePalette) private var palette
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { EggArt.TrayEdge(shape: shape) } else { ice }
        }
        @ViewBuilder private var ice: some View {
            ZStack {
                shape.fill(palette.trayFoot)
                shape.strokeBorder(navy.opacity(0.12), lineWidth: 0.5)
            }
        }
    }

    /// A well of the tray: moulded into it, its far wall in shade, its near rim lit. `place`: which of the tray's
    /// wells it is (the egg carton's cups are each a little out of true in their own way).
    struct Cell<S: InsettableShape>: View {
        var shape: S
        var place = 0
        @Environment(\.icePalette) private var palette
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { EggArt.Cup(shape: shape, place: place) } else { ice }
        }
        @ViewBuilder private var ice: some View {
            ZStack {
                shape.fill(palette.cell)
                shape.strokeBorder(navy.opacity(0.16), lineWidth: 5)
                    .blur(radius: 4)
                    .offset(x: 2, y: 3)
                    .mask { shape }
                shape.strokeBorder(Color.white.opacity(0.9), lineWidth: 1.2)
                    .offset(x: -0.6, y: -0.8)
                    .mask { shape }
                shape.strokeBorder(navy.opacity(0.07), lineWidth: 0.5)
            }
        }
    }

    /// Water in a well, not frozen yet: a pale blue, two small waves on it.
    struct Water<S: InsettableShape>: View {
        var shape: S
        @Environment(\.icePalette) private var palette
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { Color.clear } else { ice }
        }
        @ViewBuilder private var ice: some View {
            GeometryReader { proxy in
                let w = Double(proxy.size.width), h = Double(proxy.size.height)
                ZStack {
                    shape.fill(LinearGradient(colors: [palette.waterTop, palette.waterFoot], startPoint: .top, endPoint: .bottom))
                    shape.strokeBorder(Color.white.opacity(0.7), lineWidth: 1)
                    Path { p in
                        p.move(to: CGPoint(x: w * 0.18, y: h * 0.22)); p.addQuadCurve(to: CGPoint(x: w * 0.52, y: h * 0.22), control: CGPoint(x: w * 0.35, y: h * 0.15))
                        p.move(to: CGPoint(x: w * 0.42, y: h * 0.30)); p.addQuadCurve(to: CGPoint(x: w * 0.80, y: h * 0.30), control: CGPoint(x: w * 0.61, y: h * 0.23))
                    }
                    .stroke(Color.white.opacity(0.75), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                }
            }
        }
    }

    /// A cube of ice with something frozen in it: clear and a little blue, an even bright rim, a few bubbles, the
    /// frost a little thicker toward its foot; its shadow on the well's floor (or on the lid: `lift`, picked up, it
    /// falls farther and softer).
    struct Cube<S: InsettableShape, Content: View>: View {
        var shape: S
        var size: Double
        var lift: Double
        var content: Content
        @Environment(\.icePalette) private var palette
        init(shape: S, size: Double, lift: Double = 1, @ViewBuilder content: () -> Content) {
            self.shape = shape; self.size = size; self.lift = lift; self.content = content()
        }
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { content } else { ice }
        }
        @ViewBuilder private var ice: some View {
            ZStack {
                shape.fill(navy.opacity(0.10)).blur(radius: size * 0.05 * lift).offset(x: size * 0.04 * lift, y: size * 0.06 * lift)
                ZStack {
                    shape.fill(LinearGradient(colors: [Color.white.opacity(0.92), palette.iceTint.opacity(0.95)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    content
                        .opacity(0.94)
                        .blur(radius: 0.25)
                    shape.fill(LinearGradient(stops: [.init(color: .white.opacity(0.0), location: 0.45), .init(color: .white.opacity(0.42), location: 1)],
                                              startPoint: .top, endPoint: .bottom))
                    ZStack {
                        ForEach(0..<3, id: \.self) { i in
                            let at = Self.bubbles[i]
                            Circle().stroke(Color.white.opacity(0.9), lineWidth: 0.6)
                                .frame(width: size * at.r * 2, height: size * at.r * 2)
                                .position(x: size * at.x, y: size * at.y)
                        }
                    }
                    .frame(width: size, height: size)
                }
                .clipShape(shape)
                shape.strokeBorder(Color.white.opacity(0.95), lineWidth: max(1.2, size * 0.035))
                shape.strokeBorder(navy.opacity(0.10), lineWidth: 0.5)
            }
        }
        /// The bubbles: where they are in the cube (parts of its side) and how big.
        private static var bubbles: [(x: Double, y: Double, r: Double)] { [(0.70, 0.24, 0.035), (0.78, 0.33, 0.022), (0.24, 0.76, 0.028)] }
    }

    /// Where a cube was: the print it left in the well's frost.
    struct Print<S: InsettableShape>: View {
        var shape: S
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { EggArt.Print(shape: shape) } else { ice }
        }
        @ViewBuilder private var ice: some View {
            ZStack {
                shape.fill(navy.opacity(0.03))
                shape.strokeBorder(Color.white.opacity(0.9), lineWidth: 1.2).offset(x: 0.7, y: 0.9)
                shape.strokeBorder(navy.opacity(0.14), lineWidth: 0.8)
            }
        }
    }

    /// The small round mark of something new.
    struct NewMark: View {
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { EggArt.NewMark() } else { ice }
        }
        @ViewBuilder private var ice: some View {
            Text("新")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(accent)
                .frame(width: 24, height: 24)
                .background(Circle().fill(Color.white).shadow(color: navy.opacity(0.18), radius: 3, x: 0, y: 1.5))
                .overlay(Circle().strokeBorder(navy.opacity(0.10), lineWidth: 0.5))
                .accessibilityHidden(true)
        }
    }

    /// Where the keys' cursor is: a soft light over it (only when a key put it there).
    struct CursorGlow<S: Shape>: View {
        var shape: S
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { EggArt.CursorRing(shape: shape) } else { ice }
        }
        @ViewBuilder private var ice: some View {
            shape.fill(accent.opacity(0.14))
                .overlay(shape.stroke(accent.opacity(0.55), lineWidth: 1.5))
                .phaseAnimator([1.0, 0.55]) { view, phase in view.opacity(phase) } animation: { _ in .easeInOut(duration: 0.8) }
                .allowsHitTesting(false)
        }
    }

    /// A key's face in the box's look: the ice tray's glass, the egg carton's white key (白's own).
    struct KeyFace<S: Shape>: View {
        var shape: S
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { WhiteKeyFace(shape: shape, lift: 0.5) } else { GlassFace(shape: shape) }
        }
    }

    /// The timetable: a small white card, its grid in fine lines, what is written in it in the handwriting.
    struct TimetableCard: View {
        var cells: [String]
        var s: Double
        var hand: (Double) -> Font
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { EggArt.TimetableCard(cells: cells, s: s, hand: hand) } else { ice }
        }
        @ViewBuilder private var ice: some View {
            GeometryReader { proxy in
                let w = Double(proxy.size.width), h = Double(proxy.size.height)
                let pad = 8 * s, titleH = 24 * s, headH = 17 * s
                let gridW = w - 2 * pad, gridTop = titleH + 4 * s
                let rowH = (h - gridTop - headH - pad) / Double(PencilTimetable.lessons)
                let colW = gridW / Double(PencilTimetable.days)
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 10 * s, style: .continuous).fill(Color.white)
                        .shadow(color: navy.opacity(0.10), radius: 4 * s, x: 0, y: 2 * s)
                    Text("课程表").font(.system(size: max(13, 14 * s), weight: .bold)).foregroundStyle(ink)
                        .frame(width: w, height: titleH).offset(y: 4 * s)
                    Path { p in
                        for i in 0...PencilTimetable.days {
                            let x = pad + colW * Double(i)
                            p.move(to: CGPoint(x: x, y: gridTop)); p.addLine(to: CGPoint(x: x, y: h - pad))
                        }
                        for j in 0...(PencilTimetable.lessons + 1) {
                            let y = j == 0 ? gridTop : gridTop + headH + rowH * Double(j - 1)
                            p.move(to: CGPoint(x: pad, y: y)); p.addLine(to: CGPoint(x: w - pad, y: y))
                        }
                    }
                    .stroke(navy.opacity(0.16), lineWidth: 0.6)
                    ForEach(0..<PencilTimetable.days, id: \.self) { day in
                        Text(verbatim: PencilTimetable.dayNames[day]).font(.system(size: max(11, 11 * s), weight: .medium)).foregroundStyle(soft)
                            .frame(width: colW, height: headH)
                            .position(x: pad + colW * (Double(day) + 0.5), y: gridTop + headH / 2)
                    }
                    ForEach(0..<PencilTimetable.count, id: \.self) { index in
                        if index < cells.count, !cells[index].isEmpty {
                            let day = index % PencilTimetable.days, lesson = index / PencilTimetable.days
                            Text(verbatim: cells[index]).font(hand(max(11, 11.5 * s))).foregroundStyle(ink.opacity(0.85))
                                .lineLimit(1).minimumScaleFactor(0.6)
                                .frame(width: colW - 2, height: rowH)
                                .position(x: pad + colW * (Double(day) + 0.5), y: gridTop + headH + rowH * (Double(lesson) + 0.5))
                        }
                    }
                }
            }
        }
    }

    /// A thin sheet of ice with a photo or a note frozen in it.
    struct Sheet<Content: View>: View {
        var s: Double
        var content: Content
        @Environment(\.icePalette) private var palette
        init(s: Double, @ViewBuilder content: () -> Content) { self.s = s; self.content = content() }
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { EggArt.Sheet(s: s) { content } } else { ice }
        }
        @ViewBuilder private var ice: some View {
            let shape = RoundedRectangle(cornerRadius: 9 * s, style: .continuous)
            ZStack {
                shape.fill(navy.opacity(0.08)).blur(radius: 3 * s).offset(x: 1.5 * s, y: 2.5 * s)
                shape.fill(LinearGradient(colors: [Color.white.opacity(0.95), palette.iceTint.opacity(0.9)], startPoint: .topLeading, endPoint: .bottomTrailing))
                content.padding(6 * s).opacity(0.96)
                shape.fill(LinearGradient(stops: [.init(color: .white.opacity(0), location: 0.5), .init(color: .white.opacity(0.3), location: 1)], startPoint: .top, endPoint: .bottom))
                shape.strokeBorder(Color.white.opacity(0.95), lineWidth: 1.4)
                shape.strokeBorder(navy.opacity(0.10), lineWidth: 0.5)
            }
        }
    }

    /// The lid shut, its outside: the frosted board over the whole of it and, faint under the frost, the cubes of the
    /// tray beneath as soft patches of colour in their two rows (no more than a hint: the board is to be read, not
    /// them). 12-16: over it all, frost grown in from its edges (FrostArt). `front`: where an egg carton's lid ends at
    /// its foot (EggArt.LidOutside); the ice tray's lid has none.
    struct LidOutside: View {
        var corner: Double
        var front: LidFront? = nil
        @Environment(\.boxKind) private var box
        @Environment(\.icePalette) private var palette
        var body: some View {
            if box == .eggCarton { EggArt.LidOutside(corner: corner, front: front) } else { ice }
        }
        @ViewBuilder private var ice: some View {
            GeometryReader { proxy in
                let w = Double(proxy.size.width), h = Double(proxy.size.height)
                let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
                ZStack {
                    Board(shape: shape, lift: 0)
                    ZStack {
                        ForEach(0..<8, id: \.self) { index in
                            let column = Double(index % 2), row = Double(index / 2)
                            Circle().fill(Self.patches[index])
                                .frame(width: w * 0.2, height: w * 0.2)
                                .position(x: w * (0.3 + 0.4 * column), y: h * (0.16 + 0.22 * row))
                        }
                    }
                    .blur(radius: max(8, w * 0.05))
                    .opacity(0.2)
                    .clipShape(shape)
                    shape.fill(LinearGradient(stops: [.init(color: .white.opacity(0.5), location: 0), .init(color: .white.opacity(0), location: 0.35)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing))
                    // (12-16) frost grown in from the edges, over everything on the board; drawn once (FrostArt)
                    FrostArt(tint: palette.tint)
                        .equatable()
                        .clipShape(shape)
                }
                .frame(width: w, height: h)
            }
        }
        /// What the cubes under the lid look like through the frost: the colours of a tray of keepsakes.
        private static let patches: [Color] = [Color(shellRGB: 0xF2C14E), Color(shellRGB: 0xE8838F), Color(shellRGB: 0x7DBE8A), Color(shellRGB: 0x6FA8DC),
                                               Color(shellRGB: 0xC9A27A), Color(shellRGB: 0xF2C14E), Color(shellRGB: 0x9C8ADE), Color(shellRGB: 0xE8838F)]
    }

    /// (12-16) Where an egg carton's shut lid ends at its foot (EggArt.LidOutside; StyledBoxLid works it out from where
    /// the keys lie): its front edge across the canvas at `y`, the box's own front under it; a notch for a thumb cut
    /// into the edge, its middle at `notch` along it, `radius` round.
    struct LidFront: Equatable, Sendable {
        var y: Double
        var notch: Double
        var radius: Double
        /// The notch's radius on a display 390 points wide: about a thumb's width across.
        static let thumb = 24.7
    }

    /// (12-16) Frost on the ice tray's shut lid, grown in from its edges: a thin ragged band along all four, thick in
    /// four places (high on the left edge; on the right a little over the middle and low down; the foot's left part,
    /// rising over the keys there), a cool shade where it thins out, a fine grain in it, white needles of ice where it
    /// lies thick and small stars of them in the corners; a little of the look's tint in it. Drawn once for a size and
    /// a tint (equatable: what moves on the lid does not draw it again).
    struct FrostArt: View, Equatable {
        var tint: IceTrayLook.Tint
        var body: some View {
            Canvas { context, size in IceArt.frost(context, size: size, tint: tint) }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// A place where the frost lies thick: its middle (on an edge), how far it reaches across and down, and where the
    /// waves round its outline start (FrostPatch.waves of them, each FrostPatch.depths deep).
    private struct FrostPatch {
        var x: Double
        var y: Double
        var rx: Double
        var ry: Double
        var phases: [Double]
        static let waves: [Double] = [2, 3, 5, 8, 13, 21, 34]
        static let depths: [Double] = [1, 0.75, 0.45, 0.22, 0.12, 0.08, 0.05]
        /// How far out its outline is at angle `a` (1: the ellipse itself), for an outline `rag` uneven.
        func reach(_ a: Double, rag: Double) -> Double {
            var r = 1.0
            for i in 0..<min(phases.count, Self.waves.count) {
                r += rag * Self.depths[i] * sin(Self.waves[i] * a + phases[i])
            }
            return r
        }
        /// Its outline, `grow` times its size.
        func outline(_ grow: Double, rag: Double) -> Path {
            var path = Path()
            let count = 160
            for i in 0..<count {
                let a = Double(i) / Double(count) * 2 * Double.pi
                let r = grow * reach(a, rag: rag)
                let point = CGPoint(x: x + rx * r * cos(a), y: y + ry * r * sin(a))
                if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            path.closeSubpath()
            return path
        }
        /// How thick it lies at a point: 1 inside its inner outline, nothing past its outer one.
        func amount(_ px: Double, _ py: Double) -> Double {
            let dx = (px - x) / rx, dy = (py - y) / ry
            guard abs(dx) < 1.7, abs(dy) < 1.7 else { return 0 }
            let rho = (dx * dx + dy * dy).squareRoot() / reach(atan2(dy, dx), rag: 0.18)
            return min(1, max(0, (1.15 - rho) / 0.45))
        }
    }

    /// The frost's shades in a tint: where it lies thick, the shade where it thins out, its darker grains.
    private static func frostTones(_ tint: IceTrayLook.Tint) -> (body: Color, edge: Color, fleck: Color) {
        switch tint {
        case .clear: return (Color(shellRGB: 0xDFEAF6), Color(shellRGB: 0x8FAED0), Color(shellRGB: 0x8CA8C8))
        case .blue: return (Color(shellRGB: 0xD8E5F6), Color(shellRGB: 0x86A5CE), Color(shellRGB: 0x84A1C6))
        case .mint: return (Color(shellRGB: 0xDAEDE7), Color(shellRGB: 0x86B3A6), Color(shellRGB: 0x80A89C))
        case .pink: return (Color(shellRGB: 0xF0E2E9), Color(shellRGB: 0xC29AAC), Color(shellRGB: 0xB8909F))
        case .grey: return (Color(shellRGB: 0xE0E5EA), Color(shellRGB: 0x96A3AF), Color(shellRGB: 0x8E9AA6))
        }
    }

    /// The inside line of the frost's band on a lid w x h: `near` to `far` in from its edges, going out and in slowly
    /// along them and a little at random (the same each time for a seed).
    private static func frostEdge(w: Double, h: Double, near: Double, far: Double, seed: UInt64) -> Path {
        var g = SeededRandom(seed: seed)
        var phases: [Double] = []
        for _ in 0..<4 { phases.append(g.next() * 2 * Double.pi) }
        let around = 2 * (w + h)
        let count = max(40, Int(around / 4))
        var points: [CGPoint] = []
        points.reserveCapacity(count)
        for i in 0..<count {
            let t = Double(i) / Double(count) * around
            let a = t / around * 2 * Double.pi
            var k = 0.5 + 0.22 * sin(a * 6 + phases[0]) + 0.16 * sin(a * 15 + phases[1])
            k += 0.10 * sin(a * 37 + phases[2]) + 0.07 * sin(a * 81 + phases[3])
            k = min(1, max(0, k + (g.next() - 0.5) * 0.2))
            let d = near + (far - near) * k
            if t < w {
                points.append(CGPoint(x: t, y: d))
            } else if t < w + h {
                points.append(CGPoint(x: w - d, y: t - w))
            } else if t < 2 * w + h {
                points.append(CGPoint(x: w - (t - w - h), y: h - d))
            } else {
                points.append(CGPoint(x: d, y: h - (t - 2 * w - h)))
            }
        }
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        return path
    }

    /// The frost over a lid of `size` (FrostArt): the same each time for a size and a tint.
    static func frost(_ context: GraphicsContext, size: CGSize, tint: IceTrayLook.Tint) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 60, h > 60 else { return }
        let s = min(w, h) / 390
        let tones = frostTones(tint)
        var g = SeededRandom(seed: EggArt.seed(size, 23))
        // where it lies thick: on which edge (0 the left, 1 the right, 2 the foot), where along it, how far along it
        // and how far in (in points on a display 390 wide)
        let places: [(edge: Int, at: Double, along: Double, inward: Double)] = [(0, 0.118, 130, 52), (1, 0.387, 104, 44), (2, 0.21, 124, 112), (1, 0.77, 72, 54)]
        var patches: [FrostPatch] = []
        for place in places {
            var phases: [Double] = []
            for _ in FrostPatch.waves { phases.append(g.next() * 2 * Double.pi) }
            let along = place.along * s, inward = place.inward * s
            switch place.edge {
            case 0: patches.append(FrostPatch(x: 0, y: place.at * h, rx: inward, ry: along, phases: phases))
            case 1: patches.append(FrostPatch(x: w, y: place.at * h, rx: inward, ry: along, phases: phases))
            default: patches.append(FrostPatch(x: place.at * w, y: h, rx: along, ry: inward, phases: phases))
            }
        }
        // the band along the edges: two ragged inside lines, each drawn a few times a little farther in (a soft edge)
        let bands: [(near: Double, far: Double, alpha: Double)] = [(3, 12, 0.34), (8, 24, 0.16)]
        for (index, band) in bands.enumerated() {
            let seed = EggArt.seed(size, 29 + UInt64(index))
            for step in 0..<4 {
                let grow = 0.82 + 0.12 * Double(step)
                var ring = Path(CGRect(x: -4, y: -4, width: w + 8, height: h + 8))
                ring.addPath(frostEdge(w: w, h: h, near: band.near * s * grow, far: band.far * s * grow, seed: seed))
                context.fill(ring, with: .color(tones.body.opacity(band.alpha / 4)), style: FillStyle(eoFill: true))
            }
        }
        // the thick places: three outlines each, more uneven inward, each drawn four times a little larger and smaller
        // (a soft edge); where it thins out, a cool shade
        let layers: [(grow: Double, alpha: Double, rag: Double)] = [(1.15, 0.34, 0.14), (0.95, 0.40, 0.18), (0.70, 0.40, 0.22)]
        for patch in patches {
            for layer in layers {
                for step in 0..<4 {
                    let grow = layer.grow * (1 + 0.06 * (Double(step) - 1.5))
                    context.fill(patch.outline(grow, rag: layer.rag), with: .color(tones.body.opacity(layer.alpha / 4)))
                }
            }
            let thins = patch.outline(0.95, rag: 0.18)
            for (width, alpha) in [(10.0, 0.035), (6.0, 0.04), (3.0, 0.05)] {
                context.stroke(thins, with: .color(tones.edge.opacity(alpha)), lineWidth: width * s)
            }
        }
        func amount(_ x: Double, _ y: Double) -> Double {
            let fromEdge = min(min(x, w - x), min(y, h - y))
            var most = min(1, max(0, (18 * s - fromEdge) / (14 * s))) * 0.6
            for patch in patches { most = max(most, patch.amount(x, y)) }
            return most
        }
        // a fine grain where it lies, the thicker the more of it
        var pale = Path(), paler = Path(), flecks = Path()
        let tries = min(70000, Int(w * h * 0.09))
        for _ in 0..<tries {
            let x = g.next() * w, y = g.next() * h, take = g.next(), which = g.next(), big = g.next()
            guard take < amount(x, y) * 1.5 else { continue }
            if which < 0.62 {
                let r = 0.25 + big * 0.3
                let dot = CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)
                if big < 0.5 { pale.addEllipse(in: dot) } else { paler.addEllipse(in: dot) }
            } else {
                let r = 0.22 + big * 0.25
                flecks.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
            }
        }
        context.fill(flecks, with: .color(tones.fleck.opacity(0.2)))
        context.fill(pale, with: .color(Color.white.opacity(0.5)))
        context.fill(paler, with: .color(Color.white.opacity(0.78)))
        // needles of ice where it lies thick, some branching, and small stars of them in the corners: white, each with
        // a cool hair of shade beside it (to be seen on the pale board)
        var needles = Path(), shades = Path()
        func needle(_ a: CGPoint, _ b: CGPoint) {
            needles.move(to: a)
            needles.addLine(to: b)
            shades.move(to: CGPoint(x: a.x + 0.45, y: a.y + 0.6))
            shades.addLine(to: CGPoint(x: b.x + 0.45, y: b.y + 0.6))
        }
        var drawn = 0, tried = 0
        while drawn < 150 && tried < 900 {
            tried += 1
            let x = g.next() * w, y = g.next() * h, length = (2.2 + g.next() * 3.6) * s
            let turn = g.next() * Double.pi, branch = g.next(), way = g.next()
            guard patches.contains(where: { $0.amount(x, y) >= 0.55 }) else { continue }
            drawn += 1
            needle(CGPoint(x: x - length * cos(turn), y: y - length * sin(turn)), CGPoint(x: x + length * cos(turn), y: y + length * sin(turn)))
            if branch < 0.6 {
                let other = turn + (way < 0.5 ? 1.05 : -1.05)
                needle(CGPoint(x: x, y: y), CGPoint(x: x + 0.6 * length * cos(other), y: y + 0.6 * length * sin(other)))
            }
            if branch < 0.25 {
                let other = turn + (way < 0.5 ? -1.05 : 1.05)
                let at = CGPoint(x: x + 0.45 * length * cos(turn), y: y + 0.45 * length * sin(turn))
                needle(at, CGPoint(x: Double(at.x) + 0.45 * length * cos(other), y: Double(at.y) + 0.45 * length * sin(other)))
            }
        }
        var stars = Path(), starShades = Path()
        let corners = [CGPoint(x: 24 * s, y: 38 * s), CGPoint(x: w - 24 * s, y: 38 * s), CGPoint(x: 24 * s, y: h - 38 * s), CGPoint(x: w - 24 * s, y: h - 38 * s)]
        for corner in corners {
            for _ in 0..<8 {
                let x = Double(corner.x) + (g.next() - 0.5) * 34 * s, y = Double(corner.y) + (g.next() - 0.5) * 34 * s
                let r = (3 + g.next() * 5) * s, turn = g.next() * 0.5
                for k in 0..<3 {
                    let a = turn + Double(k) * Double.pi / 3
                    let p = CGPoint(x: x - r * cos(a), y: y - r * sin(a)), q = CGPoint(x: x + r * cos(a), y: y + r * sin(a))
                    stars.move(to: p)
                    stars.addLine(to: q)
                    starShades.move(to: CGPoint(x: p.x + 0.45, y: p.y + 0.6))
                    starShades.addLine(to: CGPoint(x: q.x + 0.45, y: q.y + 0.6))
                }
            }
        }
        context.stroke(shades, with: .color(tones.edge.opacity(0.3)), style: StrokeStyle(lineWidth: 0.8, lineCap: .round))
        context.stroke(starShades, with: .color(tones.edge.opacity(0.3)), style: StrokeStyle(lineWidth: 0.9, lineCap: .round))
        context.stroke(needles, with: .color(Color.white.opacity(0.92)), style: StrokeStyle(lineWidth: 0.75, lineCap: .round))
        context.stroke(stars, with: .color(Color.white.opacity(0.9)), style: StrokeStyle(lineWidth: 0.95, lineCap: .round))
    }

    /// A photo, a note or a postcard frozen onto the lid: its shadow on the frost, under a thin glaze of ice (a sheen
    /// toward its foot, a bright rim). `s`: its picture's points to the display's; `lift`, picked up, its shadow
    /// falls farther and softer.
    struct Glaze<Content: View>: View {
        var width: Double
        var height: Double
        var s: Double
        var lift: Double
        var content: Content
        init(width: Double, height: Double, s: Double, lift: Double = 1, @ViewBuilder content: () -> Content) {
            self.width = width; self.height = height; self.s = s; self.lift = lift; self.content = content()
        }
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { EggArt.Laid(width: width, height: height, s: s, lift: lift) { content } } else { ice }
        }
        @ViewBuilder private var ice: some View {
            let shape = RoundedRectangle(cornerRadius: max(3, 5 * s), style: .continuous)
            ZStack {
                shape.fill(navy.opacity(0.11)).blur(radius: 4 * s * lift).offset(x: 2 * s * lift, y: 3 * s * lift)
                content
                shape.fill(LinearGradient(stops: [.init(color: .white.opacity(0), location: 0.45), .init(color: .white.opacity(0.26), location: 1)],
                                          startPoint: .top, endPoint: .bottom))
                shape.strokeBorder(Color.white.opacity(0.9), lineWidth: max(1.2, 2.6 * s))
                shape.strokeBorder(navy.opacity(0.10), lineWidth: 0.5)
            }
            .frame(width: width, height: height)
        }
    }

    /// One of the lid's pieces frozen onto its outside (StyledBoxLid; and seen through the lid's inside from the open
    /// tray): one of the box's things in its own cube of ice, of the look's shape; a photo, a note or a postcard under
    /// a glaze; a tool or shavings as they lie on any lid. `u`: the lid's points (466 wide) to the display's; `lift`,
    /// picked up; `squeeze`, a postcard half way over; `played`, one of the old everyday things touched (PencilPlay).
    struct FrozenPiece: View {
        var piece: PencilPiece
        var u: Double
        var scale: Double
        var look: IceTrayLook
        var lift = 1.0
        var played: Date? = nil
        var squeeze = 1.0
        @Environment(\.boxKind) private var box
        var body: some View {
            if box == .eggCarton { egg } else { ice }
        }
        /// On the egg carton's lid nothing is frozen: a thing lies on the pulp with its own shadow (as it lies on any
        /// lid), a photo, a note or a postcard with a soft one (EggArt.Laid).
        @ViewBuilder private var egg: some View {
            let art = piece.art(in: .eggCarton)
            let w = Double(art.size.width) * u * scale, h = Double(art.size.height) * u * scale
            switch piece.kind {
            case .photo, .note, .postcard:
                EggArt.Laid(width: w, height: h, s: u * scale, lift: lift) {
                    PencilPieceView(piece: piece, u: u, scale: scale, layer: .face, magnets: false)
                }
                .scaleEffect(x: squeeze, y: 1)
            case .thing, .tool, .shaving:
                ZStack {
                    PencilPieceView(piece: piece, u: u, scale: scale, layer: .shadow)
                        .offset(x: Double(art.shadow.width) * u * scale * lift, y: Double(art.shadow.height) * u * scale * lift)
                        .opacity(0.7)
                    // (12-16) seated on the pulp: a tight shadow where it meets it, beside the one it casts (lifted, it
                    // all but goes)
                    PencilPieceView(piece: piece, u: u, scale: scale, layer: .face, played: played)
                        .compositingGroup()
                        .shadow(color: EggArt.shadow.opacity(lift > 1 ? 0.12 : 0.50), radius: 2.0 * u * scale * lift,
                                x: 2.2 * u * scale * lift, y: 3.8 * u * scale * lift)
                }
            }
        }
        @ViewBuilder private var ice: some View {
            let art = piece.art(in: .iceTray)
            let w = Double(art.size.width) * u * scale, h = Double(art.size.height) * u * scale
            switch piece.kind {
            case .thing:
                let side = max(w, h) * Self.room(look.shape)
                Cube(shape: IceCubeShape(look.shape), size: side, lift: lift) {
                    PencilPieceView(piece: piece, u: u, scale: scale, layer: .face, played: played)
                        .environment(\.boxKind, .iceTray)
                }
                .frame(width: side, height: side)
            case .photo, .note, .postcard:
                Glaze(width: w, height: h, s: u * scale, lift: lift) {
                    PencilPieceView(piece: piece, u: u, scale: scale, layer: .face, magnets: false)
                }
                .scaleEffect(x: squeeze, y: 1)
            case .tool, .shaving:
                ZStack {
                    PencilPieceView(piece: piece, u: u, scale: scale, layer: .shadow)
                        .offset(x: Double(art.shadow.width) * u * scale * lift, y: Double(art.shadow.height) * u * scale * lift)
                        .opacity(0.6)
                    PencilPieceView(piece: piece, u: u, scale: scale, layer: .face)
                }
            }
        }
        /// How much bigger than the thing its cube is (a round or six-sided cube needs more room round a long thing).
        static func room(_ shape: IceTrayLook.Shape) -> Double {
            switch shape {
            case .square: return 1.14
            case .round: return 1.28
            case .hexagon: return 1.26
            }
        }
    }

    /// A look, small (the lid's looks beside it, IceLidLooks): a tray of two rows of four wells of its shape in its
    /// tint, a cube of ice in some of them.
    struct TrayThumb: View {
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
                        let x = pad + column * (cw + gap) + cw / 2, y = pad + row * (ch + gap) + ch / 2
                        ZStack {
                            Cell(shape: IceCubeShape(look.shape))
                            if Self.frozen.contains(index) {
                                Cube(shape: IceCubeShape(look.shape), size: side * 0.84) { Color.clear }
                                    .frame(width: side * 0.84, height: side * 0.84)
                            }
                        }
                        .frame(width: side, height: side)
                        .position(x: x, y: y)
                    }
                }
                .frame(width: w, height: h)
            }
            .environment(\.icePalette, Palette(look.tint))
            .accessibilityHidden(true)
        }
        private static let frozen: Set<Int> = [0, 2, 5, 7]
    }
}

/// The shape of the ice tray's wells and cubes in a look (IceTrayLook.Shape): a rounded square filling its frame (a
/// well a little taller than wide is too), a circle or a six-sided one standing on a corner, each of these two in the
/// middle of its frame as large as its shorter side allows.
struct IceCubeShape: InsettableShape {
    var kind: IceTrayLook.Shape
    /// The rounded square's corners: a part of its shorter side.
    var corner: Double
    var inset = 0.0
    init(_ kind: IceTrayLook.Shape, corner: Double = 0.22) {
        self.kind = kind
        self.corner = corner
    }
    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: CGFloat(inset), dy: CGFloat(inset))
        guard r.width > 0, r.height > 0 else { return Path() }
        let side = Double(min(r.width, r.height))
        switch kind {
        case .square:
            return Path(roundedRect: r, cornerRadius: CGFloat(side * corner), style: .continuous)
        case .round:
            return Path(ellipseIn: CGRect(x: Double(r.midX) - side / 2, y: Double(r.midY) - side / 2, width: side, height: side))
        case .hexagon:
            let radius = side / 2
            let corners = (0..<6).map { index -> CGPoint in
                let angle = Double.pi / 3 * Double(index) - Double.pi / 2
                return CGPoint(x: Double(r.midX) + radius * cos(angle), y: Double(r.midY) + radius * sin(angle))
            }
            var path = Path()
            path.move(to: CGPoint(x: (corners[5].x + corners[0].x) / 2, y: (corners[5].y + corners[0].y) / 2))
            for index in 0..<6 {
                path.addArc(tangent1End: corners[index], tangent2End: corners[(index + 1) % 6], radius: CGFloat(radius * 0.16))
            }
            path.closeSubpath()
            return path
        }
    }
    func inset(by amount: CGFloat) -> IceCubeShape {
        var copy = self
        copy.inset += Double(amount)
        return copy
    }
}

private struct IcePaletteKey: EnvironmentKey {
    static let defaultValue = IceArt.Palette.clear
}
extension EnvironmentValues {
    /// The ice tray's look's tint, for everything drawn under a view (IceArt.Palette).
    var icePalette: IceArt.Palette {
        get { self[IcePaletteKey.self] }
        set { self[IcePaletteKey.self] = newValue }
    }
}

#if os(iOS)
/// The ice tray's round mirror: frosted; a touch wipes the frost off and it shows what the camera facing the person
/// sees (asked for the first time it is wiped, as the pencil box's mirror is); another touch frosts it again. The
/// egg carton's is a plain small mirror (no frost on it: a rim of old silver, two bands of light across its glass,
/// two tabs of pulp holding it: EggArt.MirrorFace) that does the same.
struct IceMirror: View {
    @Binding var open: Bool
    var lit: Bool
    @Environment(\.boxKind) private var box
    @StateObject private var camera = PencilMirrorCamera()
    @Environment(\.scenePhase) private var phase
    /// (12-16) The iPhone Duo shut over the open box: the library, and the box in it, stay under the cover's face;
    /// the mirror shuts, its camera not left running unseen.
    @ObservedObject private var display = DisplayRoleMonitor.shared
    var body: some View {
        Button { open.toggle() } label: {
            Group {
                if box == .eggCarton {
                    EggArt.MirrorFace(open: open) { picture }
                        .overlay { EggArt.MirrorTabs() }
                } else {
                    ZStack {
                        if open {
                            picture
                        } else {
                            frost
                        }
                        Circle().strokeBorder(Color.white.opacity(0.95), lineWidth: 2)
                        Circle().strokeBorder(IceArt.navy.opacity(0.14), lineWidth: 0.6)
                    }
                    .clipShape(Circle())
                }
            }
            .contentShape(Circle())
            .overlay { if lit { IceArt.CursorGlow(shape: Circle()) } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("镜子"))
        .accessibilityValue(open ? Text("开着") : Text("关着"))
        .accessibilityIdentifier("app.pencil.mirror")
        .onChange(of: open) { _, now in
            if now { camera.open() } else { camera.close() }
            ConsoleHaptics.shared.play(.smallButton, .press)
        }
        .onChange(of: phase) { _, now in if now != .active { open = false } }
        .onChange(of: display.onCover) { _, onCover in
            guard onCover, open else { return }
            open = false
            NSLog("[box] the mirror shut: Zero EMU went to the cover")
        }
        .onDisappear { camera.close(); open = false }
    }
    private var frost: some View {
        ZStack {
            if box == .eggCarton {
                LinearGradient(colors: [Color(shellRGB: 0xE8EAEC), Color(shellRGB: 0xC4C8CC)], startPoint: .top, endPoint: .bottom)
            } else {
                LinearGradient(colors: [Color(shellRGB: 0xE9EFF4), Color(shellRGB: 0xC9D5DF)], startPoint: .topLeading, endPoint: .bottomTrailing)
                RadialGradient(colors: [Color.white.opacity(0.55), Color.white.opacity(0)], center: UnitPoint(x: 0.32, y: 0.3), startRadius: 2, endRadius: 60)
            }
        }
    }
    @ViewBuilder private var picture: some View {
        switch camera.state {
        case .on:
            IceMirrorPicture(camera: camera)
        case .refused:
            ZStack {
                frost
                Text("没有相机权限").font(.system(size: 11, weight: .semibold)).foregroundStyle(IceArt.ink.opacity(0.8))
                    .multilineTextAlignment(.center).padding(6)
            }
        case .off, .asking, .blank:
            LinearGradient(colors: [Color(shellRGB: 0xF2F6F8), Color(shellRGB: 0xB9C7D1)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

/// What the mirror's camera sees, mirrored as a mirror is, level with the horizon (the pencil box's PencilMirrorPicture,
/// copied: that one is private to its file).
private struct IceMirrorPicture: UIViewRepresentable {
    @ObservedObject var camera: PencilMirrorCamera
    final class Glass: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
        var rotation: AVCaptureDevice.RotationCoordinator?
        var watch: NSKeyValueObservation?
        var followed: String?
        func level() {
            guard let connection = preview.connection else { return }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
            guard let angle = rotation?.videoRotationAngleForHorizonLevelPreview, connection.isVideoRotationAngleSupported(angle) else { return }
            connection.videoRotationAngle = angle
        }
    }
    func makeUIView(context: Context) -> Glass {
        let view = Glass()
        view.preview.videoGravity = .resizeAspectFill
        view.preview.session = camera.session
        view.backgroundColor = UIColor(red: 0.79, green: 0.84, blue: 0.87, alpha: 1)
        view.isUserInteractionEnabled = false
        follow(view)
        return view
    }
    func updateUIView(_ view: Glass, context: Context) {
        _ = camera.runs
        follow(view)
        view.level()
    }
    private func follow(_ view: Glass) {
        guard let device = camera.device, view.followed != device.uniqueID else { return }
        view.followed = device.uniqueID
        let coordinator = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: view.preview)
        view.rotation = coordinator
        view.watch = coordinator.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.initial, .new]) { [weak view] _, _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { view?.level() } }
        }
    }
}
#else
/// The Mac preview: a frosted mirror that does not open.
struct IceMirror: View {
    @Binding var open: Bool
    var lit: Bool
    @Environment(\.boxKind) private var box
    var body: some View {
        Group {
            if box == .eggCarton {
                EggArt.MirrorFace(open: false) { Color.clear }
                    .overlay { EggArt.MirrorTabs() }
            } else {
                Circle().fill(LinearGradient(colors: [Color(shellRGB: 0xE9EFF4), Color(shellRGB: 0xC9D5DF)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.95), lineWidth: 2))
            }
        }
        .accessibilityLabel(Text("镜子"))
        .accessibilityIdentifier("app.pencil.mirror")
    }
}
#endif
