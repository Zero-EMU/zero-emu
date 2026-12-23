import SwiftUI

// Round 34 (the next version): the box of keepsakes takes the look's own shape. 复古 and 彩铅 keep the pencil box,
// 玻璃 has an ice tray, 白 an egg carton. What is in it is one and the same (PencilBoxStore): a thing gathered, a
// photo, a note, a postcard, where each lies on the lid; only what holds them, its words and its drawing change with
// the look. The three ways into the box ask BoxOpen which to draw.

/// What holds the keepsakes in a look.
enum BoxKind: String, CaseIterable, Sendable {
    case pencilBox, iceTray, eggCarton

    /// Its name (the library's corner, the menu, the manual, VoiceOver).
    var title: String {
        switch self {
        case .pencilBox: return String(localized: "铅笔盒")
        case .iceTray: return String(localized: "冰格")
        case .eggCarton: return String(localized: "蛋盒")
        }
    }
    /// A thing put on the lid: its menu's words, and what is said once it is there.
    var stickAction: String {
        switch self {
        case .pencilBox: return String(localized: "贴到盒盖上")
        case .iceTray: return String(localized: "冻到盖板上")
        case .eggCarton: return String(localized: "摆到盒盖上")
        }
    }
    var stuck: String {
        switch self {
        case .pencilBox: return String(localized: "贴到盒盖上了")
        case .iceTray: return String(localized: "冻到盖板上了")
        case .eggCarton: return String(localized: "摆到盒盖上了")
        }
    }
    /// A thing taken off the lid, back into the box.
    var backAction: String {
        switch self {
        case .pencilBox: return String(localized: "放回铅笔盒")
        case .iceTray: return String(localized: "放回冰格")
        case .eggCarton: return String(localized: "放回蛋盒")
        }
    }
    var backDone: String {
        switch self {
        case .pencilBox: return String(localized: "放回铅笔盒了")
        case .iceTray: return String(localized: "放回冰格了")
        case .eggCarton: return String(localized: "放回蛋盒了")
        }
    }
    /// Written in a well whose thing is on the lid.
    var onLidCaption: String {
        switch self {
        case .pencilBox, .eggCarton: return String(localized: "在盒盖上")
        case .iceTray: return String(localized: "在盖板上")
        }
    }
    /// VoiceOver, on the key that shuts the lid (12-15): how many things are on the lid (the figure alone sounded
    /// like a count of something unread).
    func onLidCount(_ count: Int) -> String {
        switch self {
        case .pencilBox, .eggCarton: return String(localized: "盒盖上有 \(count) 样")
        case .iceTray: return String(localized: "盖板上有 \(count) 样")
        }
    }
    /// VoiceOver: where a thing is.
    var inBox: String {
        switch self {
        case .pencilBox: return String(localized: "托盘里")
        case .iceTray: return String(localized: "冰格里")
        case .eggCarton: return String(localized: "蛋盒里")
        }
    }
    var onLid: String {
        switch self {
        case .pencilBox, .eggCarton: return String(localized: "盒盖上")
        case .iceTray: return String(localized: "盖板上")
        }
    }
    /// A well whose thing has not come yet, touched: when it comes.
    func notYet(_ games: Int) -> String {
        switch self {
        case .pencilBox: return String(localized: "卡带架上攒到 \(games) 张游戏，它就来了")
        case .iceTray: return String(localized: "卡带架上攒到 \(games) 张游戏，这一格就冻上了")
        case .eggCarton: return String(localized: "卡带架上攒到 \(games) 张游戏，它就放进来了")
        }
    }
    /// What a thing in it from the start says of where it came from.
    var fromStart: String {
        switch self {
        case .pencilBox: return String(localized: "铅笔盒里本来就有。")
        case .iceTray: return String(localized: "冰格里本来就有。")
        case .eggCarton: return String(localized: "蛋盒里本来就有。")
        }
    }
    /// A phone (no cover to shut it onto): the keys that shut the lid and open it again.
    var close: String {
        switch self {
        case .pencilBox: return String(localized: "合上，看盒盖")
        case .iceTray: return String(localized: "盖上盖板")
        case .eggCarton: return String(localized: "合上盒盖")
        }
    }
    var open: String {
        switch self {
        case .pencilBox, .eggCarton: return String(localized: "打开盒盖")
        case .iceTray: return String(localized: "掀开盖板")
        }
    }
    /// The postcards' slot when every postcard is on the lid; the photos' place while it is empty.
    var allOnLid: String {
        switch self {
        case .pencilBox: return String(localized: "都贴在盒盖上了")
        case .iceTray: return String(localized: "都冻在盖板上了")
        case .eggCarton: return String(localized: "都摆在盒盖上了")
        }
    }
    var ownHint: String {
        switch self {
        case .pencilBox: return String(localized: "照片和便条夹在这里")
        case .iceTray: return String(localized: "照片和便条冻在这里")
        case .eggCarton: return String(localized: "照片和便条放在这里")
        }
    }
    /// VoiceOver: the library's corner with something new in it.
    var fresh: String {
        switch self {
        case .pencilBox: return String(localized: "有新东西")
        case .iceTray: return String(localized: "有新冻好的")
        case .eggCarton: return String(localized: "有新放进来的")
        }
    }
}

extension AppStyle {
    /// The box of keepsakes in this look.
    var box: BoxKind {
        switch self {
        case .retro, .pencil: return .pencilBox
        case .glass: return .iceTray
        case .white: return .eggCarton
        }
    }
    /// The box that is drawn in this look on this device: the look's own where it has one here (BoxGate), the
    /// pencil box everywhere else. What opens, what lies on the cover and every name of the box outside it follow
    /// it.
    var shownBox: BoxKind {
        switch box {
        case .pencilBox: return .pencilBox
        case .iceTray: return BoxGate.iceTray ? .iceTray : .pencilBox
        case .eggCarton: return BoxGate.eggCarton ? .eggCarton : .pencilBox
        }
    }
}

/// The box of keepsakes open, over the whole display, in the look's own shape: the pencil box as it always was
/// (PencilBoxOpen) in 复古 and 彩铅; 玻璃's ice tray and 白's egg carton on a phone, held either way, and on the
/// iPhone Duo open (IceTrayOpen draws both) — on an iPad, for now, the pencil box on its desk.
struct BoxOpen: View {
    @ObservedObject var model: ConsoleAppModel
    /// (12-17) Whether the way back leads to the library (the box opened from its corner), or to the menu that
    /// opened it (HOME's small icon): the ice tray's and the egg carton's key at the foot is worded by it.
    var toLibrary = true
    @CurrentStyle private var style
    var body: some View {
        if style.shownBox == .iceTray {
            IceTrayGate(model: model, kind: .iceTray, toLibrary: toLibrary)
        } else if style.shownBox == .eggCarton {
            IceTrayGate(model: model, kind: .eggCarton, toLibrary: toLibrary)
        } else {
            PencilBoxOpen(model: model)
        }
    }
}

/// Where a look's own box is drawn so far.
enum BoxGate {
    /// A phone (no hinge, not an iPad).
    static var phone: Bool { !DeviceShape.hasHinge && !PadLayoutGate.allowed }
    /// The ice tray, open and shut: a phone held either way (P-竖, P-横), the iPhone Duo open (D-掌, D-书) and its
    /// cover shut over the box (D-外); not an iPad yet.
    static var iceTray: Bool { !PadLayoutGate.allowed }
    /// The egg carton, open and shut: wherever the ice tray is (it lies as the ice tray does).
    static var eggCarton: Bool { !PadLayoutGate.allowed }
}

/// The box shut, its lid over the whole of the cover (ClosedConsoleView): in the look's own shape where it has one
/// there (玻璃's ice tray, 白's egg carton: StyledBoxLid), everywhere else the pencil box's lid as it always was
/// (PencilBoxLid).
struct BoxLid: View {
    var flipped = false
    var interfaceRotation: Double? = nil
    var fillsCover = false
    /// The iPhone Duo's own cover (not a phone's drawn lid).
    var fromDevice = false
    @CurrentStyle private var style
    @State private var choosing = false
    var body: some View {
        if style.shownBox == .iceTray {
            StyledBoxLid(kind: .iceTray, flipped: flipped, interfaceRotation: interfaceRotation, choosing: $choosing)
        } else if style.shownBox == .eggCarton {
            StyledBoxLid(kind: .eggCarton, flipped: flipped, interfaceRotation: interfaceRotation, choosing: $choosing)
        } else {
            PencilBoxLid(flipped: flipped, interfaceRotation: interfaceRotation, fillsCover: fillsCover)
        }
    }
}

/// The ice tray or the egg carton open, over the whole display, held either way (IceTrayLayout lays it out for the
/// way it is held and for the Duo's crease).
private struct IceTrayGate: View {
    @ObservedObject var model: ConsoleAppModel
    var kind: BoxKind
    var toLibrary = true
    var body: some View {
        GeometryReader { _ in IceTrayOpen(model: model, kind: kind, toLibrary: toLibrary) }
            .ignoresSafeArea()
    }
}

// MARK: - The box as it is named outside it

extension BoxKind {
    /// The box the stored look shows on this device. Its names outside the box follow it: the library's corner,
    /// the menu's small icon, 系统设置, the manual, and what is said when something comes into it.
    static var shown: BoxKind { AppStyle.stored.shownBox }

    /// Its icon in the menus and the manual (SF Symbols has none of an ice tray or of an egg carton: a snowflake;
    /// an egg sitting in its cup — an egg's plain outline read as a nought beside a title).
    var symbol: String {
        switch self {
        case .pencilBox: return "pencil.and.ruler"
        case .iceTray: return "snowflake"
        case .eggCarton: return "oval.portrait.bottomhalf.filled"
        }
    }
    /// Its line in HOME (its small icon): an iPhone Duo shut shows the box's lid on its outer display; a phone
    /// without one shuts the lid by its latch (the pencil box) or by its key (the ice tray, the egg carton).
    var blurb: String {
        let cover = DeviceShape.hasHinge
        switch self {
        case .pencilBox:
            return cover ? String(localized: "攒到的小东西放在这里，挑几样贴到盒盖上；合上手机，外屏就是这只铅笔盒")
                         : String(localized: "攒到的小东西放在这里，挑几样贴到盒盖上；拉一下搭扣，盒盖就合上")
        case .iceTray:
            return cover ? String(localized: "攒到的小东西冻在这里，挑几样冻到盖板上；合上手机，外屏就是这块盖板")
                         : String(localized: "攒到的小东西冻在这里，挑几样冻到盖板上；点「盖上盖板」，看到的就是盖板外面")
        case .eggCarton:
            return cover ? String(localized: "攒到的小东西放在这里，挑几样摆到盒盖上；合上手机，外屏就是这只蛋盒的盒盖")
                         : String(localized: "攒到的小东西放在这里，挑几样摆到盒盖上；点「合上盒盖」，看到的就是盒盖外面")
        }
    }
    /// What the message of its coming calls a gift in this box: the things that come with it, as this box has them
    /// (作业本格子纸 is a paper of the notes, no thing of a box: the same everywhere).
    func arrival(_ thing: TinThing) -> String {
        switch (self, thing) {
        case (.pencilBox, _), (_, .gridPaper): return thing.arrival
        case (.iceTray, .redFlower): return String(localized: "一朵冻在冰里的小红花")
        case (.iceTray, .lollipop): return String(localized: "一根老冰棍")
        case (.iceTray, .musicBox): return String(localized: "一个雪花水晶球")
        case (.iceTray, .schoolDays): return String(localized: "冰车、连指手套和冰溜子")
        case (.iceTray, .playthings): return String(localized: "寒假作业、冻住的墨水瓶、小雪人、冰灯和发条企鹅")
        case (.eggCarton, .redFlower): return String(localized: "一张小红花贴纸")
        case (.eggCarton, .lollipop): return String(localized: "一颗水果糖")
        case (.eggCarton, .musicBox): return String(localized: "一个八音盒机芯")
        case (.eggCarton, .schoolDays): return String(localized: "小铃铛、香橡皮和橡子")
        case (.eggCarton, .playthings): return String(localized: "小本子、一小瓶亮片、彩色羽毛、千纸鹤和折纸青蛙")
        }
    }
    /// The message when `things` came with the `games`-th game (nil: nothing came).
    func arrivalLine(_ things: [TinThing], games: Int) -> String? {
        guard !things.isEmpty else { return nil }
        let list = things.map { arrival($0) }.joined(separator: String(localized: "、"))
        switch self {
        case .pencilBox: return String(localized: "卡带架上有 \(games) 张游戏了：铅笔盒里多了\(list)。点游戏库角落的铅笔盒看。")
        case .iceTray: return String(localized: "卡带架上有 \(games) 张游戏了：冰格里多了\(list)。点游戏库角落的冰格看。")
        case .eggCarton: return String(localized: "卡带架上有 \(games) 张游戏了：蛋盒里多了\(list)。点游戏库角落的蛋盒看。")
        }
    }
    /// Said in 画框 when a scenery's postcard comes into the box.
    func postcardCame(_ scenery: String) -> String {
        switch self {
        case .pencilBox: return String(localized: "铅笔盒里多了一张明信片：\(scenery)")
        case .iceTray: return String(localized: "冰格里多了一张明信片：\(scenery)")
        case .eggCarton: return String(localized: "蛋盒里多了一张明信片：\(scenery)")
        }
    }
    /// 主题, where the look has a box of its own and the pencil box's row is not shown: where this box's looks are
    /// changed (on its lid), and where the pencil box's are used. Nil: the pencil box, whose row is there.
    var looksNote: String? {
        let cover = DeviceShape.hasHinge
        switch self {
        case .pencilBox: return nil
        case .iceTray:
            return cover ? String(localized: "冰格的款式和颜色在它的盖板上换：开着冰格合上手机，在外屏上点「换款式」。铅笔盒的款式和颜色在复古、彩铅风格里用。")
                         : String(localized: "冰格的款式和颜色在它的盖板上换：打开冰格，点「盖上盖板」，再点「换款式」。铅笔盒的款式和颜色在复古、彩铅风格里用。")
        case .eggCarton:
            return cover ? String(localized: "蛋盒的颜色在它的盒盖上换：开着蛋盒合上手机，在外屏上点「换款式」。铅笔盒的款式和颜色在复古、彩铅风格里用。")
                         : String(localized: "蛋盒的颜色在它的盒盖上换：打开蛋盒，点「合上盒盖」，再点「换款式」。铅笔盒的款式和颜色在复古、彩铅风格里用。")
        }
    }
    /// A postcard that is on the lid, in its big sheet: the key that brings it back.
    var bringBack: String {
        switch self {
        case .pencilBox: return String(localized: "拿回铅笔盒")
        case .iceTray: return String(localized: "拿回冰格")
        case .eggCarton: return String(localized: "拿回蛋盒")
        }
    }
    /// A new note given up: what its sheet says before it goes.
    var noteNotKept: String {
        switch self {
        case .pencilBox: return String(localized: "这次写的不会贴到盒盖上。")
        case .iceTray: return String(localized: "这次写的不会冻到盖板上。")
        case .eggCarton: return String(localized: "这次写的不会摆到盒盖上。")
        }
    }
}

// MARK: - A thing as a box of a kind has it

extension PencilThing {
    /// Its picture in a box of that kind: the ice tray's and the egg carton's own things in the pencil box's slots
    /// (the letters, the calendar and the ZERO tag are the same in every box).
    func art(in box: BoxKind) -> PencilArt {
        switch box {
        case .pencilBox: return art
        case .iceTray: return PencilArt.ice[self] ?? art
        case .eggCarton: return PencilArt.egg[self] ?? art
        }
    }
    func title(in box: BoxKind) -> String {
        switch box {
        case .pencilBox: return title
        case .iceTray: return iceTitle ?? title
        case .eggCarton: return eggTitle ?? title
        }
    }
    func use(in box: BoxKind) -> String {
        switch box {
        case .pencilBox: return use
        case .iceTray: return iceUse ?? use
        case .eggCarton: return eggUse ?? use
        }
    }
    /// What it does touched there (nil: a little hop).
    func play(in box: BoxKind) -> PencilPlay? {
        switch box {
        case .pencilBox: return play
        case .iceTray: return PencilPlay.ice[self]
        case .eggCarton: return PencilPlay.egg[self]
        }
    }
}

extension PencilPiece {
    func art(in box: BoxKind) -> PencilArt { kind == .thing ? (thing?.art(in: box) ?? art) : art }
    func title(in box: BoxKind) -> String { kind == .thing ? (thing?.title(in: box) ?? title) : title }
    func fullTitle(in box: BoxKind) -> String { kind == .thing ? title(in: box) : fullTitle }
}

/// A box's words as they are shown. Where they are a name and what is said of it (a well whose thing is still to
/// come: `named`), they stand on one line with a colon between them while that fits, and otherwise as two lines, the
/// name on the first (a line broken anywhere else leaves a word alone on the second).
struct BoxWords: View {
    /// What parts a name from what is said of it: a line break of a kind no other words have (words of two lines
    /// are not a name and its words).
    static let parting: Character = "\u{2028}"
    /// A name and what is said of it, as one text to say.
    static func named(_ name: String, _ words: String) -> String { name + String(parting) + words }
    var text: String
    var body: some View {
        let parts = text.split(separator: Self.parting, maxSplits: 1).map(String.init)
        if parts.count == 2 {
            ViewThatFits(in: .horizontal) {
                Text(verbatim: String(localized: "\(parts[0])：\(parts[1])")).lineLimit(1)
                Text(verbatim: parts[0] + "\n" + parts[1])
            }
        } else {
            Text(verbatim: text)
        }
    }
}

private struct BoxKindKey: EnvironmentKey { static let defaultValue = BoxKind.pencilBox }
extension EnvironmentValues {
    /// The box the things below are drawn for (their pictures and plays follow it); the pencil box unless a look's
    /// own box says otherwise.
    var boxKind: BoxKind {
        get { self[BoxKindKey.self] }
        set { self[BoxKindKey.self] = newValue }
    }
}
