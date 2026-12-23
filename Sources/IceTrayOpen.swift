import SwiftUI
#if os(iOS)
import UIKit
#endif

// Round 34 (the next version): 玻璃's box of keepsakes, an ice tray, open on a phone held upright. Its things are the
// pencil box's own (PencilBoxStore), in the same wells of the same three trays: each one gathered is frozen in a cube
// of ice; a well whose thing has not come yet holds water still to freeze, the thing's shape faint in it and no words
// (touched, it says what is to come and when). A
// cube touched is pushed up out of its well and frozen onto the lid (its outside); its well keeps the print it left,
// and a touch on the print brings it back. Over the tray, the lid's inside, a frosted board: the timetable, the
// postcards' slot, a round mirror whose frost a touch wipes off, a shallow tray where one's own photos and notes lie
// in thin sheets of ice, two to a page; through the frost, faintly, what is frozen on its other side. Between them,
// the hinge and its key (盖上盖板, how many things are on the lid). At the foot: 「‹ 游戏库」, the three trays' tabs,
// and the four keys that add something (照片 · 游戏笔记 · 写便条 · 明信片). Where it all lies: IceTrayLayout; how
// it is drawn: IceArt (the wells and cubes in the look's shape, the frost in its tint: IceTrayLook); its words:
// BoxKind.iceTray. Shut, the lid's outside over the whole display (StyledBoxLid). The sheets (a note, the postcards,
// the timetable) are the pencil box's own for now.
//
// 白's box, an egg carton, lies open here too (`kind`): the same parts in the same places doing the same things, drawn
// as a carton of paper pulp (IceArt's parts draw EggArt's under an egg carton). What differs is said where it does:
// a thing sits in its cup a little askew with its shadow under it, nothing round it; a cup whose thing has not come
// has its shape pressed into its floor and no words (a touch says what it is and when it comes); one that is on the
// lid leaves a paler place and a small tag; the lid is not seen through; the postcards lie between four corners of
// paper, the photos and notes under an elastic cord; strips of paper for lucky stars lie on the board's bare part; a
// post of pulp stands where four cups meet; the mirror is a plain one held by two tabs; the keys are 白's.

struct IceTrayOpen: View {
    @ObservedObject var model: ConsoleAppModel
    @ObservedObject private var store = PencilBoxStore.shared
    @ObservedObject private var tin = TinBoxStore.shared
    @ObservedObject private var hand = PencilHandFont.shared
    @ObservedObject private var drafts = PencilDrafts.shared
    /// The pencil box's style: the timetable's printed lessons are its (the same timetable in every look).
    @AppStorage(PencilBoxLook.key) private var lookID = PencilBoxLook.standard.id
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The tray that shows (the top one first), and which way the last change went.
    @State private var tray = 0
    @State private var trayDown = true
    /// The page of one's own photos and notes, and which way the last turn went.
    @State private var page = 0
    @State private var pageForward = true
    /// The postcard on top of the pile, and which way the pile last turned.
    @State private var cardIndex = 0
    @State private var cardForward = true
    @State private var sheet: PencilSheet?
    @State private var mirrorOpen = false
    /// One's own in the order they were there while the box is open (one put on the lid or taken off keeps its
    /// place; what is new goes at the end).
    @State private var order: [UUID] = []
    /// The old everyday things playing (touched: PencilPlay), and since when.
    @State private var played: [PencilThing: Date] = [:]
    /// 12-15: the things touched in this visit: not new again before the box is shut (tin.seenAll then).
    @State private var handledNew: Set<PencilThing> = []
    /// Cubes on their way out of their wells (pushed up, then frozen onto the lid).
    @State private var popping: Set<PencilThing> = []
    /// The hinge's key, bumped when something goes onto the lid.
    @State private var keyBump = false
    /// A phone has no cover: the lid shut here, the way a cover would show it.
    @State private var lidShut = false
    /// The hinge's key is there (IceTrayLayout.closes: not on the iPhone Duo open, where shutting the Duo shuts the
    /// lid): the keys stop at it only then.
    @State private var hingeKey = true
    /// The tray's wells lie two across and four down (held across, IceTrayPose.across): the keys go through them
    /// that way.
    @State private var wellsInTwo = false
    /// The box's looks beside the shut lid.
    @State private var lidLooks = false
    /// The tray's own look: its wells' and cubes' shape, its frost's tint.
    @AppStorage(IceTrayLook.key) private var iceLookID = IceTrayLook.standard.id
    @AppStorage(IceTrayLook.eggKey) private var eggLookID = IceTrayLook.standard.id
    @State private var swapping: UUID?
    @State private var draftBox = UUID()
    private let kind: BoxKind
    /// (12-17) Whether the key at the foot leads back to the library, or to the menu the box was opened from.
    private let toLibrary: Bool
    /// Whether what this look's box is has still to be said (the first time in it on a new console: OnceHint).
    @State private var firstWordsDue: Bool
    private static let perPage = 2

    init(model: ConsoleAppModel, kind: BoxKind = .iceTray, toLibrary: Bool = true) {
        _model = ObservedObject(wrappedValue: model)
        self.kind = kind
        self.toLibrary = toLibrary
        _firstWordsDue = State(initialValue: !OnceHint.seen(Self.firstWordsName(kind)))
    }

    private var look: PencilBoxLook { PencilBoxLook(id: lookID) }
    private var iceLook: IceTrayLook { IceTrayLook(id: kind == .eggCarton ? eggLookID : iceLookID) }
    /// The wells' and cubes' shape: the look's; an egg carton's cups, nearly round.
    private var cubeShape: IceCubeShape { kind == .eggCarton ? IceCubeShape(.square, corner: EggArt.cupCorner) : IceCubeShape(iceLook.shape) }
    private var ink: Color { kind == .eggCarton ? EggArt.ink : IceArt.ink }
    private var soft: Color { kind == .eggCarton ? EggArt.soft : IceArt.soft }
    /// What shadows and fine lines are made of: the ice tray's navy; 白 has only black.
    private var shade: Color { kind == .eggCarton ? Color.black : IceArt.navy }
    /// The words under the mirror: the ice tray's is wiped and frosts again, the egg carton's is a plain one.
    private var mirrorSays: String {
        if kind == .eggCarton { return mirrorOpen ? String(localized: "镜子 · 点一下合上") : String(localized: "镜子 · 点一下") }
        return mirrorOpen ? String(localized: "镜子 · 点一下结霜") : String(localized: "镜子 · 擦一下")
    }
    private var own: [PencilPiece] {
        let all = (store.tray + store.lid).filter(\.isOwn)
        var byID: [UUID: PencilPiece] = [:]
        for piece in all { byID[piece.id] = piece }
        let known = Set(order)
        return order.compactMap { byID[$0] } + all.filter { !known.contains($0.id) }
    }
    /// One's own photos and notes (the shallow tray), and the postcards (the slot).
    private var tucked: [PencilPiece] { own.filter { $0.kind != .postcard } }
    private var cards: [PencilPiece] { own.filter { $0.kind == .postcard } }
    /// The postcards still in the box (one on the lid has left the pile).
    private var pile: [PencilPiece] {
        let out = Set(store.lid.map(\.id))
        return cards.filter { !out.contains($0.id) }
    }
    private var shownCard: Int { cardIndex >= 0 && cardIndex < pile.count ? cardIndex : 0 }
    private var pages: Int { PencilOpenLayout.pages(own: tucked.count, perPage: Self.perPage) }
    private var shownPage: Int { min(page, pages - 1) }
    /// The wells of the tray that shows whose things the box has.
    private var gathered: Int { PencilOpenLayout.things(layer: tray).filter { $0.contains { store.has($0) } }.count }

    var body: some View {
        register()
        return GeometryReader { safeProxy in
            let insets = Self.insets(safeProxy.safeAreaInsets)
            GeometryReader { proxy in
                let layout = IceTrayLayout.calculate(size: proxy.size, insets: insets, fold: DeviceFoldRegions.read(proxy)?.division)
                ZStack(alignment: .topLeading) {
                    IceArt.Ground().accessibilityHidden(true)
                    if lidShut {
                        shutLid(layout, bottom: insets.bottom)
                    } else {
                        open(layout)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .onChange(of: layout.closes, initial: true) { _, closes in if hingeKey != closes { hingeKey = closes } }
                .onChange(of: layout.pose == .across, initial: true) { _, two in if wellsInTwo != two { wellsInTwo = two } }
            }
            .ignoresSafeArea()
        }
        .environment(\.icePalette, IceArt.Palette(iceLook.tint, in: kind))
        .environment(\.boxKind, kind)
        .environment(\.colorScheme, .light)
        // (a sheet does not see what is set for the view under it: its box is given to it, for the words that name
        // the lid)
        .sheet(item: $sheet) { which in sheetView(which).environment(\.boxKind, kind) }
        .onAppear {
            hand.ensure(.notes)
            if order.isEmpty { order = own.map(\.id) }
            // (a postcard that has just come is the one on top of the pile)
            if let fresh = pile.firstIndex(where: { piece in piece.scene.map { store.freshPostcards.contains($0) } ?? false }) { cardIndex = fresh }
            drafts.arrive(draftBox)
        }
        .onChange(of: (store.tray + store.lid).filter(\.isOwn).map(\.id)) { _, ids in
            let known = Set(order)
            order += ids.filter { !known.contains($0) }
        }
        .onChange(of: store.lid.count) { before, now in
            guard now > before else { return }
            withAnimation(.spring(response: 0.22, dampingFraction: 0.5)) { keyBump = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { withAnimation(.easeOut(duration: 0.18)) { keyBump = false } }
        }
        .onChange(of: lidShut) { _, shut in if shut { mirrorOpen = false } else { lidLooks = false } }
        .onDisappear { tin.seenAll(); store.seenPostcards(); mirrorOpen = false; drafts.leave(draftBox) }
        .task(id: drafts.waiting(for: draftBox, timetable: true)) { await reopenDraft() }
    }

    /// The display's safe area (the island, the home indicator; held across, the island's side too); read from the
    /// window when the views were given none.
    private static func insets(_ edges: EdgeInsets) -> IceTrayInsets {
        var insets = IceTrayInsets(top: Double(edges.top), left: Double(edges.leading), bottom: Double(edges.bottom), right: Double(edges.trailing))
        #if os(iOS)
        // (12-16: the app's own window scene, the one in front first: never a key window of another scene's)
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.filter { $0.session.role == .windowApplication }
        if insets == IceTrayInsets(),
           let window = scenes.first(where: { $0.activationState == .foregroundActive })?.keyWindow ?? scenes.compactMap(\.keyWindow).first {
            let e = window.safeAreaInsets
            insets = IceTrayInsets(top: Double(e.top), left: Double(e.left), bottom: Double(e.bottom), right: Double(e.right))
        }
        #endif
        return insets
    }

    // MARK: Open

    /// Each part its own AnyView: one view type for the whole box would have a very long name (as PencilBoxOpen's
    /// had: the runtime reads such names on the main thread's stack).
    private func open(_ layout: IceTrayLayout) -> AnyView {
        AnyView(ZStack(alignment: .topLeading) {
            AnyView(board(layout))
            AnyView(timetable(layout))
            AnyView(cardSlot(layout))
            AnyView(mirror(layout))
            AnyView(sheets(layout))
            AnyView(hinge(layout))
            AnyView(trayView(layout))
            AnyView(foot(layout))
            AnyView(firstWords(layout))
            AnyView(toast(layout))
            if let id = swapping, let piece = store.piece(id) {
                PencilPhotoSwap(piece: piece, target: piece.kind == .postcard ? .cardFront : .photo) { withAnimation(.easeOut(duration: 0.15)) { swapping = nil } }
                    .frame(width: layout.size.width, height: layout.size.height)
            }
        })
    }

    /// The lid's inside: the frosted board, and through it, faintly and the other way round, what is on its outside.
    private func board(_ layout: IceTrayLayout) -> some View {
        let r = layout.lid, k = layout.k
        let shape = RoundedRectangle(cornerRadius: 28 * k, style: .continuous)
        return ZStack(alignment: .topLeading) {
            IceArt.Board(shape: shape)
                .frame(width: r.width, height: r.height)
                .position(x: r.midX, y: r.midY)
            if kind != .eggCarton {
                seeThrough(layout)
                    .frame(width: r.width, height: r.height)
                    .clipShape(shape)
                    .position(x: r.midX, y: r.midY)
            } else if Double(layout.bare.height) >= 86, !sayingFirstWords(layout) {
                // (pulp is not seen through: on the board's bare part, where it has room, strips of paper for folding
                // lucky stars with three stars folded, and beside them the maker's mark pressed in; not while the first
                // words stand there, which may reach them when they take two lines)
                let pulp = EggArt.Pulp(iceLook.tint)
                let across = min(Double(layout.bare.width) * 0.62, 230.0), high = across * 62 / 210
                let middle = Double(layout.bare.minY) + max(high / 2 + 6, min(Double(layout.bare.height) * 0.46, Double(layout.bare.height) - high / 2 - 30))
                EggArt.StarStrips()
                    .frame(width: across, height: high)
                    .position(x: Double(layout.bare.minX) + Double(layout.bare.width) * 0.40, y: middle)
                EggArt.Mark(size: 13 * k, tone: pulp.main.mixed(pulp.shade, 0.06).color)
                    .position(x: Double(layout.bare.minX) + Double(layout.bare.width) * 0.855, y: middle)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    private func seeThrough(_ layout: IceTrayLayout) -> some View {
        let r = layout.lid
        let u = Double(r.width) / PencilArt.lid.width
        let h = PencilArt.lid.height * u
        let look = iceLook
        return ZStack(alignment: .topLeading) {
            ForEach(store.lid.sorted { $0.z < $1.z }) { piece in
                IceArt.FrozenPiece(piece: piece, u: u, scale: piece.scale, look: look, lift: 0)
                    .rotationEffect(.radians(piece.angle))
                    .position(x: piece.x * Double(r.width), y: piece.y * h)
            }
        }
        .frame(width: r.width, height: h, alignment: .topLeading)
        .scaleEffect(x: -1, y: 1)
        .compositingGroup()
        .blur(radius: 6 * layout.k)
        .opacity(0.3)
        .frame(width: r.width, height: r.height, alignment: .top)
    }

    private func timetable(_ layout: IceTrayLayout) -> some View {
        let r = layout.timetable, s = layout.lidScale
        let cells = PencilTimetable.whole(store.lessons(in: look.style))
        let shape = RoundedRectangle(cornerRadius: 10 * s, style: .continuous)
        return Button { model.focus = "pencil.timetable"; ConsoleSounds.shared.play(.select); sheet = .timetable } label: {
            IceArt.TimetableCard(cells: cells, s: s, hand: { hand.font(.notes, size: CGFloat($0)) })
                .frame(width: r.width, height: r.height)
                .contentShape(shape)
                .overlay { if model.focusKeyed, model.focus == "pencil.timetable" { IceArt.CursorGlow(shape: shape) } }
        }
        .buttonStyle(MenuPressStyle())
        .position(x: r.midX, y: r.midY)
        .accessibilityLabel(Text("课程表"))
        // (12-16: the count in words, not a fraction)
        .accessibilityValue(Text("写了 \(cells.filter { !$0.isEmpty }.count) 格，共 \(PencilTimetable.count) 格"))
        .accessibilityIdentifier("app.pencil.timetable")
    }

    // MARK: The postcards' slot

    /// The postcards in their slot: a pile, the one on top showing whole, the edges of the next two behind it. A
    /// swipe up turns to the next (after the last, the first), down to the one before; a tap freezes the one on top
    /// onto the lid and the next shows; pressed long, its menu.
    private func cardSlot(_ layout: IceTrayLayout) -> some View {
        let r = layout.cards, s = layout.lidScale
        let all = pile, index = shownCard
        let top = all.isEmpty ? nil : all[index]
        let under: [PencilPiece] = all.count < 2 ? [] : (1...min(2, all.count - 1)).reversed().map { all[PencilCardSlot.turned(index, by: $0, count: all.count)] }
        let room = CGSize(width: Double(r.width) - 26 * s, height: Double(r.height) - 40 * s)
        let middle = CGPoint(x: r.midX, y: Double(r.minY) + 12 * s + Double(room.height) / 2)
        let lie: [(dx: Double, dy: Double, turn: Double)] = [(-5, -8, -2.4), (4, -4.5, 1.8)]
        let rise = Double(r.height) * 0.6
        return ZStack(alignment: .topLeading) {
            IceArt.Hollow(shape: RoundedRectangle(cornerRadius: 16 * s, style: .continuous))
                .frame(width: r.width, height: r.height)
                .position(x: r.midX, y: r.midY)
                .accessibilityHidden(true)
            if kind == .eggCarton {
                // (the carton holds its postcards between four corners of paper, over the one on top: about the card
                // itself, which is smaller than its picture; while it holds none, a card's shape pressed into the pulp)
                let cu = Self.fit(PencilCard.size, in: room)
                let face = CGSize(width: Double(PencilCard.face.width) * cu, height: Double(PencilCard.face.height) * cu)
                if top == nil {
                    EggArt.CardPlace(pulp: EggArt.Pulp(iceLook.tint)).equatable()
                        .frame(width: face.width, height: face.height)
                        .position(middle)
                }
                EggArt.Corners(leg: 11 * s)
                    .frame(width: Double(face.width) + 4 * s, height: Double(face.height) + 4 * s)
                    .position(middle)
                    .zIndex(2)
            }
            if let top {
                let u = Self.fit(top.art.size, in: room)
                ForEach(Array(under.enumerated()), id: \.element.id) { place, piece in
                    let at = lie[lie.count - under.count + place]
                    PencilPieceView(piece: piece, u: u, scale: 1, layer: .face, magnets: false)
                        .brightness(-0.04)
                        .rotationEffect(.degrees(at.turn))
                        .position(x: Double(middle.x) + at.dx * s, y: Double(middle.y) + at.dy * s)
                        .accessibilityHidden(true)
                }
                ownPiece(top, at: middle, u: u, s: s)
                    // (12-16: VoiceOver turns the pile as a swipe up or down does)
                    .accessibilityAction(named: Text("下一张")) { turnCard(1) }
                    .accessibilityAction(named: Text("上一张")) { turnCard(-1) }
                    .id(top.id)
                    .zIndex(1)
                    .transition(cardForward
                        ? .asymmetric(insertion: .opacity, removal: .offset(y: -rise).combined(with: .opacity))
                        : .asymmetric(insertion: .offset(y: -rise).combined(with: .opacity), removal: .opacity))
            } else if kind == .eggCarton {
                // (the carton's empty place is a card's shape pressed in: what it is for is said under it, where the
                // count is; when its cards are all on the lid, that is said in the place, small)
                if !cards.isEmpty {
                    Text(verbatim: kind.allOnLid)
                        .font(.system(size: 11)).foregroundStyle(soft)
                        .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center)
                        .frame(width: max(40, Double(PencilCard.face.width) * Self.fit(PencilCard.size, in: room) - 12))
                        .position(middle)
                        .allowsHitTesting(false)
                }
            } else {
                Text(verbatim: cards.isEmpty ? String(localized: "明信片放在这里") : kind.allOnLid)
                    .font(.system(size: 12)).foregroundStyle(soft)
                    .position(middle)
                    .allowsHitTesting(false)
            }
            // (the egg carton with no postcard at all: what the place is for, where the count would say none)
            let wordless = kind == .eggCarton && cards.isEmpty
            Text(verbatim: wordless ? String(localized: "明信片放在这里") : String(localized: "明信片 · \(all.count) 张"))
                .font(.system(size: max(12, kind == .eggCarton ? 12.5 * s : 14 * s), weight: kind == .eggCarton ? .medium : .semibold))
                .foregroundStyle(kind == .eggCarton ? soft : ink)
                .position(x: r.midX, y: Double(r.maxY) - 14 * s)
                .allowsHitTesting(false)
        }
        .animation(.easeOut(duration: 0.24), value: all.map(\.id))
        .highPriorityGesture(DragGesture(minimumDistance: 16).onEnded { value in
            let dx = value.translation.width, dy = value.translation.height
            guard r.insetBy(dx: -8, dy: -8).contains(value.startLocation), abs(dy) > 26, abs(dy) > abs(dx) * 1.3 else { return }
            turnCard(dy < 0 ? 1 : -1)
        })
    }
    /// Points of a picture to screen points so that it fits `room`.
    private static func fit(_ size: CGSize, in room: CGSize) -> Double {
        min(Double(room.width) / max(1, Double(size.width)), Double(room.height) / max(1, Double(size.height)))
    }

    // MARK: The mirror

    private func mirror(_ layout: IceTrayLayout) -> some View {
        let r = layout.mirror, s = layout.lidScale
        return ZStack(alignment: .topLeading) {
            IceMirror(open: $mirrorOpen, lit: model.focusKeyed && model.focus == "pencil.mirror")
                .frame(width: r.width, height: r.height)
                .position(x: r.midX, y: r.midY)
            Text(verbatim: mirrorSays)
                .font(.system(size: max(12, 14 * s), weight: .medium)).foregroundStyle(soft)
                .fixedSize()
                .position(layout.mirrorWords)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // MARK: One's own photos and notes

    /// The shallow tray: one's own photos and notes, each in a thin sheet of ice, two to a page. A swipe across it
    /// turns the page, a tap on the dots too (after the last, the first).
    private func sheets(_ layout: IceTrayLayout) -> some View {
        let r = layout.sheets, s = layout.lidScale
        let all = tucked, count = pages, shown = shownPage
        let pieces = Array(all[PencilOpenLayout.onPage(shown, own: all.count, perPage: Self.perPage)])
        let slide = 60 * s
        return ZStack(alignment: .topLeading) {
            IceArt.Hollow(shape: RoundedRectangle(cornerRadius: 16 * s, style: .continuous))
                .frame(width: r.width, height: r.height)
                .position(x: r.midX, y: r.midY)
                .accessibilityHidden(true)
            ZStack(alignment: .topLeading) {
                ForEach(Array(pieces.enumerated()), id: \.element.id) { index, piece in
                    ownSheet(piece, in: layout.sheetSlots[min(index, layout.sheetSlots.count - 1)], s: s,
                             turn: kind == .eggCarton ? (index % 2 == 0 ? 3.2 : -2.6) : 0)
                }
            }
            .id(shown)
            .transition(.asymmetric(insertion: .offset(x: pageForward ? slide : -slide).combined(with: .opacity),
                                    removal: .offset(x: pageForward ? -slide : slide).combined(with: .opacity)))
            if kind == .eggCarton {
                EggArt.Cord()
                    .frame(width: Double(r.width) + 4 * s, height: 14)
                    .position(x: r.midX, y: Double(r.minY) + Double(r.height) * 0.60)
            }
            if all.isEmpty {
                Text(verbatim: kind.ownHint).font(.system(size: 12)).foregroundStyle(soft)
                    .position(x: r.midX, y: r.midY)
                    .allowsHitTesting(false)
            }
            if count > 1 {
                Button { model.focus = "pencil.pages"; turnPage(1, around: true) } label: {
                    HStack(spacing: 6) {
                        ForEach(0..<count, id: \.self) { index in
                            Circle().fill(ink.opacity(index == shown ? 0.85 : 0.25))
                                .frame(width: index == shown ? 7 : 6, height: index == shown ? 7 : 6)
                        }
                    }
                    .padding(.horizontal, 12).frame(height: 30)
                    .contentShape(Rectangle())
                    .overlay { if model.focusKeyed, model.focus == "pencil.pages" { IceArt.CursorGlow(shape: Capsule()) } }
                }
                .buttonStyle(MenuPressStyle())
                .position(layout.dots)
                .accessibilityLabel(Text("照片和便条"))
                .accessibilityValue(Text("第 \(shown + 1) 页，共 \(count) 页"))
                .accessibilityIdentifier("app.pencil.pages")
            }
        }
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { value in
            let dx = value.translation.width, dy = value.translation.height
            guard r.insetBy(dx: -10, dy: -10).contains(value.startLocation), abs(dx) > 44, abs(dx) > abs(dy) * 1.6 else { return }
            turnPage(dx < 0 ? 1 : -1)
        })
    }

    /// One's own photo or note in its sheet of ice, or, while it is on the lid, its place drawn round. `turn`: how
    /// far askew it lies (the egg carton's, under their cord).
    private func ownSheet(_ piece: PencilPiece, in slot: CGRect, s: Double, turn: Double = 0) -> some View {
        let room = CGSize(width: Double(slot.width) - 12 * s, height: Double(slot.height) - 12 * s)
        let u = Self.fit(piece.art.size, in: room) * 1.06
        return ownPiece(piece, at: CGPoint(x: slot.midX, y: slot.midY), u: u, s: s, sheet: slot.size, turn: turn)
    }

    /// One's own photo, note or postcard: a tap freezes it onto the lid (or, on the lid, brings it back); pressed
    /// long, its menu. In a sheet of ice when `sheet` is its size.
    private func ownPiece(_ piece: PencilPiece, at point: CGPoint, u: Double, s: Double, sheet: CGSize? = nil, turn: Double = 0) -> some View {
        let onLid = store.lid.contains { $0.id == piece.id }
        let entry = PencilEntry.own(piece.id)
        let art = piece.art
        let w = sheet.map { Double($0.width) } ?? Double(art.size.width) * u
        let h = sheet.map { Double($0.height) } ?? Double(art.size.height) * u
        let shape = RoundedRectangle(cornerRadius: 9 * s, style: .continuous)
        return Button { if onLid { takeOff(entry) } else { stick(entry) } } label: {
            ZStack {
                if onLid, kind == .eggCarton {
                    // (the carton: the paler place it left on the pulp, and a small tag)
                    shape.fill(EggArt.Pulp(iceLook.tint).light.opacity(0.5)).padding(7 * s).blur(radius: 1)
                    EggArt.Tag(text: kind.onLidCaption)
                } else if onLid {
                    shape.strokeBorder(soft.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                    Text(verbatim: kind.onLidCaption).font(.system(size: 11, weight: .medium)).foregroundStyle(soft)
                } else if sheet != nil {
                    IceArt.Sheet(s: s) { PencilPieceView(piece: piece, u: u, scale: 1, layer: .face, magnets: false) }
                } else {
                    PencilPieceView(piece: piece, u: u, scale: 1, layer: .face, magnets: false)
                }
                if !onLid, let scene = piece.scene, piece.kind == .postcard, store.freshPostcards.contains(scene) {
                    IceArt.NewMark().offset(x: w * 0.42, y: -h * 0.4)
                }
            }
            .frame(width: w, height: h)
            .rotationEffect(.degrees(turn))
            .contentShape(shape)
            .overlay { if model.focusKeyed, model.focus == entry.id { IceArt.CursorGlow(shape: shape) } }
        }
        .buttonStyle(MenuPressStyle())
        .contextMenu {
            if onLid {
                Button { takeOff(entry) } label: { Label(kind.backAction, systemImage: "tray.and.arrow.down") }
            } else {
                Button { stick(entry) } label: { Label(kind.stickAction, systemImage: "pin") }
            }
            if piece.kind == .note {
                Button { self.sheet = .write(piece.id) } label: { Label("写字", systemImage: "pencil.line") }
            }
            if piece.kind == .photo {
                Button { withAnimation(.easeOut(duration: 0.15)) { swapping = piece.id } } label: { Label("换一张", systemImage: "photo.on.rectangle.angled") }
            }
            if piece.kind == .postcard {
                Button { withAnimation(.easeOut(duration: 0.15)) { swapping = piece.id } } label: { Label("换照片", systemImage: "photo.on.rectangle.angled") }
                if piece.ownFront == true, !piece.isMadeCard {
                    Button { store.clearCardFront(piece.id) } label: { Label("换回原来的风景", systemImage: "arrow.uturn.backward") }
                }
                Button { self.sheet = .card(piece.id) } label: { Label("写背面", systemImage: "pencil.line") }
                if piece.isMadeCard {
                    Button(role: .destructive) { discard(piece.id) } label: { Label("扔掉", systemImage: "trash") }
                }
            } else {
                Button(role: .destructive) { discard(piece.id) } label: { Label("扔掉", systemImage: "trash") }
            }
        }
        .position(point)
        .accessibilityLabel(Text(verbatim: title(piece)))
        .accessibilityValue(Text(verbatim: onLid ? kind.onLid : kind.inBox))
        .accessibilityIdentifier("app.\(entry.id)")
    }

    // MARK: The hinge

    private func hinge(_ layout: IceTrayLayout) -> some View {
        let key = layout.closeKey
        let count = store.lid.count
        let shape = Capsule()
        return ZStack(alignment: .topLeading) {
            ForEach(0..<layout.knuckles.count, id: \.self) { index in
                let r = layout.knuckles[index]
                IceArt.Board(shape: Capsule(), lift: 0.3)
                    .frame(width: r.width, height: r.height)
                    .position(x: r.midX, y: r.midY)
                    .accessibilityHidden(true)
            }
            if layout.closes {
                Button { model.focus = "pencil.lid"; shut() } label: {
                    HStack(spacing: 6) {
                        // held across, a round key between the pages: the lid comes over from the left
                        Image(systemName: layout.pose == .across ? "chevron.right" : "chevron.down").font(.system(size: 13, weight: .semibold)).accessibilityHidden(true)
                        if Double(key.width) > 90 { Text(verbatim: kind.close).font(.system(size: 16, weight: .semibold)) }
                    }
                    .foregroundStyle(ink)
                    .frame(width: key.width, height: key.height)
                    .background { IceArt.KeyFace(shape: shape) }
                    .overlay(alignment: .topTrailing) {
                        if count > 0 {
                            Text(verbatim: "\(count)").font(.system(size: 13, weight: .bold)).foregroundStyle(kind == .eggCarton ? EggArt.stickerInk : IceArt.accent)
                                .frame(minWidth: 22, minHeight: 22)
                                .background(Circle().fill(kind == .eggCarton ? EggArt.sticker : Color.white)
                                    .shadow(color: (kind == .eggCarton ? EggArt.shadow : shade).opacity(kind == .eggCarton ? 0.28 : 0.18), radius: kind == .eggCarton ? 1 : 3, x: 0, y: 1.5))
                                .rotationEffect(.degrees(kind == .eggCarton ? -8 : 0))
                                .scaleEffect(keyBump ? 1.25 : 1)
                                .offset(x: 6, y: -9)
                        }
                    }
                    .overlay { if model.focusKeyed, model.focus == "pencil.lid" { IceArt.CursorGlow(shape: shape) } }
                    .padding(.vertical, max(0, (IceTrayLayout.touch - Double(key.height)) / 2))
                    .contentShape(Rectangle())
                }
                .buttonStyle(MenuPressStyle())
                .position(x: key.midX, y: key.midY)
                .accessibilityLabel(Text(verbatim: kind.close))
                .accessibilityValue(Text(verbatim: kind.onLidCount(count)))
                .accessibilityIdentifier("app.pencil.lid")
            }
        }
    }

    // MARK: The tray

    private func trayView(_ layout: IceTrayLayout) -> some View {
        let r = layout.tray, k = layout.k
        return ZStack(alignment: .topLeading) {
            ForEach(Array(layout.trayEdges.enumerated().reversed()), id: \.offset) { _, edge in
                IceArt.TrayEdge(shape: RoundedRectangle(cornerRadius: 22 * k, style: .continuous))
                    .frame(width: edge.width, height: edge.height)
                    .position(x: edge.midX, y: edge.midY)
                    .accessibilityHidden(true)
            }
            IceArt.Tray(shape: RoundedRectangle(cornerRadius: 26 * k, style: .continuous))
                .frame(width: r.width, height: r.height)
                .position(x: r.midX, y: r.midY)
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: kind.title))
                // (12-16: the count in words, not a fraction)
                .accessibilityValue(Text("已收集 \(gathered) 件，共 \(PencilOpenLayout.things(layer: tray).count) 件"))
                .accessibilityIdentifier("pencil-box-open")
            ZStack(alignment: .topLeading) {
                ForEach(0..<layout.wells.count, id: \.self) { index in AnyView(well(layout, index)) }
            }
            .id(tray)
            .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.97)),
                                    removal: .opacity.combined(with: .offset(y: (trayDown ? -24 : 24) * k))))
            if kind == .eggCarton {
                ForEach(Array(EggArt.posts(among: layout.wells).enumerated()), id: \.offset) { index, point in
                    EggArt.Post(place: index)
                        .frame(width: 44 * k, height: 44 * k)
                        .position(point)
                }
            }
        }
    }

    @ViewBuilder private func well(_ layout: IceTrayLayout, _ index: Int) -> some View {
        let rect = layout.wells[index], k = layout.k
        let things = PencilOpenLayout.things(layer: tray)[index]
        // (the egg carton's things lie in the cup itself: a low wide well, held across, keeps its cup in its middle)
        let room = kind == .eggCarton ? EggArt.room(in: rect) : rect
        IceArt.Cell(shape: cubeShape, place: index)
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
            .accessibilityHidden(true)
        if let first = things.first, !things.contains(where: { store.has($0) }), let source = first.source {
            water(rect, title: first.title(in: kind), source: source, things: things, k: k)
        } else {
            let size = Self.cubeSize(things.count, in: room)
            // (two or three cubes sharing a well are each smaller than a touch: the 44 points round a cube are its
            // own, but never over a neighbour's face — they lie under every cube of the well)
            let small = things.count > 1 && size < IceTrayLayout.touch
            if small {
                ForEach(Array(things.enumerated()), id: \.element) { place, thing in
                    if store.has(thing) { cubeReach(thing, at: Self.spot(place, of: things.count, in: room)) }
                }
            }
            ForEach(Array(things.enumerated()), id: \.element) { place, thing in
                if store.has(thing) {
                    cube(thing, at: Self.spot(place, of: things.count, in: room), size: size, k: k, reach: !small)
                }
            }
            // (12-15: a well of two or three things too, once all it has are on the lid: it read as a well whose things
            // are still to come; there the words lie on a little frost of their own, over the prints)
            if allOnLid(things) {
                if kind == .eggCarton {
                    EggArt.Tag(text: kind.onLidCaption)
                        .position(x: Double(rect.midX), y: Double(rect.minY) + Double(rect.height) * 0.80)
                } else {
                    Text(verbatim: kind.onLidCaption).font(.system(size: 11, weight: .medium)).foregroundStyle(soft)
                        .padding(.horizontal, things.count > 1 ? 5 : 0).padding(.vertical, things.count > 1 ? 1.5 : 0)
                        .background { if things.count > 1 { Capsule().fill(Color.white.opacity(0.72)) } }
                        .position(x: rect.midX, y: Double(rect.maxY) - 11 * k)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
    }
    /// How big a cube is: one to a well nearly fills it; two or three share it.
    private static func cubeSize(_ count: Int, in rect: CGRect) -> Double {
        let side = min(Double(rect.width), Double(rect.height))
        switch count {
        case 1: return side * 0.80
        case 2: return side * 0.50
        default: return side * 0.44
        }
    }
    /// Where the cubes of a well lie (one in the middle; two across it from corner to corner; three about it).
    private static func spot(_ place: Int, of count: Int, in rect: CGRect) -> CGPoint {
        let w = Double(rect.width), h = Double(rect.height), x0 = Double(rect.minX), y0 = Double(rect.minY)
        let at: (Double, Double)
        switch (count, place) {
        case (1, _): at = (0.5, 0.47)
        case (2, 0): at = (0.33, 0.32)
        case (2, _): at = (0.67, 0.66)
        case (_, 0): at = (0.30, 0.28)
        case (_, 1): at = (0.71, 0.42)
        default: at = (0.40, 0.74)
        }
        return CGPoint(x: x0 + w * at.0, y: y0 + h * at.1)
    }

    /// The touch round a small cube (44 points), where the cube itself takes only its own face.
    private func cubeReach(_ thing: PencilThing, at point: CGPoint) -> some View {
        Color.clear
            .frame(width: IceTrayLayout.touch, height: IceTrayLayout.touch)
            .contentShape(Rectangle())
            .onTapGesture { if store.onLid(thing) { takeOff(.thing(thing)) } else { touch(thing) } }
            .position(point)
            .accessibilityHidden(true)
    }

    /// One of the box's things frozen in its cube; on the lid, the print its cube left. `reach`: its touch is 44
    /// points at least (else its own face: cubeReach lies under it).
    private func cube(_ thing: PencilThing, at point: CGPoint, size: Double, k: Double, reach: Bool = true) -> some View {
        let onLid = store.onLid(thing)
        let hit = reach ? max(size, IceTrayLayout.touch) : size
        let entry = PencilEntry.thing(thing)
        let going = popping.contains(thing)
        let shape = cubeShape
        return Button { if onLid { takeOff(entry) } else { touch(thing) } } label: {
            ZStack {
                if onLid, kind == .eggCarton {
                    thingShape(thing, fit: size * 0.94, pressed: false)
                } else if onLid {
                    IceArt.Print(shape: shape).frame(width: size * 0.92, height: size * 0.92)
                } else {
                    IceArt.Cube(shape: shape, size: size) { thingFace(thing, fit: size * (kind == .eggCarton ? 0.94 : 0.78)) }
                        .frame(width: size, height: size)
                    if isNew(thing) { IceArt.NewMark().offset(x: size * 0.4, y: -size * 0.4) }
                }
            }
            .frame(width: hit, height: hit)
            .contentShape(Rectangle())
            .overlay { if model.focusKeyed, model.focus == entry.id { IceArt.CursorGlow(shape: shape).frame(width: size, height: size) } }
            .scaleEffect(going ? 1.08 : 1)
            .offset(y: going ? -12 * k : 0)
            .opacity(going ? 0 : 1)
        }
        .buttonStyle(MenuPressStyle())
        .contextMenu {
            Text(verbatim: words(thing))
            if onLid {
                Button { takeOff(entry) } label: { Label(kind.backAction, systemImage: "tray.and.arrow.down") }
            } else {
                Button { stick(entry) } label: { Label(kind.stickAction, systemImage: "pin") }
            }
        }
        .position(point)
        .accessibilityLabel(Text(verbatim: thing.title(in: kind)))
        .accessibilityValue(Text(verbatim: onLid ? kind.onLid : kind.inBox))
        .accessibilityIdentifier("app.\(entry.id)")
    }
    /// A thing's picture, made to fit a square of `fit` points (its picture has room round it for its shadow).
    private func thingFace(_ thing: PencilThing, fit: Double) -> some View {
        let art = thing.art(in: kind)
        let u = fit / max(1, max(Double(art.size.width), Double(art.size.height))) * 1.1
        let w = Double(art.size.width) * u, h = Double(art.size.height) * u
        return ZStack {
            // (in a cup of the egg carton nothing is round it: its own shadow lies under it, as on a lid)
            if kind == .eggCarton {
                PencilImages.image(art.shadowFile).resizable()
                    .offset(x: Double(art.shadow.width) * u * 0.8, y: Double(art.shadow.height) * u * 0.8)
                    .opacity(0.7)
            }
            if thing.play(in: kind) != nil {
                PencilThingFace(thing: thing, k: u, played: played[thing])
            } else {
                PencilImages.image(art.file).resizable()
            }
            if thing == .calendar { PencilCalendarPage(k: u) }
        }
        .frame(width: w, height: h)
        // (in a cup of the egg carton it lies as a hand put it there, a little askew)
        .rotationEffect(.degrees(kind == .eggCarton ? EggArt.lean(thing.rawValue) : 0))
    }
    /// A thing's shape as the carton's pulp keeps it: pressed into a cup's floor (a thing still to come), or the paler
    /// place it left (a thing that is on the lid); as large and as askew as the thing itself lies there.
    private func thingShape(_ thing: PencilThing, fit: Double, pressed: Bool) -> some View {
        let art = thing.art(in: kind)
        let u = fit / max(1, max(Double(art.size.width), Double(art.size.height))) * 1.1
        let w = Double(art.size.width) * u, h = Double(art.size.height) * u
        let picture = PencilImages.image(art.file)
        return Group {
            if pressed {
                EggArt.Pressed(picture: picture, width: w, height: h)
            } else {
                EggArt.Trace(picture: picture, width: w, height: h)
            }
        }
        .rotationEffect(.degrees(EggArt.lean(thing.rawValue)))
    }

    /// A thing still to come, seen in the water of its well: its shape, faint and soft, as large as it will be in its
    /// cube.
    private func sunk(_ thing: PencilThing, fit: Double) -> some View {
        let art = thing.art(in: kind)
        let u = fit / max(1, max(Double(art.size.width), Double(art.size.height))) * 1.1
        return PencilImages.image(art.file).renderingMode(.template).resizable()
            .foregroundStyle(shade.opacity(0.09))
            .frame(width: Double(art.size.width) * u, height: Double(art.size.height) * u)
            .blur(radius: 1.0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// A well whose thing has not come yet: water still to freeze, the shape of what is to come faint in it. A cup of
    /// the egg carton has no water: the shape pressed into its floor. No words in either (its name and how far off it
    /// is, in six wells of eight, read as a list): a touch says what it is and when it comes.
    private func water(_ rect: CGRect, title: String, source: TinThing, things: [PencilThing], k: Double) -> some View {
        let left = String(localized: "还差 \(max(1, source.games - tin.games)) 张游戏")
        return Button {
            ConsoleHaptics.shared.play(.sliderStop, .press)
            // (its name, and what is said of it: BoxWords shows them on one line or two)
            model.say(BoxWords.named(title, kind.notYet(source.games)))
        } label: {
            ZStack {
                if kind == .eggCarton {
                    // (in the cup itself: a low wide well keeps its cup in its middle)
                    let room = EggArt.room(in: CGRect(origin: .zero, size: rect.size))
                    let size = Self.cubeSize(things.count, in: room)
                    ForEach(Array(things.enumerated()), id: \.element) { place, thing in
                        thingShape(thing, fit: size * 0.9, pressed: true)
                            .position(Self.spot(place, of: things.count, in: room))
                    }
                } else {
                    IceArt.Water(shape: IceCubeShape(iceLook.shape, corner: 0.18))
                        .padding(7 * k)
                    // (what is to come, faint in the water where its cube will lie)
                    let size = Self.cubeSize(things.count, in: rect)
                    ForEach(Array(things.enumerated()), id: \.element) { place, thing in
                        sunk(thing, fit: size * 0.74)
                            .position(Self.spot(place, of: things.count, in: CGRect(origin: .zero, size: rect.size)))
                    }
                }
            }
            .frame(width: rect.width, height: rect.height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(x: rect.midX, y: rect.midY)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(verbatim: left))
    }

    // MARK: The foot

    private func foot(_ layout: IceTrayLayout) -> some View {
        ZStack(alignment: .topLeading) {
            key(layout.back, id: ConsoleAppModel.barLeft) {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.left").font(.system(size: 14, weight: .semibold)).accessibilityHidden(true)
                    // (12-17: 返回 where the key leads back to the menu that opened the box, not to the library;
                    // two Texts, each looked up in the catalogue)
                    let words = toLibrary ? Text("游戏库") : Text("返回")
                    words.font(.system(size: 16, weight: .semibold))
                }
            } run: { model.pop() }
            .accessibilityLabel(toLibrary ? Text("返回游戏库") : Text("返回"))
            ForEach(0..<layout.tabs.count, id: \.self) { index in tab(index, layout.tabs[index]) }
            addKey(layout.adds[0], title: "照片", symbol: "photo", id: "pencil.photo") { sheet = .photos }
            addKey(layout.adds[1], title: "游戏笔记", symbol: "note.text", id: "pencil.notes") { sheet = .pad }
            addKey(layout.adds[2], title: "写便条", symbol: "pencil.line", id: "pencil.write") { sheet = .write(nil) }
            addKey(layout.adds[3], title: "明信片", symbol: "envelope", id: "pencil.card") { sheet = .cards }
        }
    }
    /// A key at the foot: glass, its touch at least 44 points high.
    private func key<Label: View>(_ rect: CGRect, id: String, @ViewBuilder label: () -> Label, run: @escaping () -> Void) -> some View {
        let shape = Capsule()
        return Button { model.focus = id; run() } label: {
            label()
                .foregroundStyle(ink)
                .lineLimit(1).minimumScaleFactor(0.75)
                .frame(width: rect.width, height: rect.height)
                .background { IceArt.KeyFace(shape: shape) }
                .overlay { if model.focusKeyed, model.focus == id { IceArt.CursorGlow(shape: shape) } }
                .padding(.vertical, max(0, (IceTrayLayout.touch - Double(rect.height)) / 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(MenuPressStyle())
        .position(x: rect.midX, y: rect.midY)
        .accessibilityIdentifier(id == ConsoleAppModel.barLeft ? id : "app.\(id)")
    }
    private func addKey(_ rect: CGRect, title: LocalizedStringKey, symbol: String, id: String, run: @escaping () -> Void) -> some View {
        key(rect, id: id) {
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 14, weight: .medium)).accessibilityHidden(true)
                Text(title).font(.system(size: 15, weight: .medium))
            }
        } run: { ConsoleSounds.shared.play(.select); run() }
        .accessibilityLabel(Text(title))
    }
    /// One of the three trays' tabs: the one that shows is white and a little taller.
    private func tab(_ index: Int, _ rect: CGRect) -> some View {
        let on = index == tray
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let names: [LocalizedStringKey] = ["一层", "二层", "三层"]
        return Button { model.focus = "pencil.layer"; showTray(index) } label: {
            Text(names[min(index, names.count - 1)])
                .font(.system(size: on ? 17 : 15, weight: on ? .bold : .medium))
                // (12-16: a tab's name on one line: in English "Layer 2" is about as wide as the tab)
                .lineLimit(1).minimumScaleFactor(0.8)
                .foregroundStyle(on ? ink : soft)
                .frame(width: rect.width, height: Double(rect.height) + (on ? 4 : 0))
                .background {
                    if on { IceArt.KeyFace(shape: shape) } else { shape.fill(shade.opacity(0.05)).overlay(shape.strokeBorder(shade.opacity(0.08), lineWidth: 0.5)) }
                }
                .overlay { if on, model.focusKeyed, model.focus == "pencil.layer" { IceArt.CursorGlow(shape: shape) } }
                .padding(.vertical, max(0, (IceTrayLayout.touch - Double(rect.height)) / 2))
                .contentShape(Rectangle())
        }
        .buttonStyle(MenuPressStyle())
        .position(x: rect.midX, y: Double(rect.midY) - (on ? 2 : 0))
        .accessibilityLabel(Text(names[min(index, names.count - 1)]))
        .accessibilityValue(on ? Text("在这一层") : Text(verbatim: ""))
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("app.pencil.tray.\(index + 1)")
    }

    /// The first words' name among the hints said once on a new console (OnceHint).
    private static func firstWordsName(_ kind: BoxKind) -> String { kind == .eggCarton ? "box-egg-first" : "box-ice-first" }
    /// Whether they are being said: still due, room for them over the board's bare part, none of the box's other
    /// words there.
    private func sayingFirstWords(_ layout: IceTrayLayout) -> Bool {
        firstWordsDue && model.toast == nil && Double(layout.bare.height) >= 64
    }
    /// The first time a look's own box opens on a new console: what it is, said once over the board's bare part
    /// (where that has room for it; not while the box's other words are there). It stands on its foot (clear of
    /// the hinge's key and the count on it: firstWordsFoot) and grows upward when its words take two lines. After
    /// six seconds there it goes and is remembered (it does not come again). The box's other words end it sooner
    /// (12-14: it came back after each of them, six seconds anew every time: endFirstWords).
    @ViewBuilder private func firstWords(_ layout: IceTrayLayout) -> some View {
        if sayingFirstWords(layout) {
            Text(verbatim: kind == .eggCarton ? String(localized: "这是蛋盒：白风格里的铅笔盒，攒的东西都在。")
                                              : String(localized: "这是冰格：玻璃风格里的铅笔盒，攒的东西都在。"))
                .font(.system(size: 13, weight: .medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(ink)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.94)))
                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(shade.opacity(0.12), lineWidth: 0.5))
                .frame(maxWidth: layout.pose == .across ? Double(layout.lid.width) - 24 : Double(layout.size.width) - 40)
                .frame(height: Self.firstWordsRoom, alignment: .bottom)
                .position(x: layout.toast.x, y: firstWordsFoot(layout) - Self.firstWordsRoom / 2)
                .transition(.opacity)
                .allowsHitTesting(false)
                .accessibilityIdentifier("box-first-words")
                .task {
                    try? await Task.sleep(for: .seconds(6))
                    guard !Task.isCancelled else { return }
                    endFirstWords()
                }
        }
    }
    /// The first words have had their time: remembered, and gone.
    private func endFirstWords() {
        guard firstWordsDue else { return }
        OnceHint.mark(Self.firstWordsName(kind))
        withAnimation(.easeOut(duration: 0.3)) { firstWordsDue = false }
    }
    /// The room the first words have over their foot (two lines of them).
    private static let firstWordsRoom = 56.0
    /// Where their foot is: four points over the count on the hinge's key where that key is under them (a phone
    /// held upright: the count stands 9 points over the key); elsewhere a little under a toast's middle.
    private func firstWordsFoot(_ layout: IceTrayLayout) -> Double {
        layout.pose == .upright && layout.closes ? Double(layout.closeKey.minY) - 13 : Double(layout.toast.y) + 9
    }

    @ViewBuilder private func toast(_ layout: IceTrayLayout) -> some View {
        if let toast = model.toast {
            BoxWords(text: toast).font(.system(size: 14, weight: .semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(ink)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(Capsule().fill(Color.white).shadow(color: shade.opacity(0.14), radius: 8, x: 0, y: 4))
                .overlay(Capsule().strokeBorder(shade.opacity(0.12), lineWidth: 0.5))
                // (held across the lid's inside is the left page: the words keep to it)
                .frame(maxWidth: layout.pose == .across ? Double(layout.lid.width) - 24 : Double(layout.size.width) - 40)
                // (two lines of words grow upward: their foot stays where one line's is, clear of the hinge's key)
                .frame(height: 72, alignment: .bottom)
                .position(x: Double(layout.toast.x), y: Double(layout.toast.y) + 15.5 - 36)
                .transition(.opacity)
                .allowsHitTesting(false)
                .accessibilityIdentifier("app-toast")
                // (the box's own words have come: the first words are done)
                .onAppear { endFirstWords() }
        }
    }

    // MARK: Shut (a phone)

    /// The lid shut over the tray: its outside over the whole display, what is frozen on it where it was put, moved,
    /// turned and changed there as on the Duo's cover (StyledBoxLid); at the foot 换款式, and the key that lifts the
    /// lid again.
    private func shutLid(_ layout: IceTrayLayout, bottom: Double) -> AnyView {
        AnyView(StyledBoxLid(kind: kind, phone: true, bottom: bottom,
                             open: { model.focus = ConsoleAppModel.barLeft; openLid() },
                             lit: model.focusKeyed ? model.focus : nil, choosing: $lidLooks)
            .frame(width: layout.size.width, height: layout.size.height))
    }

    // MARK: What can be done

    /// One of the box's things touched in its cube: onto the lid. One of the old everyday things (PencilPlay) first
    /// does what it does, and is heard; then it goes as the others do (touched again meanwhile, at once).
    private func touch(_ thing: PencilThing) {
        handledNew.insert(thing)
        guard let play = thing.play(in: kind) else { pop(thing); return }
        if !PencilPlayRule.staysInTray, played[thing] != nil {
            played[thing] = nil
            pop(thing)
            return
        }
        let now = Date()
        played[thing] = now
        model.focus = PencilEntry.thing(thing).id
        ConsoleSounds.shared.play(play.sound)
        ConsoleHaptics.shared.play(.smallButton, .press)
        DispatchQueue.main.asyncAfter(deadline: .now() + play.length + 0.05) {
            guard played[thing] == now else { return }
            played[thing] = nil
            if !PencilPlayRule.staysInTray { pop(thing) }
        }
    }
    /// The cube pushed up out of its well, then frozen onto the lid.
    private func pop(_ thing: PencilThing) {
        guard !popping.contains(thing), !store.onLid(thing) else { return }
        handledNew.insert(thing)
        model.focus = PencilEntry.thing(thing).id
        ConsoleHaptics.shared.play(.smallButton, .press)
        let rise = reduceMotion ? 0.12 : 0.22
        withAnimation(.easeOut(duration: rise)) { _ = popping.insert(thing) }
        DispatchQueue.main.asyncAfter(deadline: .now() + rise) {
            store.stick(thing)
            popping.remove(thing)
            ConsoleSounds.shared.play(.click)
            model.say(kind.stuck)
        }
    }
    private func stick(_ entry: PencilEntry) {
        switch entry {
        case .thing(let thing): pop(thing); return
        case .own(let id): store.stick(id)
        }
        ConsoleSounds.shared.play(.click)
        model.focus = entry.id
        model.say(kind.stuck)
    }
    private func takeOff(_ entry: PencilEntry) {
        switch entry {
        case .thing(let thing): if let piece = store.lid.first(where: { $0.thing == thing }) { store.takeOff(piece.id) }
        case .own(let id): store.takeOff(id)
        }
        ConsoleSounds.shared.play(.back)
        model.focus = entry.id
        model.say(kind.backDone)
    }
    private func discard(_ id: UUID) {
        store.discard(id)
        order.removeAll { $0 == id }
        model.focus = nil
        model.say(String(localized: "扔掉了"))
    }
    /// Another tray to the top: the one over it lifted away (or put back on).
    private func showTray(_ index: Int) {
        guard index != tray else { return }
        trayDown = index > tray
        withAnimation(.easeOut(duration: reduceMotion ? 0.15 : 0.26)) { tray = index }
        ConsoleSounds.shared.play(.move)
        ConsoleHaptics.shared.play(.sliderStop, .press)
    }
    private func nextTray() { showTray(PencilOpenLayout.tray(after: tray)) }
    private func turnPage(_ by: Int, around: Bool = false) {
        let count = pages, now = shownPage
        var next = now + by
        if around { next = (next % count + count) % count } else { next = min(max(0, next), count - 1) }
        guard next != now else { ConsoleHaptics.shared.play(.sliderStop, .press); return }
        pageForward = by > 0
        withAnimation(.easeOut(duration: 0.22)) { page = next }
        ConsoleSounds.shared.play(.move)
    }
    private func turnCard(_ by: Int) {
        let count = pile.count
        guard count > 1 else { ConsoleHaptics.shared.play(.sliderStop, .press); return }
        cardForward = by > 0
        withAnimation(.easeOut(duration: 0.24)) { cardIndex = PencilCardSlot.turned(shownCard, by: by, count: count) }
        ConsoleSounds.shared.play(.move)
    }
    private func showCard(_ id: UUID) {
        DispatchQueue.main.async {
            guard let index = pile.firstIndex(where: { $0.id == id }), index != shownCard else { return }
            cardForward = true
            withAnimation(.easeOut(duration: 0.24)) { cardIndex = index }
        }
    }
    /// Something new is at the end: the tray turns to its last page.
    private func showLast() {
        DispatchQueue.main.async { if page != pages - 1 { pageForward = true; withAnimation(.easeOut(duration: 0.22)) { page = pages - 1 } } }
    }
    private func stickPhoto(_ data: Data) {
        if store.addPhoto(data) != nil { showLast(); model.say(kind.stuck) } else { model.say(String(localized: "这张照片读不出来")) }
    }
    private func shut() {
        ConsoleSounds.shared.play(.select)
        withAnimation(.easeOut(duration: reduceMotion ? 0.15 : 0.3)) { lidShut = true }
    }
    private func openLid() {
        ConsoleSounds.shared.play(.select)
        withAnimation(.easeOut(duration: reduceMotion ? 0.15 : 0.3)) { lidShut = false }
    }
    private func isNew(_ thing: PencilThing) -> Bool { !handledNew.contains(thing) && (thing.source.map { tin.unseen.contains($0) } ?? false) }
    /// 12-15: every thing of a well that the box has is on the lid (a well of two or three things too).
    private func allOnLid(_ things: [PencilThing]) -> Bool {
        let here = things.filter { store.has($0) }
        return !here.isEmpty && here.allSatisfy { store.onLid($0) }
    }
    /// What VoiceOver (and a test) reads for one's own: a note with words, its words too.
    private func title(_ piece: PencilPiece) -> String {
        let words = piece.kind == .note ? (store.note(piece.id)?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines) : ""
        return words.isEmpty ? piece.fullTitle(in: kind) : String(localized: "\(piece.title(in: kind))：\(String(words.prefix(24)))")
    }
    /// What a thing is and where it came from (its menu, pressed long).
    private func words(_ thing: PencilThing) -> String {
        let came: String
        if let source = thing.source { came = String(localized: "卡带架上有 \(source.games) 张游戏时来的。") } else { came = kind.fromStart }
        return [thing.use(in: kind), came].joined(separator: "\n")
    }

    // MARK: The sheets

    @ViewBuilder private func sheetView(_ which: PencilSheet) -> some View {
        switch which {
        case .photos: PencilPhotoSheet { data in sheet = nil; stickPhoto(data) }
        case .pad: PencilPadSheet { note in sheet = nil; store.addNote(note); showLast(); model.say(kind.stuck) }
        case .write(let id): PencilNoteEditor(id: id) { sheet = nil; if id == nil { showLast() } }
        case .card(let id): PencilCardDesk(start: .card(id)) { _ in sheet = nil }
        case .cards: PencilCardDesk(start: .tin, cards: cards) { id in sheet = nil; if let id { showCard(id) } }
        case .timetable: PencilTimetableSheet(style: look.style) { sheet = nil }
        }
    }

    /// A note, a postcard's back or the timetable whose sheet went while it was being written opens again here with
    /// it, once the display has settled (as the pencil box does).
    private func reopenDraft() async {
        guard let target = drafts.waiting(for: draftBox, timetable: true) else { return }
        try? await Task.sleep(for: .milliseconds(700))
        guard !Task.isCancelled, drafts.waiting(for: draftBox, timetable: true) == target, sheet == nil, !lidShut, swapping == nil else { return }
        let which: PencilSheet
        switch target {
        case .note(let id):
            if let id, store.piece(id) == nil { drafts.drop(target); return }
            which = .write(id)
        case .card(let id):
            guard store.piece(id) != nil else { drafts.drop(target); return }
            which = .card(id)
        case .timetable:
            which = .timetable
        }
        NSLog("[ice] the open tray opens %@ again on its draft", target.key)
        sheet = which
        try? await Task.sleep(for: .milliseconds(2500))
        guard !Task.isCancelled, sheet == which, !drafts.isShown(target) else { return }
        sheet = nil
    }

    // MARK: The keys

    private func register() {
        guard model.page == .tinBox else { return }
        if lidShut {
            // (the shut lid's two keys: 换款式, and the one that lifts the lid; with its looks beside it, the left
            // key or B puts them away)
            model.layout = [["pencil.looks", ConsoleAppModel.barLeft]]
            model.handlers = [ConsoleAppModel.barLeft: { if lidLooks { withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { lidLooks = false } } else { openLid() } },
                              "pencil.looks": { withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { lidLooks.toggle() } }]
            model.adjusters = [:]
            model.registered(initial: ConsoleAppModel.barLeft)
            return
        }
        var rows: [[String]] = [hingeKey ? [ConsoleAppModel.barLeft, "pencil.lid"] : [ConsoleAppModel.barLeft], ["pencil.timetable", "pencil.mirror"]]
        var handlers: [String: () -> Void] = [ConsoleAppModel.barLeft: { model.pop() }, "pencil.lid": { shut() },
                                              "pencil.timetable": { sheet = .timetable }, "pencil.mirror": { mirrorOpen.toggle() },
                                              "pencil.photo": { sheet = .photos }, "pencil.notes": { sheet = .pad }, "pencil.write": { sheet = .write(nil) },
                                              "pencil.card": { sheet = .cards }, "pencil.layer": { nextTray() }, "pencil.pages": { turnPage(1, around: true) }]
        var adjusters: [String: (Int) -> Void] = [:]
        func add(_ entry: PencilEntry) {
            let onLid: Bool
            switch entry {
            case .thing(let thing): onLid = store.onLid(thing)
            case .own(let id): onLid = store.lid.contains { $0.id == id }
            }
            handlers[entry.id] = {
                if onLid { takeOff(entry) } else if case .thing(let thing) = entry { touch(thing) } else { stick(entry) }
            }
        }
        let heap = pile
        if !heap.isEmpty {
            let top = PencilEntry.own(heap[shownCard].id)
            rows[1].append(top.id)
            add(top)
            adjusters[top.id] = { turnCard($0) }
        }
        let pieces = tucked
        let onPage = pieces[PencilOpenLayout.onPage(shownPage, own: pieces.count, perPage: Self.perPage)].map { PencilEntry.own($0.id) }
        if !onPage.isEmpty { rows.append(onPage.map(\.id) + (pages > 1 ? ["pencil.pages"] : [])) }
        onPage.forEach(add)
        let had = { (index: Int) in PencilOpenLayout.things(layer: tray)[index].filter { store.has($0) }.map { PencilEntry.thing($0) } }
        var first: String?
        // (the wells' rows as they lie: two rows of four; held across, four rows of two)
        let wellRows: [Range<Int>] = wellsInTwo ? [0..<2, 2..<4, 4..<6, 6..<8] : [0..<4, 4..<8]
        for half in wellRows {
            let row = half.flatMap(had)
            if !row.isEmpty { rows.append(row.map(\.id)); row.forEach(add); if first == nil { first = row.first?.id } }
        }
        rows.append(["pencil.layer"])
        rows.append(["pencil.photo", "pencil.notes", "pencil.write", "pencil.card"])
        model.layout = rows
        model.handlers = handlers
        model.adjusters = adjusters
        model.registered(initial: first ?? "pencil.photo")
    }
}
