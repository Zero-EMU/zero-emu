import CoreGraphics
import Foundation

// Round 34 (the next version): where the parts of the box of keepsakes lie in the looks that give it a shape of
// its own (玻璃's ice tray first). Plain sizes, no drawing: Scripts/test.sh checks them on their own
// (Tests/BoxLayoutsMain.swift).

/// How the ice tray lies open.
enum IceTrayPose: String, Sendable {
    /// A phone held upright (P-竖): the lid's inside over the tray, the hinge's key between them.
    case upright
    /// A phone held across, or the iPhone Duo open as a book, its crease up and down the middle (P-横, D-书): the
    /// lid's inside on the left page, the tray on the right (two columns of four wells). On the Duo the crease is the
    /// hinge, nothing to touch on it: at the foot 「‹ 游戏库」 and the layers' tabs under the left page, the four keys
    /// that add something under the right. On a phone the hinge's key is a round key between the pages, and the keys
    /// are one row along the foot (the tabs narrower, the four that add something as wide as their names ask).
    case across
    /// The iPhone Duo open and held as a handheld, its crease across the middle (D-掌): the lid's inside on the upper
    /// half, the tray on the lower (two rows of four), every key in one row at its foot, nothing on the crease.
    case hand
}

/// The safe area's four edges, in the display's points.
struct IceTrayInsets: Equatable, Sendable {
    var top = 0.0
    var left = 0.0
    var bottom = 0.0
    var right = 0.0
}

/// The ice tray open on a phone held upright, in the display's points (its whole size, the safe area's top and
/// foot given). From the foot up: the four keys that add something (照片 · 游戏笔记 · 写便条 · 明信片), the three
/// layers' tabs with 「‹ 游戏库」 beside them, the tray (two rows of four wells, the two trays stacked under it
/// showing at its foot), the hinge with its key (盖上盖板) between the tray and the lid; over it all the lid's inside,
/// a frosted board, which takes what height is left. What is on the board keeps its places (the design's, 402
/// points wide) at `lidScale`; under it the board is bare, and what is frozen on its other side shows through it.
struct IceTrayLayout: Equatable, Sendable {
    let size: CGSize
    /// The design's points (402 wide) to the display's, across.
    let k: Double
    /// The lid's inside, the frosted board.
    let lid: CGRect
    /// What lies on the board: the design's points to the display's (k, or less where the board is short).
    let lidScale: Double
    let timetable: CGRect
    /// The postcards' slot, its words at its foot.
    let cards: CGRect
    /// The round mirror (its square), the words under it.
    let mirror: CGRect
    let mirrorWords: CGPoint
    /// The shallow tray the photos and notes are frozen into (two thin sheets of ice a page), its two places,
    /// and the page's dots under it.
    let sheets: CGRect
    let sheetSlots: [CGRect]
    let dots: CGPoint
    /// The board's bare part, under what lies on it.
    let bare: CGRect
    /// The hinge: its key, and the two knuckles either side of it.
    let closeKey: CGRect
    let knuckles: [CGRect]
    /// The tray, its eight wells (two rows of four), and the edges of the two trays under it.
    let tray: CGRect
    let wells: [CGRect]
    let trayEdges: [CGRect]
    /// 「‹ 游戏库」, the three layers' tabs, the four keys at the foot.
    let back: CGRect
    let tabs: [CGRect]
    let adds: [CGRect]
    /// The words that come and go: over the board's bare part, clear of the hinge's key.
    let toast: CGPoint
    /// How it lies (IceTrayPose); the iPhone Duo's crease (at least `creaseLeast` wide), nothing to touch on it; whether
    /// the hinge's key is there (a phone: on the Duo, shutting the Duo shuts the lid).
    var pose = IceTrayPose.upright
    var crease: CGRect? = nil
    var closes = true

    static let design = 402.0
    /// A touch at least this high round every key (AppMetrics.touch).
    static let touch = 44.0
    /// The parts of the lid's inside, in the design's points from the board's top left (the board 376 wide).
    enum Board {
        static let width = 376.0
        static let timetable = CGRect(x: 17.5, y: 17.5, width: 164, height: 131)
        static let cards = CGRect(x: 197.5, y: 17.5, width: 161, height: 118.5)
        static let mirror = CGRect(x: 23, y: 160.5, width: 92, height: 92)
        static let mirrorWords = CGPoint(x: 69, y: 264)
        static let sheets = CGRect(x: 136, y: 151, width: 222.5, height: 139.5)
        static let sheetSlots = [CGRect(x: 142.5, y: 157, width: 96, height: 123), CGRect(x: 253.5, y: 157, width: 98.5, height: 123)]
        static let dots = CGPoint(x: 247, y: 303)
        /// From the board's top to the foot of what lies on it (the dots).
        static let height = 312.0
    }

    /// The crease kept clear of anything to touch, at least this wide (the Duo's, fully open, may come thinner).
    static let creaseLeast = 41.0
    /// The four keys that add something (照片 · 游戏笔记 · 写便条 · 明信片), each as wide as its name asks: its part of
    /// four equal keys' width (they add up to four), so that the room round every name is about the same.
    static let addShares = [0.83, 1.17, 1.0, 1.0]
    /// Those four keys side by side from `x`, `unit` the width of each were they equal, `gap` between them.
    private static func addKeys(from x: Double, unit: Double, gap: Double, y: Double, height: Double) -> [CGRect] {
        var at = x
        return addShares.map { share -> CGRect in
            let key = CGRect(x: at, y: y, width: unit * share, height: height)
            at += unit * share + gap
            return key
        }
    }

    /// `fold`: the iPhone Duo's crease where one is reported (its division, in these points): across the middle, the
    /// Duo held as a handheld; up and down it, the Duo as a book. Without one, a display wider than tall lies across.
    static func calculate(size: CGSize, insets: IceTrayInsets, fold: CGRect?) -> IceTrayLayout {
        let w = Double(size.width), h = Double(size.height)
        if let fold, fold.width > 0 || fold.height > 0 {
            if fold.width >= fold.height {
                let half = max(creaseLeast, Double(fold.height)) / 2
                return hand(size: size, insets: insets, crease: CGRect(x: 0, y: Double(fold.midY) - half, width: w, height: 2 * half))
            }
            let half = max(creaseLeast, Double(fold.width)) / 2
            return across(size: size, insets: insets, crease: CGRect(x: Double(fold.midX) - half, y: 0, width: 2 * half, height: h))
        }
        if w > h { return across(size: size, insets: insets, crease: nil) }
        return calculate(size: size, top: insets.top, bottom: insets.bottom)
    }

    static func calculate(size: CGSize, top: Double, bottom: Double) -> IceTrayLayout {
        let w = Double(size.width), h = Double(size.height)
        let k = min(1.12, max(0.84, w / design))
        // the keys at the foot, over the home indicator (a phone with a Home button: a little way up)
        let foot = h - max(bottom, 8)
        let margin = 12 * k
        let addH = touch, addGap = 7.5 * k
        let addW = (w - 2 * margin - 3 * addGap) / 4
        let adds = addKeys(from: margin, unit: addW, gap: addGap, y: foot - addH, height: addH)
        // the tabs over them: 「‹ 游戏库」 on the left, the three layers on the right
        let tabH = 40.0
        let tabY = foot - addH - 10 * k - tabH
        let back = CGRect(x: margin, y: tabY, width: 106 * k, height: tabH)
        let tabGap = 6 * k, tabX = back.maxX + 30 * k
        let tabW = (w - margin - tabX - 2 * tabGap) / 3
        let tabs = (0..<3).map { CGRect(x: tabX + Double($0) * (tabW + tabGap), y: tabY, width: tabW, height: tabH) }
        // the tray: two rows of four wells; the trays under it show at its foot
        let side = 13 * k, inner = 15 * k, gap = 9 * k
        let padTop = 13 * k, rowGap = 8.5 * k, padFoot = 12 * k, edge = 7.5 * k
        let wellW = (w - 2 * (side + inner) - 3 * gap) / 4
        let trayFoot = tabY - 4 * k - 2 * edge
        let lidTop = max(0, top - 3)
        let hinge = 28.5 * k
        // a short display: the wells lower (not under 80 of the design's points), before the board gets short
        let wanted = 95 * k, least = 80 * k
        let room = trayFoot - padTop - rowGap - padFoot - hinge - lidTop - (Board.height + 8) * k
        let wellH = max(least, min(wanted, room / 2))
        let trayH = padTop + 2 * wellH + rowGap + padFoot
        let tray = CGRect(x: side, y: trayFoot - trayH, width: w - 2 * side, height: trayH)
        let wells = (0..<8).map { index -> CGRect in
            let row = Double(index / 4), column = Double(index % 4)
            return CGRect(x: tray.minX + inner + column * (wellW + gap), y: tray.minY + padTop + row * (wellH + rowGap), width: wellW, height: wellH)
        }
        let trayEdges = (1...2).map { n -> CGRect in
            let inset = 5 * k * Double(n)
            return CGRect(x: tray.minX + inset, y: tray.maxY - 20 * k + edge * Double(n), width: tray.width - 2 * inset, height: 20 * k)
        }
        // the hinge between the board and the tray
        let lid = CGRect(x: side, y: lidTop, width: w - 2 * side, height: max(0, tray.minY - hinge - lidTop))
        let keyH = 34.0, keyW = 131 * k
        let hingeY = (lid.maxY + tray.minY) / 2
        let closeKey = CGRect(x: w / 2 - keyW / 2, y: hingeY - keyH / 2, width: keyW, height: keyH)
        let knuckles = [0.162, 0.838].map { CGRect(x: w * $0 - 18 * k, y: hingeY - 6.5 * k, width: 36 * k, height: 13 * k) }
        // what lies on the board: the design's places, made smaller on a short board
        let fits = (lid.height - 8 * k) / Board.height
        let s = max(0.5, min(Double(lid.width) / Board.width, fits, k))
        let origin = CGPoint(x: lid.midX - Board.width * s / 2, y: lid.minY)
        func placed(_ r: CGRect) -> CGRect {
            CGRect(x: Double(origin.x) + Double(r.minX) * s, y: Double(origin.y) + Double(r.minY) * s, width: Double(r.width) * s, height: Double(r.height) * s)
        }
        func placed(_ p: CGPoint) -> CGPoint { CGPoint(x: Double(origin.x) + Double(p.x) * s, y: Double(origin.y) + Double(p.y) * s) }
        let used = Double(origin.y) + (Board.height + 6) * s
        let bare = CGRect(x: lid.minX, y: min(lid.maxY, used), width: lid.width, height: max(0, lid.maxY - used))
        let toast = CGPoint(x: w / 2, y: max(Double(lid.minY) + 30, Double(lid.maxY) - 26 * k))
        return IceTrayLayout(size: size, k: k, lid: lid, lidScale: s,
                             timetable: placed(Board.timetable), cards: placed(Board.cards), mirror: placed(Board.mirror), mirrorWords: placed(Board.mirrorWords),
                             sheets: placed(Board.sheets), sheetSlots: Board.sheetSlots.map { placed($0) }, dots: placed(Board.dots), bare: bare,
                             closeKey: closeKey, knuckles: knuckles, tray: tray, wells: wells, trayEdges: trayEdges,
                             back: back, tabs: tabs, adds: adds, toast: toast)
    }

    /// Held across (P-横, D-书): the lid's inside on the left page and the tray on the right, either side of the
    /// Duo's crease, or of a gutter on a phone with the hinge's round key in it; the keys in a row under each page.
    private static func across(size: CGSize, insets: IceTrayInsets, crease: CGRect?) -> IceTrayLayout {
        let w = Double(size.width), h = Double(size.height)
        let k = min(1.12, max(0.84, h / design))
        let left = max(insets.left, 8), right = max(insets.right, 8)
        let foot = h - max(insets.bottom, 8)
        let margin = 10 * k, pageGap = 8 * k, gutter = 60.0
        let leftPage: (from: Double, to: Double), rightPage: (from: Double, to: Double)
        if let crease {
            leftPage = (left + margin, Double(crease.minX) - pageGap)
            rightPage = (Double(crease.maxX) + pageGap, w - right - margin)
        } else {
            // (a phone: the lid's page the wider of the two — the board is, its parts side by side — the hinge's
            // round key in the gutter between them)
            let from = left + margin, to = w - right - margin
            let lidPage = (to - from - gutter) * 0.56
            leftPage = (from, from + lidPage)
            rightPage = (from + lidPage + gutter, to)
        }
        let lw = leftPage.to - leftPage.from, rw = rightPage.to - rightPage.from
        let keyH = touch, keyY = foot - keyH
        let tabGap = 6 * k, addGap = 7.5 * k
        let back: CGRect, tabs: [CGRect], adds: [CGRect]
        if crease != nil {
            // the Duo: under the left page 「‹ 游戏库」 and the three tabs; under the right page the four keys that
            // add something (nothing on the crease)
            back = CGRect(x: leftPage.from, y: keyY, width: min(106 * k, lw * 0.3), height: keyH)
            let tabX = Double(back.maxX) + 12 * k
            let tabW = (leftPage.to - tabX - 2 * tabGap) / 3
            tabs = (0..<3).map { CGRect(x: tabX + Double($0) * (tabW + tabGap), y: keyY, width: tabW, height: keyH) }
            let addW = (rw - 3 * addGap) / 4
            adds = addKeys(from: rightPage.from, unit: addW, gap: addGap, y: keyY, height: keyH)
        } else {
            // a phone: one row from the lid's page's left to the tray's right — 「‹ 游戏库」, the three tabs (their
            // names are short: narrower), then the four keys that add something with what is left
            let from = leftPage.from, total = rightPage.to - leftPage.from
            let backW = min(106 * k, total * 0.14), tabW = max(touch, total * 0.085)
            let afterBack = 12 * k, afterTabs = 14 * k
            let addW = (total - backW - afterBack - 3 * tabW - 2 * tabGap - afterTabs - 3 * addGap) / 4
            back = CGRect(x: from, y: keyY, width: backW, height: keyH)
            let tabX = from + backW + afterBack
            tabs = (0..<3).map { CGRect(x: tabX + Double($0) * (tabW + tabGap), y: keyY, width: tabW, height: keyH) }
            let addX = tabX + 3 * tabW + 2 * tabGap + afterTabs
            adds = addKeys(from: addX, unit: addW, gap: addGap, y: keyY, height: keyH)
        }
        let topY = max(insets.top, 6)
        let bodyFoot = keyY - 10 * k
        // the left page: the lid's inside
        let lid = CGRect(x: leftPage.from, y: topY, width: lw, height: max(0, bodyFoot - topY))
        // the right page: the tray, two columns of four wells, the trays under it showing at its foot
        let edge = 7.5 * k
        let tray = CGRect(x: rightPage.from, y: topY, width: rw, height: max(0, bodyFoot - 2 * edge - topY))
        let inner = 12 * k, gap = 9 * k, padTop = 12 * k, rowGap = 7 * k, padFoot = 12 * k
        let wellW = (rw - 2 * inner - gap) / 2
        let wellH = (Double(tray.height) - padTop - padFoot - 3 * rowGap) / 4
        let wells = (0..<8).map { index -> CGRect in
            let row = Double(index / 2), column = Double(index % 2)
            return CGRect(x: Double(tray.minX) + inner + column * (wellW + gap), y: Double(tray.minY) + padTop + row * (wellH + rowGap), width: wellW, height: wellH)
        }
        let trayEdges = (1...2).map { n -> CGRect in
            let inset = 5 * k * Double(n)
            return CGRect(x: Double(tray.minX) + inset, y: Double(tray.maxY) - 20 * k + edge * Double(n), width: Double(tray.width) - 2 * inset, height: 20 * k)
        }
        // the hinge between the pages: a phone's round key in the gutter, its knuckles over and under it; the Duo's
        // crease (its knuckles drawn on it)
        let hingeX = crease.map { Double($0.midX) } ?? (leftPage.to + rightPage.from) / 2
        let middleY = (topY + bodyFoot) / 2
        let closeKey = crease == nil ? CGRect(x: hingeX - touch / 2, y: middleY - touch / 2, width: touch, height: touch) : .zero
        let knuckles = [0.18, 0.82].map { CGRect(x: hingeX - 6.5 * k, y: topY + (bodyFoot - topY) * $0 - 18 * k, width: 13 * k, height: 36 * k) }
        let place = boardPlace(lid, k: k, most: 1.12)
        let used = Double(place.origin.y) + (Board.height + 6) * place.s
        let bare = CGRect(x: lid.minX, y: min(lid.maxY, used), width: lid.width, height: max(0, Double(lid.maxY) - used))
        let toast = CGPoint(x: lid.midX, y: max(Double(lid.minY) + 30, Double(lid.maxY) - 26 * k))
        return IceTrayLayout(size: size, k: k, lid: lid, lidScale: place.s,
                             timetable: place.rect(Board.timetable), cards: place.rect(Board.cards), mirror: place.rect(Board.mirror),
                             mirrorWords: place.point(Board.mirrorWords), sheets: place.rect(Board.sheets), sheetSlots: Board.sheetSlots.map { place.rect($0) },
                             dots: place.point(Board.dots), bare: bare, closeKey: closeKey, knuckles: knuckles, tray: tray, wells: wells, trayEdges: trayEdges,
                             back: back, tabs: tabs, adds: adds, toast: toast, pose: .across, crease: crease, closes: crease == nil)
    }

    /// The iPhone Duo held as a handheld (D-掌): the lid's inside down to the crease, the tray from it (two rows of
    /// four, its wells no taller than wide, in the middle of what is left over the keys), every key in one row at the
    /// foot (「‹ 游戏库」, the three tabs a little narrower than the four keys that add something).
    private static func hand(size: CGSize, insets: IceTrayInsets, crease: CGRect) -> IceTrayLayout {
        let w = Double(size.width), h = Double(size.height)
        let k = min(1.12, max(0.84, w / design))
        let left = max(insets.left, 0), right = max(insets.right, 0)
        let margin = 12 * k, side = 13 * k
        let foot = h - max(insets.bottom, 8)
        let keyH = touch, keyY = foot - keyH, keyGap = 6 * k
        let x0 = left + margin, x1 = w - right - margin
        let back = CGRect(x: x0, y: keyY, width: 96 * k, height: keyH)
        let unit = (x1 - x0 - Double(back.width) - 7 * keyGap) / (3 * 0.8 + 4)
        var x = Double(back.maxX) + keyGap
        var tabs: [CGRect] = []
        for _ in 0..<3 { tabs.append(CGRect(x: x, y: keyY, width: unit * 0.8, height: keyH)); x += unit * 0.8 + keyGap }
        let adds = addKeys(from: x, unit: unit, gap: keyGap, y: keyY, height: keyH)
        // the upper half: the lid's inside, down to the crease
        let topY = max(insets.top - 3, 0)
        let width = w - left - right - 2 * side
        let lid = CGRect(x: left + side, y: topY, width: width, height: max(0, Double(crease.minY) - 6 * k - topY))
        // the lower half: the tray, from the crease to the keys
        let edge = 7.5 * k, inner = 15 * k, gap = 9 * k, padTop = 13 * k, rowGap = 8.5 * k, padFoot = 12 * k
        let roomTop = Double(crease.maxY) + 6 * k, roomFoot = keyY - 10 * k - 2 * edge
        let wellW = (width - 2 * inner - 3 * gap) / 4
        let wellH = max(0, min(wellW, (roomFoot - roomTop - padTop - rowGap - padFoot) / 2))
        let trayH = padTop + 2 * wellH + rowGap + padFoot
        let tray = CGRect(x: left + side, y: roomTop + max(0, (roomFoot - roomTop - trayH) / 2), width: width, height: trayH)
        let wells = (0..<8).map { index -> CGRect in
            let row = Double(index / 4), column = Double(index % 4)
            return CGRect(x: Double(tray.minX) + inner + column * (wellW + gap), y: Double(tray.minY) + padTop + row * (wellH + rowGap), width: wellW, height: wellH)
        }
        let trayEdges = (1...2).map { n -> CGRect in
            let inset = 5 * k * Double(n)
            return CGRect(x: Double(tray.minX) + inset, y: Double(tray.maxY) - 20 * k + edge * Double(n), width: Double(tray.width) - 2 * inset, height: 20 * k)
        }
        // the crease is the hinge: its two knuckles on it, nothing to touch (the Duo shut is the lid shut)
        let knuckles = [0.162, 0.838].map { CGRect(x: w * $0 - 18 * k, y: Double(crease.midY) - 6.5 * k, width: 36 * k, height: 13 * k) }
        let place = boardPlace(lid, k: k, most: k)
        let used = Double(place.origin.y) + (Board.height + 6) * place.s
        let bare = CGRect(x: lid.minX, y: min(lid.maxY, used), width: lid.width, height: max(0, Double(lid.maxY) - used))
        let toast = CGPoint(x: w / 2, y: max(Double(lid.minY) + 30, Double(lid.maxY) - 26 * k))
        return IceTrayLayout(size: size, k: k, lid: lid, lidScale: place.s,
                             timetable: place.rect(Board.timetable), cards: place.rect(Board.cards), mirror: place.rect(Board.mirror),
                             mirrorWords: place.point(Board.mirrorWords), sheets: place.rect(Board.sheets), sheetSlots: Board.sheetSlots.map { place.rect($0) },
                             dots: place.point(Board.dots), bare: bare, closeKey: .zero, knuckles: knuckles, tray: tray, wells: wells, trayEdges: trayEdges,
                             back: back, tabs: tabs, adds: adds, toast: toast, pose: .hand, crease: crease, closes: false)
    }

    /// What lies on the board, at the board's top in the middle of `lid`, made smaller where the board is narrow or
    /// short, no larger than `most`.
    private struct BoardPlace {
        let s: Double
        let origin: CGPoint
        func rect(_ r: CGRect) -> CGRect {
            CGRect(x: Double(origin.x) + Double(r.minX) * s, y: Double(origin.y) + Double(r.minY) * s, width: Double(r.width) * s, height: Double(r.height) * s)
        }
        func point(_ p: CGPoint) -> CGPoint { CGPoint(x: Double(origin.x) + Double(p.x) * s, y: Double(origin.y) + Double(p.y) * s) }
    }
    private static func boardPlace(_ lid: CGRect, k: Double, most: Double) -> BoardPlace {
        let fits = (Double(lid.height) - 8 * k) / Board.height
        let s = max(0.5, min(Double(lid.width) / Board.width, fits, most))
        return BoardPlace(s: s, origin: CGPoint(x: Double(lid.midX) - Board.width * s / 2, y: Double(lid.minY)))
    }

    /// Every key, and the rect a touch takes round it (at least `touch` high): the hinge's key only where it is there.
    var keys: [(name: String, rect: CGRect)] {
        var all: [(name: String, rect: CGRect)] = closes ? [("close", closeKey)] : []
        all.append(("back", back))
        all += tabs.enumerated().map { ("tab \($0.offset + 1)", $0.element) }
        all += adds.enumerated().map { ("add \($0.offset + 1)", $0.element) }
        return all
    }
    static func touchRect(_ rect: CGRect) -> CGRect {
        let grow = max(0, touch - Double(rect.height)) / 2
        return rect.insetBy(dx: 0, dy: -grow)
    }
}

/// 玻璃's ice tray in a look of its own: the shape of its wells and cubes, and the faint colour of its frost. Kept on
/// its own (FoldArc.iceTray): the pencil box's look (FoldArc.pencilBox) is not touched, so 复古 and 彩铅 keep theirs.
struct IceTrayLook: Equatable, Hashable, Identifiable, Sendable {
    enum Shape: String, CaseIterable, Sendable { case square, round, hexagon }
    enum Tint: String, CaseIterable, Sendable { case clear, blue, mint, pink, grey }
    var shape: Shape
    var tint: Tint
    static let key = "FoldArc.iceTray"
    /// 白's egg carton keeps a look of its own in the same form (its pulp's colour is the tint; it has one shape).
    static let eggKey = "FoldArc.eggCarton"
    static let standard = IceTrayLook(shape: .square, tint: .clear)
    var id: String { shape.rawValue + "." + tint.rawValue }
    init(shape: Shape, tint: Tint) {
        self.shape = shape
        self.tint = tint
    }
    /// From what is stored: anything not known is the standard look.
    init(id: String) {
        let parts = id.split(separator: ".", maxSplits: 1).map(String.init)
        if parts.count == 2, let shape = Shape(rawValue: parts[0]), let tint = Tint(rawValue: parts[1]) {
            self.init(shape: shape, tint: tint)
        } else {
            self = .standard
        }
    }
    /// Every look offered, shape by shape.
    static var offered: [IceTrayLook] { Shape.allCases.flatMap { shape in Tint.allCases.map { IceTrayLook(shape: shape, tint: $0) } } }
}

/// 12-16: the pencil box open on the iPhone Duo held as a handheld. Its upright drawing (669 × 951) is the inner display's
/// own size, hinged on the crease (PencilOpenPlacement), and its red ribbon (下一层, 8 points over the drawing's foot) lay
/// on the home indicator: a swipe up there went home, a tap fell in the system's strip. There the whole box is drawn 6%
/// smaller about the crease's middle, the box's colour round it, the ribbon's foot 36 points over the display's; a phone,
/// an iPad, the Duo held as a book and its cover keep the box as it was.
enum PencilDuoFit {
    static let factor = 0.94
    /// The room the home indicator takes at the display's foot: a drawing reaching into it is made smaller.
    static let footRoom = 34.0
    /// The part of `k` the open box is drawn at: `factor` where the drawing stands on a crease across the display (the
    /// Duo held as a handheld; not held as a book, `across`) and reaches into the home indicator's room; else 1.
    static func scale(display: CGSize, fold: CGRect?, across: Bool, drawing: CGSize, k: Double, center: CGPoint) -> Double {
        guard let fold, !across, Double(fold.width) > 0, fold.width >= fold.height else { return 1 }
        let foot = Double(center.y) + Double(drawing.height) * k / 2
        return foot > Double(display.height) - footRoom ? factor : 1
    }
}

/// The ice tray's lid shut, its outside: on a phone over the whole display, on the iPhone Duo's cover the cover's own
/// frame (the lid as drawn, 466 x 678). What is frozen on it is kept in the lid's upright frame (parts of its width
/// and height: the places it has on every look's lid); on a phone that frame is as wide as the display, in its
/// middle. At the foot, clear of the safe area: 换款式, and on a phone 掀开盖板 beside it (on the cover, 换款式 in
/// its lower left corner: the cover's camera is in the upper right). 12-16: a phone held across has both beside the
/// lid's frame, on its right, 换款式 over 掀开盖板 (the frame is the display's height there: at its foot they lay over
/// what is stuck on the lid's lower part); the cover's shell turned over (`flipped`: the canvas upside down on the
/// hardware), 换款式 in the canvas's lower right, away from the camera. What is stuck on the lid afresh keeps out of
/// `keyBand` (PencilBoxStore.spot).
struct IceLidLayout: Equatable, Sendable {
    let size: CGSize
    /// The lid's upright frame, where what is frozen on it is kept.
    let frame: CGRect
    /// The lid's points as drawn (466 wide) to the display's.
    let u: Double
    let looksKey: CGRect
    let openKey: CGRect?

    static let lid = CGSize(width: 466, height: 678)
    static let keyHeight = 44.0
    /// How far over the cover's foot its key stands: clear of the home indicator and of the strip a swipe up opens
    /// the console from (as the pencil box's lid keeps its keys, PencilBoxLid.footClear).
    static let coverFoot = 56.0
    static let looksWidth = 128.0
    static let openWidth = 176.0
    /// 12-16: the band at the lid's foot where its keys may lie, in parts of its frame: in a look's own box nothing is
    /// stuck there afresh (PencilLayout.freeSpot grows it 0.06 across and 0.05 down, so its lowest row is not taken).
    static let keyBand = CGRect(x: 0, y: 0.84, width: 1, height: 0.16)

    static func calculate(size: CGSize, bottom: Double, phone: Bool, flipped: Bool = false) -> IceLidLayout {
        let w = Double(size.width), h = Double(size.height)
        var fw = w, fh = w * Double(lid.height) / Double(lid.width)
        if fh > h {
            fh = h
            fw = h * Double(lid.width) / Double(lid.height)
        }
        let frame = CGRect(x: (w - fw) / 2, y: (h - fh) / 2, width: fw, height: fh)
        let u = fw / Double(lid.width)
        let foot = phone ? h - max(bottom, 16) - 12 : h - coverFoot
        let y = foot - keyHeight
        guard phone else {
            let x = flipped ? w - 24 - looksWidth : 24
            return IceLidLayout(size: size, frame: frame, u: u, looksKey: CGRect(x: x, y: y, width: looksWidth, height: keyHeight), openKey: nil)
        }
        let gap = 12.0
        if w > h {
            let x = Double(frame.maxX) + gap
            return IceLidLayout(size: size, frame: frame, u: u,
                                looksKey: CGRect(x: x, y: y - gap - keyHeight, width: looksWidth, height: keyHeight),
                                openKey: CGRect(x: x, y: y, width: openWidth, height: keyHeight))
        }
        let x0 = (w - looksWidth - gap - openWidth) / 2
        return IceLidLayout(size: size, frame: frame, u: u,
                            looksKey: CGRect(x: x0, y: y, width: looksWidth, height: keyHeight),
                            openKey: CGRect(x: x0 + looksWidth + gap, y: y, width: openWidth, height: keyHeight))
    }

    /// Every key.
    var keys: [(name: String, rect: CGRect)] { [("looks", looksKey)] + (openKey.map { [("open", $0)] } ?? []) }
}
