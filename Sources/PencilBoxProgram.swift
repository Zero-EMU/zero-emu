import SwiftUI
import ImageIO
import AVFoundation
#if os(iOS)
import UIKit
import PencilKit
import PhotosUI
#if DEBUG
import GameController
#endif
#endif

extension View {
    /// A part of the book's pages (PencilOpenLayout.book): on the page not shown, hidden from VoiceOver (it is out
    /// of the window, and takes no touch). In the other drawings, as it is.
    @ViewBuilder func bookPart(away: Bool, in book: Bool) -> some View {
        if book {
            accessibilityHidden(away)
        } else {
            self
        }
    }
}

// 铅笔盒 open (PencilBox.swift has the box and what is kept): over the whole
// inner display, the box lying open as a real one does, the Duo's fold its
// hinge (PencilBoxOpen). Above, the inside of the lid: the multiplication
// table, the timetable in its sleeve, one's own photos and notes under two
// elastic straps (a finger plucks them: they bounce and settle), paper
// tags (返回, 贴照片 · 游戏笔记 · 写便条). Below, the box: a ruler and two
// pencils in their grooves, the sharpener (a pencil held in it is
// sharpened, its shavings dropping into it), the rack (the other pencils,
// one of each colour, standing in it), and a well for each of its own things. A tap puts a thing on the cover and
// leaves its hollow; a tap on the hollow takes it back. (12-22) Dragged out of its
// well it goes with the finger, and onto the cover too: on a phone the lid comes down
// under it, and it lies where it is let go of. 照片: the album's,
// or Photos' own picker (only the photos picked come to the app); 游戏笔记:
// a page of the pad; 写便条: a note written with a finger or Apple Pencil,
// or typed in the handwriting typeface.

/// A thing in the open box: one of its own, or one's own photo or note
/// (its id is what the cursor is on, and the test's way to it).
enum PencilEntry: Hashable {
    case thing(PencilThing)
    case own(UUID)
    var id: String {
        switch self {
        case .thing(let thing): return "pencil.item.\(thing.rawValue)"
        case .own(let id): return "pencil.item.\(id.uuidString)"
        }
    }
    static func from(focus: String?) -> PencilEntry? {
        guard let focus, focus.hasPrefix("pencil.item.") else { return nil }
        let rest = String(focus.dropFirst("pencil.item.".count))
        if let thing = PencilThing(rawValue: rest) { return .thing(thing) }
        return UUID(uuidString: rest).map { .own($0) }
    }
}

private enum PencilInk {
    static let ink = Color(red: 0.23, green: 0.17, blue: 0.14)
    static let pencil = Color(red: 0.36, green: 0.36, blue: 0.40)
    static let paper = Color(red: 0.97, green: 0.94, blue: 0.87)
    static let teal = Color(red: 0.25, green: 0.52, blue: 0.48)
    static let tealDeep = Color(red: 0.17, green: 0.37, blue: 0.34)
    /// A well's floor, and the light and the shade on the walls of a hollow in it.
    static let floor = Color(red: 0.84, green: 0.80, blue: 0.714)
    static let hollowLit = Color(red: 0.98, green: 0.965, blue: 0.925)
    static let hollowShade = Color(red: 0.47, green: 0.415, blue: 0.337)
}

/// Where the keys' cursor is in the open box: a soft light over the thing,
/// and only when a key put the cursor there (ConsoleAppModel.focusKeyed). A
/// touch leaves no mark: no frame is drawn round what was touched last.
private struct PencilCursorGlow<S: Shape>: View {
    var shape: S
    var s: Double
    var body: some View {
        shape.fill(Color.white.opacity(0.36))
            .blur(radius: 1.2 * s)
            .phaseAnimator([1.0, 0.5]) { view, phase in view.opacity(phase) } animation: { _ in .easeInOut(duration: 0.8) }
            .allowsHitTesting(false)
    }
}

/// Round 33 (I-26): how far round one of the lid's paper tags a touch still takes it, in the drawing's points: over
/// it, under it (each up to the nearest thing on the lid that takes a touch of its own, in any box and either way
/// the box is drawn), and either side.
struct PencilTagReach {
    var above = 0.0
    var below = 0.0
    var side = 0.0
}

// MARK: - The box open

/// 铅笔盒 open over the whole inner display (PencilOpenLayout has where
/// each thing lies). A thing tapped in its well goes onto the cover (the
/// lid's outside); its place keeps a hollow of its shape, and a tap on that
/// takes it off again. One's own photos and notes are tucked
/// under the lid's strap the same way (pressed long: 写字 for a note, 扔掉),
/// side by side and a page at a time (11-16: one strap, the things larger;
/// two to a page upright, three across): a swipe along the strap turns the
/// page, a tap on its dots too. The tray has three layers (11-16: the box's
/// first things on the top one, old everyday things on the two under it): the
/// red ribbon lifts one out to the next. The postcards have a slot of their own on the
/// lid's inside (11-16): a pile, the one on top showing; a swipe up turns to
/// the next, round and round; a tap puts the one on top on the cover and the
/// next shows; the tag over it lays them all out and makes a new one. The
/// paper tags: 返回, and 贴照片 (the
/// album's, or Photos' own picker: only what is picked comes to the app),
/// 游戏笔记 (a page of the pad), 写便条. The ruler and the pencils go onto the
/// cover too; a pencil held and dragged into the sharpener is sharpened, a
/// curl of shaving dropping into it now and then, and a tap there puts a curl
/// on the cover. The red button (笔架) springs the rack up, the pencils not in
/// the grooves standing in it (a tap takes one out into a groove; one dragged
/// onto it from a groove goes back in), and folds it flat again. On a
/// Duo the box's hinge is on the display's fold, drawn for the way it is
/// held (upright, or across like a book); on a phone it is as big as fits.
/// A view covering a phone's display, clipped to the display's own rounded corners (ConcentricRectangle: the corners
/// of whatever iPhone it is on; square on one with a Home button). Elsewhere (the Mac preview) nothing.
private struct PhoneDisplayClip: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        #if os(iOS)
        content.clipShape(on ? AnyShape(ConcentricRectangle()) : AnyShape(Rectangle()))
        #else
        content
        #endif
    }
}

struct PencilBoxOpen: View {
    /// (An iPad: the box stops at its pictures' own size, PencilOpenPlacement's `largest`.)
    @Environment(\.displayScale) private var displayScale
    @ObservedObject var model: ConsoleAppModel
    @ObservedObject private var store = PencilBoxStore.shared
    @ObservedObject private var tin = TinBoxStore.shared
    /// The style and colour chosen in 主题 › 铅笔盒: the pictures are that box's.
    @AppStorage(PencilBoxLook.key) private var lookID = PencilBoxLook.standard.id
    /// The page under the strap (one's own, a page at a time: PencilOpenLayout.pages), and the way the last turn went.
    @State private var layer = 0
    @State private var pageForward = true
    /// The tray's layer that shows (the top one first; the red ribbon lifts it out to the next).
    @State private var tray = 0
    /// 11-17: the things in the wells that are playing (touched: PencilPlay), and since when.
    @State private var played: [PencilThing: Date] = [:]
    /// 12-15: the things touched in this visit: not new again before the box is shut (tin.seenAll then).
    @State private var handledNew: Set<PencilThing> = []
    /// The postcard on top of the pile in the slot, and the way the pile last turned.
    @State private var cardIndex = 0
    @State private var cardForward = true
    @State private var sheet: PencilSheet?
    /// 11-19: the plastic box's mirror is open (the camera's picture in it).
    @State private var mirrorOpen = false
    @ObservedObject private var hand = PencilHandFont.shared
    /// One's own photos and notes in the order they were there while the box
    /// is open: one stuck on or taken off stays in its place; what is new
    /// goes at the end.
    @State private var order: [UUID] = []
    /// The rack, sprung up by its red button (not kept: shut, the box folds it flat).
    @State private var rackUp = false
    /// A pencil a finger holds: where the finger took it, whether its point is in the sharpener, whether it came out
    /// of the rack, and whether the finger is over the rack. (12-22) Where its back is (drawing points), `heldAt` has:
    /// it changes with every move of the finger, and only the pencil is drawn again for it.
    private struct Held: Equatable {
        var tool: PencilTool; var grab: CGVector; var inSharpener: Bool
        var fromRack = false; var overRack = false
    }
    @State private var held: Held?
    @State private var heldAt = PencilPlace()
    /// (12-22) One of the box's things a finger has taken out of its well: where its middle lies there (points of the
    /// drawing), the well, how big it is drawn there (points to a lid point of its picture), its turn. Where it is now,
    /// `takenPlace` has: it changes with every move of the finger, and only the thing itself is drawn again for it, not
    /// the whole box.
    private struct Taken: Equatable {
        let id = UUID()
        var thing: PencilThing
        var home: CGPoint
        var well: CGRect
        var u: Double
        var turn: Double
        var since = Date()
    }
    @State private var taken: Taken?
    @State private var takenPlace = PencilTakenPlace()
    /// A phone: the lid come down over the box under that thing, to be put down on (its swing: 0 it stands open, 1 it
    /// lies on the box), and whether it has come all the way.
    @State private var lidUnder = false
    @State private var underTurn = 0.0
    @State private var underCame = false
    /// (12-23) A phone's lid drawn once out of sight, a moment after the box is opened, the first time since the app was: the
    /// first of them takes about a tenth of a second to build, and a thing carried out of its well stood still for it.
    @State private var lidFirst = false
    private static var lidBuilt = false
    /// Turned in the sharpener: it shakes a little each turn.
    @State private var wobble = false
    /// A pencil too short to sharpen any more (let go of, a new one takes its place).
    @State private var stub: PencilTool?
    /// A photo being changed for another (PencilPhotoSwap).
    @State private var swapping: UUID?
    /// 11-22: how far the net pocket's note and eraser have grown for a moment, touched (PencilNetPocket).
    @State private var netBounce: [String: Double] = [:]
    /// 11-15, a phone (no cover to close the box onto): the lid closed and
    /// looked at here, as a Duo's cover shows it.
    @State private var lidShut = false
    /// The lid turning over onto the box (a finger on its latch, or let go
    /// of): 0 open … 1 shut over the box (LidTurnFace); while it moves by
    /// itself, `lidFlipping`.
    @State private var lidTurn = 0.0
    @State private var lidFlipping = false
    /// The shut box lifted and turned upright to be looked at: 0 lying where
    /// the box is, as it came down (its hinge at the top, held upright) … 1
    /// filling the view, its hinge on the left.
    @State private var shutLift = 1.0
    @ObservedObject private var hinge = HingePosture.shared
    /// No hinge reports: a phone (a Duo shows the lid when it is closed).
    private var noCover: Bool { hinge.status == nil }
    @StateObject private var strapMotion = PencilStrapMotion()
    /// Round 33: a sheet that went with what was being written in it opens again here (PencilDrafts).
    @ObservedObject private var drafts = PencilDrafts.shared
    @State private var draftBox = UUID()
    /// Round 33 (I-24): the shut lid's styles are beside it (a phone): 打开盒盖 and the latch are put away.
    @State private var lidChoosing = false
    /// Round 34, a phone held upright (the book, PencilOpenLayout.book): the page shown (0 the lid's inside, 1 the
    /// box: it opens on the box); how far a finger has the pages dragged across, and the drag that was decided for
    /// (whether it goes across: on its first move); a drag going on; whether the box is drawn as the book now.
    @State private var page = 1
    /// (12-22: PencilPageSlid alone follows it)
    @State private var slide = PencilPageSlide()
    private var pageDrag: Double {
        get { slide.x }
        nonmutating set { slide.x = newValue }
    }
    @State private var pageDragFrom: CGPoint?
    @State private var pageDragAcross = false
    @State private var pageDragLeast = 12.0
    @GestureState private var paging = false
    @State private var asBook = false
    /// Round 34, an iPad: the desk's drawer pulled out (the boxes in it, to change the one on the desk); 存为壁纸 on
    /// the desk being saved, and what it said for a moment.
    @State private var deskDrawer = false
    @State private var deskSaving = false
    @State private var deskSaid: String?
    /// The desk's two tags, 打开盒盖 under the shut box and 换盒子 on the drawer's front, are hints: each is there
    /// until what it does has been done once (PencilDeskHints), and comes back once the desk has been left untouched a
    /// while (`deskIdle`: every touch on the desk counts, `deskTouches` at most one a second), while keys move the
    /// cursor, and with VoiceOver.
    @State private var deskLearned = PencilDeskHints.learned()
    @State private var deskIdle = false
    @State private var deskTouches = 0
    @State private var deskTouchedAt = Date.distantPast
    /// (12-18) A close look up on the desk (a photo's, a postcard's, a note's: PencilBoxLid's), by how dark it dims
    /// the rest of the desk; nil, none. The shut box, 打开盒盖 and the drawer's front, drawn over the lid's things, are
    /// dimmed as much meanwhile and take no touches (返回 stays as it is). Nil again when the lid goes.
    @State private var deskLooking: Double? = nil
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    private typealias Spot = PencilOpenLayout.Spot
    private static let space = "pencil-open"
    /// (12-22) The book's own place: its pages (`space` with them) move in it under the finger that drags them.
    private static let still = "pencil-book"
    /// The crease the box is hinged on: the device's; in a source render (a Mac reports none) the render's own.
    private static func crease(_ proxy: GeometryProxy) -> CGRect? {
        #if RENDER_PREVIEW
        return DeviceFoldRegions.read(proxy)?.division ?? previewFold
        #else
        return DeviceFoldRegions.read(proxy)?.division
        #endif
    }
    #if RENDER_PREVIEW
    /// (12-16) A source render's crease, as the iPhone Duo reports its own: the box laid out for it (PencilDuoFit).
    static var previewFold: CGRect?
    #endif

    /// `rackUp`: the rack sprung up from the start (a source render's).
    init(model: ConsoleAppModel, rackUp: Bool = false) {
        _model = ObservedObject(wrappedValue: model)
        _rackUp = State(initialValue: rackUp)
    }

    private var look: PencilBoxLook { PencilBoxLook(id: lookID) }

    private var own: [PencilPiece] {
        let all = (store.tray + store.lid).filter(\.isOwn)
        var byID: [UUID: PencilPiece] = [:]
        for piece in all { byID[piece.id] = piece }
        let known = Set(order)
        return order.compactMap { byID[$0] } + all.filter { !known.contains($0.id) }
    }
    /// How many of one's own a page under the strap holds, the way the box is drawn now.
    @State private var perPage = PencilOpenLayout.upright.perPage
    /// What is tucked under the strap (one's own photos and notes), and the postcards, which have the slot.
    private var tucked: [PencilPiece] { own.filter { $0.kind != .postcard } }
    private var cards: [PencilPiece] { own.filter { $0.kind == .postcard } }
    /// The pile in the slot: the postcards that are in the box (one on the cover has left it).
    private var pile: [PencilPiece] {
        let out = Set(store.lid.map(\.id))
        return cards.filter { !out.contains($0.id) }
    }
    private var layers: Int { PencilOpenLayout.pages(own: tucked.count, perPage: perPage) }
    private var shownLayer: Int { min(layer, layers - 1) }
    /// The wells whose things the box has.
    private var gathered: Int { PencilOpenLayout.things(layer: tray).filter { $0.contains { store.has($0) } }.count }

    var body: some View {
        register()
        return GeometryReader { proxy in
            // (On an iPad no larger than its pictures: 2.5 of their pixels to a point of the drawing. Round 34: on the
            // desk, PencilDesk, a margin of it round the box, unless the window is narrow enough for the book.)
            let fold = Self.crease(proxy)
            let largest = PadLayoutGate.allowed ? PencilOpenPlacement.picturePixels / Double(displayScale) : nil
            let onDeskPlace = PadLayoutGate.allowed && noCover && fold == nil
                ? PencilOpenPlacement.onDesk(size: proxy.size, largest: largest, cookie: look.style == .cookie) : nil
            let fitted = onDeskPlace ?? PencilOpenPlacement.calculate(size: proxy.size, fold: fold, largest: largest)
            // (12-16: on the iPhone Duo held as a handheld the upright drawing is the inner display's own size and its red
            // ribbon lay on the home indicator: there the whole box 6% smaller, about the crease's middle; PencilDuoFit)
            let shrink = onDeskPlace == nil ? PencilDuoFit.scale(display: proxy.size, fold: fold, across: fitted.across,
                                                                 drawing: fitted.layout.size, k: fitted.k, center: fitted.center) : 1
            let place = shrink < 1 ? PencilOpenPlacement(k: fitted.k * shrink, across: fitted.across, center: fitted.center,
                                                          fills: fitted.fills, book: fitted.book, cookie: fitted.cookie) : fitted
            let layout = place.layout, k = place.k
            ZStack(alignment: .topLeading) {
            if onDeskPlace != nil { PencilDeskTop(size: proxy.size).accessibilityHidden(true) }
            Group {
                if layout.book {
                    // (round 34, the biscuit tin shut on the desk: nothing of its pages is there, not even for a touch or
                    // VoiceOver; the desk has it, deskShut)
                    if !(onDesk(layout) && lidShut) { bookView(layout, k: k, place: place) }
                } else {
                    AnyView(ZStack(alignment: .topLeading) {
                        // (round 34, on the desk: the box's shadow on it; shut, the box lies on the desk, not here)
                        if onDesk(layout) && !lidShut { deskShadow(layout, k: k) }
                        if !(onDesk(layout) && lidShut) {
                            box(layout, k: k)
                                .mask(alignment: .topLeading) { boxShown(layout, k: k) }
                                .accessibilityHidden(lidShut)
                        }
                        // 11-15 (a phone): the lid turning over onto the box, its inside, then its outside
                        if lidMoving {
                            box(layout, k: k)
                                .mask(alignment: .topLeading) { lidHalf(layout, k: k) }
                                .modifier(LidTurnFace(turn: lidTurn, outside: false, across: layout.halvesAcross))
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                            lidOutside(layout, k: k)
                                .modifier(LidTurnFace(turn: lidTurn, outside: true, across: layout.halvesAcross))
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                        if noCover && !lidShut { latch(layout, k: k) }
                        if lidShut && !onDesk(layout) { shutLid(layout, k: k, fills: place.fills) }
                    }
                    .frame(width: layout.size.width * k, height: layout.size.height * k)
                    .position(place.center))
                }
            }
            // (a phone held upright: the box covers the display, its corners under the display's own)
            .frame(width: proxy.size.width, height: proxy.size.height)
            .modifier(PhoneDisplayClip(on: place.fills))
            if onDesk(layout) && lidShut { deskShut(proxy.size, layout: layout, k: k, place: place) }
            }
            .onChange(of: layout.book, initial: true) { _, book in if asBook != book { asBook = book } }
        }
        .background(Color(red: look.backdrop.x, green: look.backdrop.y, blue: look.backdrop.z))
        .ignoresSafeArea()
        .foregroundStyle(PencilInk.ink)
        .environment(\.colorScheme, .light)
        .sheet(item: $sheet) { which in
            switch which {
            case .photos: PencilPhotoSheet { data in sheet = nil; stickPhoto(data) }
            case .pad: PencilPadSheet { note in sheet = nil; store.addNote(note); showLast(); model.say(String(localized: "贴到盒盖上了")) }
            case .write(let id): PencilNoteEditor(id: id) { sheet = nil; if id == nil { showLast() } }
            case .card(let id): PencilCardDesk(start: .card(id)) { _ in sheet = nil }
            case .cards: PencilCardDesk(start: .tin, cards: cards) { id in sheet = nil; if let id { showCard(id) } }
            case .timetable: PencilTimetableSheet(style: look.style) { sheet = nil }
            }
        }
        .onAppear {
            hand.ensure(.notes)
            if order.isEmpty { order = own.map(\.id) }
            // (a postcard that has just come is the one on top of the pile)
            if let fresh = pile.firstIndex(where: { piece in piece.scene.map { store.freshPostcards.contains($0) } ?? false }) { cardIndex = fresh }
        }
        // (what is new keeps its place from the moment it is there)
        .onChange(of: (store.tray + store.lid).filter(\.isOwn).map(\.id)) { _, ids in
            let known = Set(order)
            order += ids.filter { !known.contains($0) }
        }
        .onDisappear { tin.seenAll(); store.seenPostcards(); mirrorOpen = false }
        // (the mirror is shut with the lid, and with a change of box)
        .onChange(of: lidShut) { _, shut in if shut { mirrorOpen = false } else { deskDrawer = false } }
        .onChange(of: lookID) { _, _ in mirrorOpen = false }
        // (round 34, the book: the keys' cursor taken to something on the other page turns to it)
        .onChange(of: model.focus) { _, focus in
            guard asBook, model.focusKeyed, !lidShut, !lidMoving, let on = Self.bookPage(of: focus), on != page else { return }
            turnToPage(on)
        }
        // (a drag taken away from the pages without an end of its own: they go back to the page they were on)
        .onChange(of: paging) { _, now in
            guard !now else { return }
            DispatchQueue.main.async {
                guard pageDrag != 0 else { return }
                pageDragFrom = nil
                withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) { pageDrag = 0 }
            }
        }
        .task(id: sharpening) { if let tool = sharpening { await sharpen(tool) } }
        // (12-22: so that nothing stands still while its pictures are read as a phone's lid first comes down)
        .task(id: asBook ? lookID : "") {
            guard asBook else { return }
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            PencilImages.makeReady([PencilBoxLid.lidFile(tall: true)] + store.lid.flatMap { [$0.art.file, $0.art.shadowFile] }, look: look)
            guard !Self.lidBuilt, look.style != .cookie else { return }
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled, !lidShut, !lidMoving, held == nil, taken == nil, sheet == nil else { return }
            Self.lidBuilt = true
            lidFirst = true
            try? await Task.sleep(for: .milliseconds(150))
            lidFirst = false
        }
        .onAppear { drafts.arrive(draftBox) }
        .onDisappear { drafts.leave(draftBox) }
        .task(id: drafts.waiting(for: draftBox, timetable: true)) { await reopenDraft() }
    }

    /// Round 33: a note, a postcard's back or the timetable whose sheet went while it was being written (the Duo
    /// opened or shut, the program closed, the app ended): its sheet opens again here with it, once the display
    /// has settled. A sheet that does not come (another still going) leaves the box as it was: the draft waits
    /// for its sheet to be opened by hand (each sheet starts from its draft).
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
        NSLog("[pencil] the open box opens %@ again on its draft", target.key)
        sheet = which
        try? await Task.sleep(for: .milliseconds(2500))
        guard !Task.isCancelled, sheet == which, !drafts.isShown(target) else { return }
        NSLog("[pencil] the sheet of %@ did not come up: the draft waits", target.key)
        sheet = nil
    }

    /// 12-05: the open box is an AnyView, and so is each of its parts. As one
    /// view type it was the second-longest type name the Swift runtime
    /// resolves (about 4 KB, its parts nested deep), and resolving it took
    /// most of a phone's 1 MB main-thread stack when the box opened; now each
    /// part's type is resolved by itself. The same views, in the same places.
    private func box(_ layout: PencilOpenLayout, k: Double) -> AnyView {
        // (round 34, the book: what is on the page not shown is not read out; the words and a photo being changed
        // come on the page shown: bookPart.)
        let lidAway = layout.book && page != 0, boxAway = layout.book && page != 1
        let shownX = layout.book ? Double(page) * layout.pageWidth : 0
        return AnyView(ZStack(alignment: .topLeading) {
            PencilImages.image(layout.background, look: look).resizable()
                .frame(width: layout.size.width * k, height: layout.size.height * k)
                // (round 34, on the desk: the picture's corners, outside the box's outline, not drawn; the biscuit tin's
                // lid and tin each its own, the desk between them)
                .clipShape(PencilOutlines(rects: onDesk(layout) ? layout.outlines : [], corner: onDesk(layout) ? layout.outlineCorner : 0, k: k))
                .accessibilityElement()
                .accessibilityLabel(Text("铅笔盒"))
                // (12-16: the count in words, not a fraction)
                .accessibilityValue(Text("已收集 \(gathered) 件，共 \(PencilOpenLayout.things(layer: tray).count) 件"))
                .accessibilityIdentifier("pencil-box-open")
            AnyView(netPocket(layout, k: k)).bookPart(away: lidAway, in: layout.book)
            AnyView(shavings(layout, k: k)).bookPart(away: boxAway, in: layout.book)
            if !layout.cups { AnyView(rack(layout, k: k)) }
            AnyView(butts(layout, k: k)).bookPart(away: boxAway, in: layout.book)
            if !layout.cups { AnyView(redButton(layout, k: k)).bookPart(away: boxAway, in: layout.book) }
            // (the wells' things of the layer that shows: one layer lifted out, the next comes up from under it)
            AnyView(ZStack(alignment: .topLeading) {
                ForEach(0..<layout.wells.count, id: \.self) { index in AnyView(well(layout, index, k: k)) }
            })
            .id(tray)
            .transition(.asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.97)), removal: .opacity.combined(with: .offset(y: -18 * k))))
            .bookPart(away: boxAway, in: layout.book)
            AnyView(tool(.ruler, layout, k: k)).bookPart(away: boxAway, in: layout.book)
            ForEach(store.grooves.compactMap { $0 }) { pencil in AnyView(self.tool(pencil, layout, k: k)).bookPart(away: boxAway, in: layout.book) }
            AnyView(heldPencil(layout, k: k))
            AnyView(cardSlot(layout, k: k)).bookPart(away: lidAway, in: layout.book)
            AnyView(mirror(layout, k: k)).bookPart(away: lidAway, in: layout.book)
            AnyView(timetable(layout, k: k)).bookPart(away: lidAway, in: layout.book)
            AnyView(straps(layout, k: k)).bookPart(away: lidAway, in: layout.book)
            AnyView(tags(layout, k: k)).bookPart(away: lidAway, in: layout.book)
            AnyView(ribbon(layout, k: k)).bookPart(away: boxAway, in: layout.book)
            // (12-22: a thing on a finger; the book draws it over its lid too: bookView)
            if let taken, !layout.book, !lidShut, !lidMoving {
                takenThing(taken, layout, k: k).id(taken.id).transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
            if let toast = model.toast {
                BoxWords(text: toast).font(.system(size: 10.5 * k, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white).padding(.horizontal, 12 * k).padding(.vertical, 5 * k)
                    .background(PencilInk.ink.opacity(0.88), in: Capsule())
                    .frame(maxWidth: 420 * k)
                    .position(x: (layout.toast.x + shownX) * k, y: layout.toast.y * k)
                    .transition(.opacity)
                    .allowsHitTesting(false)
                    .accessibilityIdentifier("app-toast")
            }
            if let id = swapping, let piece = store.piece(id) {
                PencilPhotoSwap(piece: piece, target: piece.kind == .postcard ? .cardFront : .photo) { withAnimation(.easeOut(duration: 0.15)) { swapping = nil } }
                    .frame(width: layout.pageWidth * k, height: layout.size.height * k)
                    .offset(x: shownX * k)
            }
        }
        .coordinateSpace(name: Self.space))
    }

    // MARK: The lid shut and opened on a phone (11-15)

    /// The lid is turning, or turned over onto the box.
    private var lidMoving: Bool { lidFlipping || lidTurn > 0 }
    /// What shows of the open box: all of it; while the lid turns, only the box half (the lid is drawn turning).
    /// Upright the halves part at the hinge (PencilOpenLayout.hinge).
    private func boxShown(_ layout: PencilOpenLayout, k: Double) -> some View {
        let w = layout.size.width * k, h = layout.size.height * k, half = lidMoving, hinge = layout.hinge * k
        return Rectangle()
            .frame(width: layout.halvesAcross && half ? w / 2 : w, height: !layout.halvesAcross && half ? h - hinge : h)
            .offset(x: layout.halvesAcross && half ? w / 2 : 0, y: !layout.halvesAcross && half ? hinge : 0)
    }
    /// The lid's half of the open box (upright the top half, across the left).
    private func lidHalf(_ layout: PencilOpenLayout, k: Double) -> some View {
        let w = layout.size.width * k, h = layout.size.height * k
        return Rectangle().frame(width: layout.halvesAcross ? w / 2 : w, height: layout.halvesAcross ? h : layout.hinge * k)
    }
    /// The lid's outside, come down over the box: upright, a quarter turn to the right (its hinge at the top).
    private func lidOutside(_ layout: PencilOpenLayout, k: Double) -> some View {
        let r = layout.lidOutside
        return Group {
            if onDesk(layout) {
                // (round 34, on the desk: what is stuck on lies on the desk, the lid bare)
                PencilDeskBox(look: look, quarter: !layout.halvesAcross)
            } else {
                PencilBoxLid(interfaceRotation: layout.halvesAcross ? nil : -90, hostsDrafts: false)
            }
        }
            .frame(width: r.width * k, height: r.height * k)
            .position(x: r.midX * k, y: r.midY * k)
            .frame(width: layout.size.width * k, height: layout.size.height * k)
    }

    /// The latch at the lid's edge and its tag, for a finger: pulled toward the hinge, the lid turns over onto
    /// the box with it (let go of past half way, or flicked, it comes down; else it falls open again); a tap
    /// shuts it.
    private func latch(_ layout: PencilOpenLayout, k: Double) -> some View {
        let rect = layout.latch, reach = layout.lidReach * k
        return Color.clear
            .frame(width: rect.width * k, height: rect.height * k)
            .contentShape(Rectangle())
            .onTapGesture { model.focus = "pencil.lid"; shutLidNow() }
            .gesture(
                DragGesture(minimumDistance: 4)
                    .onChanged { value in
                        guard !lidFlipping else { return }
                        let pulled = layout.halvesAcross ? value.translation.width : value.translation.height
                        lidTurn = acos(min(1, max(-1, 1 - pulled / reach))) / .pi
                    }
                    .onEnded { value in
                        guard !lidFlipping else { return }
                        let flung = layout.halvesAcross ? value.predictedEndTranslation.width : value.predictedEndTranslation.height
                        if lidTurn > 0.5 || flung > reach * 1.2 {
                            shutLidNow()
                        } else {
                            lidFlipping = true
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { lidTurn = 0 } completion: { lidFlipping = false }
                        }
                    }
            )
            .position(x: rect.midX * k, y: rect.midY * k)
            .accessibilityHidden(true)
    }

    /// The box closed (a phone): its lid as a Duo's cover shows it, what is
    /// stuck on it moved, turned and opened up close there too; its latch (a
    /// tap, or pushed back) or 打开盒盖 opens it again. It comes in lying
    /// where the box is, as the lid came down, and is lifted and turned upright
    /// (`shutLift`). The book's lid is the taller one (PencilArt.lidTall), a page's size: it comes down as a page
    /// (BookLidSwing) and is not lifted.
    /// (12-05: an AnyView, as the open box.)
    private func shutLid(_ layout: PencilOpenLayout, k: Double, fills: Bool = false) -> AnyView {
        // (round 34, the book: the lid is a page, lying on the box page as it came down; nothing to lift, 打开盒盖 on it)
        let frame = CGSize(width: layout.pageWidth * k, height: layout.size.height * k)
        // (covering a phone's display, the lid is all of it: 打开盒盖 on the lid, above the home indicator)
        let foot = fills || layout.book ? 0 : 56 * k
        let room = CGSize(width: frame.width, height: frame.height - foot)
        let canvas = PencilLidPlacement.calculate(size: room, tall: layout.tallLid).canvas
        // (lying where the box is: upright the lid a quarter turn to the right, its hinge at the top)
        let target = layout.lidOutside, turned = !layout.halvesAcross
        let small = target.width * k / max(1, turned ? canvas.height : canvas.width)
        let dx = target.midX * k - room.width / 2, dy = target.midY * k - room.height / 2
        let t = layout.book ? 1 : shutLift
        return AnyView(ZStack(alignment: .topLeading) {
            // (the open box under it is not touched while it is shut)
            Color(red: look.backdrop.x, green: look.backdrop.y, blue: look.backdrop.z)
                .opacity(t)
                .contentShape(Rectangle())
            // (its latch, in the middle of its free edge, opens the box: PencilBoxLid.latch)
            PencilBoxLid(tall: layout.tallLid, choosingChanged: { lidChoosing = $0 }, latch: { openLid() })
                // (gone with its styles still beside it, by a key: 打开盒盖 and the latch back for the next time)
                .onDisappear { lidChoosing = false }
                .frame(width: room.width, height: room.height)
                .rotationEffect(.degrees(turned ? 90 * (1 - t) : 0))
                .scaleEffect(small + (1 - small) * t)
                .offset(x: dx * (1 - t), y: dy * (1 - t))
                .allowsHitTesting(t > 0.99)
            // (round 33, I-24: not there while the styles are beside the lid — it lay over 存为壁纸, and opened the
            // box when 存为壁纸 was meant; 选好了 brings it back. Only drawn clear and hidden from accessibility, it
            // still stood in the tree the UI tests read.)
            if !lidChoosing {
                Button { openLid() } label: {
                    Label("打开盒盖", systemImage: "chevron.up")
                        .font(.system(size: 13 * k, weight: .bold, design: .rounded))
                        .padding(.horizontal, 18 * k)
                        .frame(minHeight: max(44, 40 * k))
                        .background(Capsule().fill(PencilInk.paper))
                        .overlay(Capsule().strokeBorder(PencilInk.ink.opacity(0.9), lineWidth: max(0.8, 1 * k)))
                }
                .buttonStyle(.plain)
                .foregroundStyle(PencilInk.ink)
                .opacity(t)
                // (Over the whole display: its foot 16 clear of the home indicator's place, 34 high.)
                .position(x: frame.width / 2, y: layout.book ? frame.height - 85 * k : (fills ? frame.height - 72 : frame.height - foot / 2))
                .accessibilityIdentifier("app.pencil.open-lid")
                .transition(.opacity)
            }
        }
        .frame(width: frame.width, height: frame.height)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pencil-lid-shut"))
    }
    /// The lid brought down over the box (from where a finger left it), then the shut box lifted and turned to be
    /// looked at.
    private func shutLidNow() {
        if asBook { shutBookLid(); return }
        guard !lidShut, !lidFlipping else { return }
        // (the turning lid drawn first where it is, then brought down)
        let drawn = lidMoving
        lidFlipping = true
        let down = {
            withAnimation(.easeIn(duration: 0.16 + 0.3 * (1 - lidTurn))) { lidTurn = 1 } completion: { lidCameDown() }
        }
        if drawn { down() } else { DispatchQueue.main.async(execute: down) }
    }
    private func lidCameDown() {
        ConsoleSounds.shared.play(.lidShut)
        ConsoleHaptics.shared.play(.faceButton, .press)
        NSLog("[pencil] the box shut, its lid looked at (no cover)")
        shutLift = 0
        lidShut = true
        // (drawn first lying where the box is, then lifted)
        DispatchQueue.main.async {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { shutLift = 1 } completion: {
                // (under the shut box now: the open box as it was)
                lidFlipping = false
                lidTurn = 0
            }
        }
    }
    /// The shut box put down where it lies, then its lid turned back over, open.
    private func openLid() {
        // (an iPad's desk: 打开盒盖 has been done, whichever way the box opens — the biscuit tin's is the book's)
        if lidShut, !lidFlipping, PadLayoutGate.allowed { deskLearn(lid: true) }
        if asBook { openBookLid(); return }
        guard lidShut, !lidFlipping else { return }
        if deskDrawer { withAnimation(.easeOut(duration: 0.2)) { deskDrawer = false } }
        lidFlipping = true
        lidTurn = 1
        // (the shut lid drawn over the box first, under the shut box; then the shut box put down onto it)
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: 0.3)) { shutLift = 0 } completion: {
                lidShut = false
                ConsoleSounds.shared.play(.lidOpen)
                ConsoleHaptics.shared.play(.smallButton, .press)
                withAnimation(.easeOut(duration: 0.42)) { lidTurn = 0 } completion: { lidFlipping = false; shutLift = 1 }
            }
        }
    }

    // MARK: The book: a phone held upright (round 34)

    /// The book (a phone held upright, PencilOpenLayout.book): its two pages side by side, the one shown filling the
    /// view; a finger drags them across (a swipe turns to the other page; at an end they give a little); 返回, the
    /// other page's tag and 合上盒盖 over them, under the status bar; the lid swinging over the box page about its
    /// hinge, or shut on it. (An AnyView, as the open box.)
    private func bookView(_ layout: PencilOpenLayout, k: Double, place: PencilOpenPlacement) -> AnyView {
        let pw = layout.pageWidth * k, ph = layout.size.height * k
        return AnyView(ZStack(alignment: .topLeading) {
            // (shut, the lid covers the page: the box is not there, nothing of it read out)
            if !lidShut {
                ZStack(alignment: .topLeading) {
                    // (round 34, the biscuit tin on the desk: its shadow on the desk, with it)
                    if onDesk(layout) { deskShadow(layout, k: k) }
                    box(layout, k: k)
                }
                .frame(width: layout.size.width * k, height: ph, alignment: .topLeading)
                .modifier(PencilPageSlid(slide: slide, page: -Double(page) * pw))
                .allowsHitTesting(!lidMoving)
            }
            if lidMoving { swingingLid(layout, k: k, turn: lidTurn) }
            if !lidShut && !lidMoving {
                pinnedTags(layout, k: k).transition(.opacity)
            }
            // (12-22: the lid come down under a thing on a finger, to be put down on, and the thing over it)
            if lidUnder && !lidShut { swingingLid(layout, k: k, turn: underTurn) }
            if lidFirst && !lidUnder && !lidShut && !lidMoving { swingingLid(layout, k: k, turn: 0.01).opacity(0.01) }
            if let taken, !lidShut, !lidMoving {
                takenThing(taken, layout, k: k)
                    .modifier(PencilPageSlid(slide: slide, page: -Double(page) * pw))
                    .id(taken.id).transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
            // (on the desk the shut tin lies on the desk: deskShut)
            if lidShut && !onDesk(layout) { shutLid(layout, k: k, fills: place.fills) }
            #if DEBUG
            // (a test's still of the lid in the middle of its swing)
            if let turn = Self.stillSwing { swingingLid(layout, k: k, turn: turn) }
            #endif
        }
        .frame(width: pw, height: ph, alignment: .topLeading)
        .clipped()
        .contentShape(Rectangle())
        .gesture(pageGesture(layout, k: k), including: lidShut || lidMoving ? .subviews : .all)
        .coordinateSpace(name: Self.still)
        .accessibilityScrollAction { edge in
            switch edge {
            case .leading: turnToPage(0)
            case .trailing: turnToPage(1)
            default: break
            }
        }
        .position(place.center))
    }

    /// The tags over both pages: 返回; the other page's (‹ 盒盖里面 on the box, 盒子 › on the lid's inside); 合上盒盖.
    private func pinnedTags(_ layout: PencilOpenLayout, k: Double) -> some View {
        let toLid = page == 1, tin = layout.cookie
        // (round 34, the biscuit tin: its tags' words a quarter larger, the tags its layout's)
        let f = tin ? PencilOpenLayout.cookieTags : 1.0, tk = k * f
        return ZStack(alignment: .topLeading) {
            paperTag(layout.back.shrunk(f), turn: -2, k: tk, id: ConsoleAppModel.barLeft, reach: PencilTagReach(above: 20, below: 8), run: { model.pop() }) {
                HStack(spacing: 3 * tk) {
                    Image(systemName: "chevron.left").font(.system(size: tagFont(9, k: tk), weight: .bold)).accessibilityHidden(true)
                    Text("返回").font(.system(size: tagFont(11, k: tk), weight: .bold, design: .rounded))
                }
            }
            .accessibilityLabel(Text("返回"))
            .accessibilityIdentifier(ConsoleAppModel.barLeft)
            paperTag(layout.pageTag.shrunk(f), turn: 0.8, k: tk, id: "pencil.page", reach: PencilTagReach(above: 20, below: 8, side: 4), run: { turnToPage(toLid ? 0 : 1) }) {
                HStack(spacing: 3 * tk) {
                    if toLid { Image(systemName: "chevron.left").font(.system(size: tagFont(9, k: tk), weight: .bold)).accessibilityHidden(true) }
                    Group {
                        if tin { toLid ? Text("盖子里面") : Text("铁盒") } else { toLid ? Text("盒盖里面") : Text("盒子") }
                    }
                    .font(.system(size: tagFont(10.5, k: tk), weight: .bold, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.7)
                    if !toLid { Image(systemName: "chevron.right").font(.system(size: tagFont(9, k: tk), weight: .bold)).accessibilityHidden(true) }
                }
            }
            .accessibilityLabel(tin ? (toLid ? Text("看盖子里面") : Text("看铁盒")) : (toLid ? Text("看盒盖里面") : Text("看盒子")))
            .accessibilityValue(tin ? (page == 0 ? Text("盖子里面") : Text("铁盒")) : (page == 0 ? Text("盒盖里面") : Text("盒子")))
            .accessibilityIdentifier("app.pencil.page")
            paperTag(layout.lidTag.shrunk(f), turn: 1.2, k: tk, id: "pencil.lid", reach: PencilTagReach(above: 20, below: 8), run: { shutLidNow() }) {
                (tin ? Text("盖上盖子") : Text("合上盒盖")).font(.system(size: tagFont(10.5, k: tk), weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .accessibilityLabel(tin ? Text("盖上盖子") : Text("合上盒盖"))
            .accessibilityIdentifier("app.pencil.lid")
        }
    }

    /// The lid swinging over the box page about its hinge (the page's left edge): its outside, darker the more it
    /// stands up, in perspective (its free edge nearer as it rises), its shadow on the box beside it.
    private func swingingLid(_ layout: PencilOpenLayout, k: Double, turn: Double) -> some View {
        let pw = layout.pageWidth * k, ph = layout.size.height * k
        return ZStack(alignment: .topLeading) {
            BookLidShade(turn: turn, width: pw, k: k)
                .frame(width: pw, height: ph, alignment: .topLeading)
            Group {
                if onDesk(layout) {
                    // (round 34, the biscuit tin on the desk: its lid bare, the tin's size, where it comes down on it)
                    let r = layout.lidOutside
                    PencilDeskBox(look: look, quarter: false)
                        .frame(width: r.width * k, height: r.height * k)
                        .position(x: (r.midX - layout.pageWidth) * k, y: r.midY * k)
                } else {
                    PencilBoxLid(interfaceRotation: nil, tall: true, hostsDrafts: false)
                }
            }
            .frame(width: pw, height: ph)
            .modifier(BookLidSwing(turn: turn))
        }
        .frame(width: pw, height: ph, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    #if DEBUG
    /// `--foldarc-pencil-swing=0.4`: the lid drawn still at that point of its swing over the box page (a test's picture).
    private static let stillSwing: Double? = ProcessInfo.processInfo.arguments.lazy
        .compactMap { $0.hasPrefix("--foldarc-pencil-swing=") ? Double($0.dropFirst("--foldarc-pencil-swing=".count)) : nil }.first
    #endif

    /// A finger dragging the pages across; let go, they go to the page it was going to (a swipe), or back. (Along
    /// the strap's place the strap turns its own pages, not the book's.)
    private func pageGesture(_ layout: PencilOpenLayout, k: Double) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .updating($paging) { _, state, _ in state = true }
            .onChanged { value in
                if pageDragFrom != value.startLocation { pageBegins(value, layout, k: k) }
                pageMoves(value)
            }
            .onEnded { value in pageEnds(value, layout, k: k) }
    }
    private func pageBegins(_ value: DragGesture.Value, _ layout: PencilOpenLayout, k: Double) {
        let dx = value.translation.width, dy = value.translation.height
        pageDragFrom = value.startLocation
        let at = CGPoint(x: value.startLocation.x / max(k, 0.01), y: value.startLocation.y / max(k, 0.01))
        let onStrap = page == 0 && abs(at.y - (layout.slots.first?.y ?? -999)) < 80 && at.x > layout.strapX0 - 12 && at.x < layout.strapX1 + 12
        // (12-22: nor while another finger carries one of the box's things)
        pageDragAcross = abs(dx) > abs(dy) * 1.2 && held == nil && !onFinger && !lidShut && !lidMoving && !onStrap
        // (it sets off from where it lies: PencilLayout.followed)
        pageDragLeast = max(12, hypot(Double(dx), Double(dy)))
    }
    private func pageMoves(_ value: DragGesture.Value) {
        guard pageDragAcross, !onFinger else { return }
        let dx = PencilLayout.followed(value.translation, from: pageDragLeast).width
        let atEnd = (page == 0 && dx > 0) || (page == 1 && dx < 0)
        pageDrag = atEnd ? dx * 0.22 : dx
    }
    private func pageEnds(_ value: DragGesture.Value, _ layout: PencilOpenLayout, k: Double) {
        let pw = layout.pageWidth * k, across = pageDragAcross && pageDragFrom == value.startLocation
        pageDragFrom = nil
        pageDragAcross = false
        guard across, !onFinger else { if pageDrag != 0 { turnToPage(page) }; return }
        let flung = value.predictedEndTranslation.width, moved = value.translation.width
        var next = page
        if flung < -pw * 0.3 || moved < -pw * 0.45 { next = 1 }
        if flung > pw * 0.3 || moved > pw * 0.45 { next = 0 }
        turnToPage(next)
    }
    /// To that page (0 the lid's inside, 1 the box).
    private func turnToPage(_ next: Int) {
        let to = min(1, max(0, next)), turned = to != page
        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) { page = to; pageDrag = 0 }
        guard turned else { return }
        ConsoleSounds.shared.play(.move)
        ConsoleHaptics.shared.play(.sliderStop, .press)
        NSLog("[pencil] the book turned to %@", to == 0 ? "the lid's inside" : "the box")
    }
    /// The page what the keys' cursor is on lies on: 0 the lid's inside, 1 the box; nil, over both.
    static func bookPage(of focus: String?) -> Int? {
        guard let focus else { return nil }
        if let entry = PencilEntry.from(focus: focus) {
            if case .thing = entry { return 1 }
            return 0
        }
        if ["pencil.mirror", "pencil.card", "pencil.photo", "pencil.notes", "pencil.write", "pencil.timetable", "pencil.pages"].contains(focus) { return 0 }
        if focus.hasPrefix("pencil.tool.") || focus.hasPrefix("pencil.butt.") || ["pencil.shavings", "pencil.rack", "pencil.layer"].contains(focus) { return 1 }
        return nil
    }
    /// 合上盒盖: on the lid's page, the box turned to first; then the lid swings over it about the hinge and comes
    /// down on it (the box shut, its lid as the cover shows it).
    private func shutBookLid() {
        guard !lidShut, !lidFlipping else { return }
        lidFlipping = true
        let swing = {
            withAnimation(.easeIn(duration: 0.42)) { lidTurn = 1 } completion: { bookLidCameDown() }
        }
        if page != 1 || pageDrag != 0 {
            withAnimation(.easeInOut(duration: 0.26)) { page = 1; pageDrag = 0 } completion: { swing() }
        } else {
            DispatchQueue.main.async(execute: swing)
        }
    }
    private func bookLidCameDown() {
        ConsoleSounds.shared.play(.lidShut)
        ConsoleHaptics.shared.play(.faceButton, .press)
        NSLog("[pencil] the box shut: its lid swung over the box page")
        if onDeskBook {
            // (round 34, the biscuit tin on the desk: drawn first lying on the page, then put down on the desk)
            shutLift = 0
            lidShut = true
            lidTurn = 0
            DispatchQueue.main.async {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.86)) { shutLift = 1 } completion: { lidFlipping = false }
            }
            return
        }
        lidShut = true
        lidFlipping = false
        lidTurn = 0
    }
    /// Round 34: the biscuit tin a page at a time on the desk (an iPad held upright).
    private var onDeskBook: Bool { asBook && look.style == .cookie && PadLayoutGate.allowed && noCover }
    /// 打开盒盖 (or the latch): the lid swings back about the hinge, off the box page.
    private func openBookLid() {
        guard lidShut, !lidFlipping else { return }
        if onDeskBook {
            // (round 34, on the desk: the shut tin taken back onto its page first, then its lid swings off)
            if deskDrawer { withAnimation(.easeOut(duration: 0.2)) { deskDrawer = false } }
            lidFlipping = true
            page = 1
            pageDrag = 0
            withAnimation(.easeInOut(duration: 0.3)) { shutLift = 0 } completion: {
                lidTurn = 1
                lidShut = false
                ConsoleSounds.shared.play(.lidOpen)
                ConsoleHaptics.shared.play(.smallButton, .press)
                NSLog("[pencil] the box opened: its lid swung back")
                withAnimation(.easeOut(duration: 0.45)) { lidTurn = 0 } completion: { lidFlipping = false; shutLift = 1 }
            }
            return
        }
        lidFlipping = true
        page = 1
        pageDrag = 0
        lidTurn = 1
        lidShut = false
        ConsoleSounds.shared.play(.lidOpen)
        ConsoleHaptics.shared.play(.smallButton, .press)
        NSLog("[pencil] the box opened: its lid swung back")
        withAnimation(.easeOut(duration: 0.45)) { lidTurn = 0 } completion: { lidFlipping = false }
    }

    // MARK: The rack and its red button

    /// The rack, lying flat in its recess or sprung up (the pencils not in the
    /// grooves standing in it: butts), as the red button last left it.
    private func rack(_ layout: PencilOpenLayout, k: Double) -> some View {
        let rect = layout.rack
        return ZStack {
            PencilImages.image(layout.rackFile, look: look).resizable().opacity(rackUp ? 0 : 1)
            PencilImages.image(layout.rackUpFile, look: look).resizable().opacity(rackUp ? 1 : 0)
                .scaleEffect(rackUp ? 1 : 0.96)
        }
        .frame(width: rect.width * k, height: rect.height * k)
        .position(x: rect.midX * k, y: rect.midY * k)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func redButton(_ layout: PencilOpenLayout, k: Double) -> some View {
        Button { model.focus = "pencil.rack"; toggleRack() } label: {
            PencilImages.image("pencilbox-open-button.png").resizable()
                .frame(width: 64 * k, height: 64 * k)
                .frame(width: 48 * k, height: 48 * k)
                .contentShape(Circle())
                .overlay { if model.focusKeyed, model.focus == "pencil.rack" { PencilCursorGlow(shape: Circle(), s: k) } }
        }
        .buttonStyle(PencilPushStyle())
        .position(x: layout.button.x * k, y: layout.button.y * k)
        .accessibilityLabel(Text("红按钮"))
        .accessibilityValue(rackUp ? Text("笔架弹起来了") : Text("笔架放平"))
        .accessibilityIdentifier("app.pencil.rack")
        .overlay(alignment: .topLeading) { rackLabel(layout, k: k) }
    }

    /// 笔架, printed beside its button (upright: down the narrow strip right of it; held across: under it). Down the
    /// strip a short name (Chinese: two characters) is stacked a character at a time; a longer one (English) is
    /// turned to read downwards, kept within the rack's row (84 units tall).
    private func rackLabel(_ layout: PencilOpenLayout, k: Double) -> some View {
        let name = String(localized: "笔架")
        let font = Font.system(size: 10 * k, weight: .bold, design: .rounded)
        let ink = PencilInk.ink.opacity(0.78)
        return Group {
            if layout.toolsAcross || layout.book {
                Text(verbatim: name).font(font).foregroundStyle(ink)
            } else if name.count <= 3 {
                VStack(spacing: 0) {
                    ForEach(Array(name.enumerated()), id: \.offset) { _, character in Text(verbatim: String(character)) }
                }
                .font(font).foregroundStyle(ink)
            } else {
                Text(verbatim: name).font(font).foregroundStyle(ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .frame(width: 78 * k)
                    .rotationEffect(.degrees(90))
            }
        }
        .position(x: (layout.button.x + (layout.toolsAcross || layout.book ? 0 : 39)) * k, y: (layout.button.y + (layout.toolsAcross || layout.book ? 36 : 0)) * k)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func toggleRack() {
        withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) { rackUp.toggle() }
        ConsoleSounds.shared.play(rackUp ? .select : .back)
        ConsoleHaptics.shared.play(.faceButton)
        if rackUp { model.say(store.rack.isEmpty ? String(localized: "笔架立起来了（铅笔都拿出来了）") : String(localized: "笔架立起来了：点一支拿出来，拖一支过来插回去")) }
        else { model.say(String(localized: "笔架放平了")) }
    }

    // MARK: The tools: the ruler, the pencils, the sharpener, the rack's pencils

    /// Where a tool lies: its back, and which way it points (down the channel).
    private struct Pose { var back: CGPoint; var axis: CGVector }
    private func channel(_ layout: PencilOpenLayout) -> CGVector { layout.toolsAcross ? CGVector(dx: 0, dy: 1) : CGVector(dx: 1, dy: 0) }
    /// In its groove: the ruler's, or a pencil's of the two beside it (a pencil standing in the rack: the
    /// first's, only the way it points counts).
    private func lying(_ tool: PencilTool, _ layout: PencilOpenLayout) -> Pose {
        let line = tool == .ruler ? layout.rulerLine : layout.grooveLines[store.groove(of: tool) ?? 0]
        return layout.toolsAcross ? Pose(back: CGPoint(x: line, y: layout.toolBack), axis: channel(layout))
                                  : Pose(back: CGPoint(x: layout.toolBack, y: line), axis: channel(layout))
    }
    /// From a pencil's back to its point, in points of the drawing.
    private func reach(_ tool: PencilTool, _ layout: PencilOpenLayout) -> Double {
        (PencilToolArt.bodyLength * store.length(tool) + PencilToolArt.tip.width) * layout.toolScale
    }
    /// A pencil in the sharpener: its point pushed into the hole, most of the cone inside.
    private func sharpeningBack(_ tool: PencilTool, _ layout: PencilOpenLayout) -> CGPoint {
        let way = channel(layout), inside = PencilToolArt.tip.width * 0.55 * layout.toolScale, r = reach(tool, layout)
        return CGPoint(x: layout.hole.x - way.dx * (r - inside), y: layout.hole.y - way.dy * (r - inside))
    }
    private var sharpening: PencilTool? { held?.inSharpener == true ? held?.tool : nil }

    /// A tool drawn at a pose (`template`: its shape only).
    private func toolPicture(_ tool: PencilTool, at p: Pose, layout: PencilOpenLayout, k: Double, template: Bool = false) -> some View {
        let ts = layout.toolScale, left = store.length(tool)
        let size = PencilToolPicture.size(tool, left: left)
        let inset = tool == .ruler ? 1.0 : PencilToolArt.bodyBack
        let mid = (size.width / 2 - inset) * ts
        return PencilToolPicture(tool: tool, left: left, k: k * ts, template: template)
            .rotationEffect(.radians(atan2(p.axis.dy, p.axis.dx)))
            .position(x: (p.back.x + p.axis.dx * mid) * k, y: (p.back.y + p.axis.dy * mid) * k)
    }

    /// The ruler in its groove, or a pencil in one of the two beside it; while it is on the cover, the hollow
    /// it left there. A tap puts it on the cover or takes it back; a pencil held and dragged goes into the
    /// sharpener, or, let go of over the rack, back into the rack.
    @ViewBuilder private func tool(_ tool: PencilTool, _ layout: PencilOpenLayout, k: Double) -> some View {
        let onLid = store.onLid(tool), p = lying(tool, layout), id = "pencil.tool.\(tool.rawValue)"
        if onLid {
            ZStack {
                toolPicture(tool, at: p, layout: layout, k: k, template: true).foregroundStyle(PencilInk.hollowLit.opacity(0.75)).offset(x: 1 * k, y: 1 * k)
                toolPicture(tool, at: p, layout: layout, k: k, template: true).foregroundStyle(PencilInk.hollowShade.opacity(0.55)).offset(x: -1 * k, y: -1 * k)
                toolPicture(tool, at: p, layout: layout, k: k, template: true).foregroundStyle(PencilInk.floor)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        } else {
            toolPicture(tool, at: p, layout: layout, k: k)
                .shadow(color: Color(red: 0.24, green: 0.16, blue: 0.08).opacity(0.3), radius: 1.0 * k, x: 1.6 * k, y: 2.2 * k)
                .opacity(held?.tool == tool ? 0 : 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        // what a finger takes: the tool's length, a little wider than it is thick
        let size = PencilToolPicture.size(tool, left: store.length(tool))
        let length = size.width * layout.toolScale, thick = max(28, size.height * layout.toolScale + 8)
        let inset = (tool == .ruler ? 1.0 : PencilToolArt.bodyBack) * layout.toolScale
        let center = CGPoint(x: p.back.x + p.axis.dx * (length / 2 - inset), y: p.back.y + p.axis.dy * (length / 2 - inset))
        let shape = RoundedRectangle(cornerRadius: 6 * k, style: .continuous)
        let area = Color.clear
            .frame(width: length * k, height: thick * k)
            .contentShape(shape)
            .overlay { if model.focusKeyed, model.focus == id { PencilCursorGlow(shape: shape, s: k) } }
            .onTapGesture { model.focus = id; if onLid { takeOffTool(tool) } else { stickTool(tool) } }
        Group {
            if tool.isPencil {
                area.modifier(drag(tool, layout, k: k, fromRack: false, on: !onLid))
            } else {
                area.contextMenu {
                    Text(verbatim: tool.use)
                    if onLid {
                        Button { takeOffTool(tool) } label: { Label("放回铅笔盒", systemImage: "tray.and.arrow.down") }
                    } else {
                        Button { stickTool(tool) } label: { Label("贴到盒盖上", systemImage: "pin") }
                    }
                }
            }
        }
            .rotationEffect(.radians(atan2(p.axis.dy, p.axis.dx)))
            .position(x: center.x * k, y: center.y * k)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: tool.title))
            .accessibilityValue(Text(verbatim: toolValue(tool)))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { if onLid { takeOffTool(tool) } else { stickTool(tool) } }
            .accessibilityAction(named: Text("削一削")) { if tool.isPencil { turnOnce(tool) } }
            .accessibilityAction(named: look.style == .cookie ? Text("插回小圆格") : Text("插回笔架")) { if tool.isPencil, !onLid { putBackPencil(tool) } }
            .accessibilityIdentifier("app.\(id)")
    }
    private func toolValue(_ tool: PencilTool) -> String {
        // (round 34: the biscuit tin's pencils stand in its cups)
        let stood = look.style == .cookie ? String(localized: "小圆格里") : String(localized: "笔架上")
        let place = store.onLid(tool) ? String(localized: "盒盖上") : (store.inRack(tool) ? stood : String(localized: "托盘里"))
        guard tool.isPencil else { return place }
        return String(localized: "\(place)，还剩 \(Int((store.length(tool) * 100).rounded()))%")
    }

    /// The pencils standing in the rack while it is up, each in its own hole, seen end on: a tap takes one out
    /// into a groove; one dragged out goes there when it is let go of (by way of the sharpener, if it is
    /// brought there). A pencil from a groove held over the rack shows where it will stand.
    @ViewBuilder private func butts(_ layout: PencilOpenLayout, k: Double) -> some View {
        if rackUp || layout.cups {
            ForEach(store.rack) { pencil in butt(pencil, layout, k: k).transition(.opacity) }
            if let h = held, h.overRack, !h.fromRack {
                buttPicture(h.tool, layout, k: k).opacity(0.5).allowsHitTesting(false).accessibilityHidden(true)
            }
        }
    }
    private func buttPicture(_ pencil: PencilTool, _ layout: PencilOpenLayout, k: Double) -> some View {
        let hole = layout.rackHoles[pencil.hole ?? 0], s = layout.toolScale
        let size = PencilToolArt.butt, mid = PencilToolArt.buttMiddle
        return PencilImages.image(pencil.buttFile).resizable()
            .frame(width: size.width * s * k, height: size.height * s * k)
            .position(x: (hole.x + (size.width / 2 - mid.x) * s) * k, y: (hole.y + (size.height / 2 - mid.y) * s) * k)
    }
    private func butt(_ pencil: PencilTool, _ layout: PencilOpenLayout, k: Double) -> some View {
        let hole = layout.rackHoles[pencil.hole ?? 0], id = "pencil.butt.\(pencil.rawValue)"
        // (what a finger takes: the hole and round it, most of the way to the next)
        let pitch = layout.rackHoles.count > 1 ? hypot(layout.rackHoles[1].x - layout.rackHoles[0].x, layout.rackHoles[1].y - layout.rackHoles[0].y) : 55.5
        let w = layout.toolsAcross ? 70.0 : pitch - 4, h = layout.toolsAcross ? pitch - 4 : 70.0
        let shape = RoundedRectangle(cornerRadius: 8 * k, style: .continuous)
        return ZStack {
            buttPicture(pencil, layout, k: k)
                .opacity(held?.tool == pencil ? 0 : 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            Color.clear
                .frame(width: w * k, height: h * k)
                .contentShape(shape)
                .overlay { if model.focusKeyed, model.focus == id { PencilCursorGlow(shape: shape, s: k) } }
                .onTapGesture { model.focus = id; takeOutPencil(pencil) }
                .modifier(drag(pencil, layout, k: k, fromRack: true))
                .position(x: hole.x * k, y: hole.y * k)
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: pencil.title))
                .accessibilityValue(Text(verbatim: toolValue(pencil)))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { takeOutPencil(pencil) }
                .accessibilityIdentifier("app.\(id)")
        }
    }
    /// A pencil out of the rack into a groove (to make room, the one taken out before goes back).
    private func takeOutPencil(_ pencil: PencilTool) {
        let done = withAnimation(.spring(response: 0.4, dampingFraction: 0.78)) { store.takeOut(pencil) }
        guard let done else { return }
        model.focus = "pencil.tool.\(pencil.rawValue)"
        ConsoleSounds.shared.play(.click)
        ConsoleHaptics.shared.play(.smallButton, .press)
        if let back = done.back {
            model.say(look.style == .cookie ? String(localized: "拿出了\(pencil.title)，\(back.title)插回小圆格了") : String(localized: "拿出了\(pencil.title)，\(back.title)插回笔架了"))
        }
        else { model.say(String(localized: "拿出了\(pencil.title)")) }
    }
    /// A pencil from its groove back into the rack (sprung up first if it lay flat).
    private func putBackPencil(_ pencil: PencilTool) {
        guard store.groove(of: pencil) != nil, !store.onLid(pencil) else { return }
        if !rackUp && look.style != .cookie { withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) { rackUp = true } }
        withAnimation(.easeOut(duration: 0.25)) { store.putBack(pencil) }
        if model.focus == "pencil.tool.\(pencil.rawValue)" { model.focus = "pencil.butt.\(pencil.rawValue)" }
        ConsoleSounds.shared.play(.click)
        ConsoleHaptics.shared.play(.smallButton, .press)
        model.say(look.style == .cookie ? String(localized: "\(pencil.title)插回小圆格了") : String(localized: "\(pencil.title)插回笔架了"))
    }

    /// Held by a finger: it lies down the channel and follows the finger; its point brought to the sharpener's
    /// hole, it goes in (and is sharpened while it is held there). Out of a groove, let go of over the rack it
    /// goes into the rack, anywhere else back to its groove; out of the rack, let go of anywhere off it, it
    /// goes into a groove.
    /// (12-22: DragToItsEnd. A drag the system took away left the pencil in the air, and one in the sharpener went on
    /// being sharpened. One pencil at a time, whichever fingers are on them.)
    private func drag(_ tool: PencilTool, _ layout: PencilOpenLayout, k: Double, fromRack: Bool, on: Bool = true) -> DragToItsEnd {
        DragToItsEnd(space: Self.space, on: on, begin: { value in
                guard held == nil else { return false }
                let way = channel(layout)
                let start = CGPoint(x: value.startLocation.x / k, y: value.startLocation.y / k)
                // (in a groove it is taken where the finger is; out of the rack, by its middle)
                let back = lying(tool, layout).back
                let grab = fromRack ? CGVector(dx: -way.dx * reach(tool, layout) * 0.45, dy: -way.dy * reach(tool, layout) * 0.45)
                                    : CGVector(dx: back.x - start.x, dy: back.y - start.y)
                heldAt.p = CGPoint(x: start.x + grab.dx, y: start.y + grab.dy)
                held = Held(tool: tool, grab: grab, inSharpener: false, fromRack: fromRack, overRack: fromRack)
                model.focus = fromRack ? "pencil.butt.\(tool.rawValue)" : "pencil.tool.\(tool.rawValue)"
                ConsoleHaptics.shared.play(.smallButton, .press)
                return true
            }, moved: { value in
                let gone = PencilLayout.followed(value.translation, from: DragToItsEnd.least)
                let at = CGPoint(x: (value.startLocation.x + gone.width) / k, y: (value.startLocation.y + gone.height) / k)
                let way = channel(layout)
                guard var h = held, h.tool == tool else { return }
                let back = CGPoint(x: at.x + h.grab.dx, y: at.y + h.grab.dy)
                heldAt.p = back
                let r = reach(tool, layout)
                let point = CGPoint(x: back.x + way.dx * r, y: back.y + way.dy * r)
                let near = hypot(point.x - layout.hole.x, point.y - layout.hole.y) < (h.inSharpener ? 46 : 30)
                if near && !h.inSharpener { ConsoleSounds.shared.play(.click); ConsoleHaptics.shared.play(.faceButton, .press) }
                h.inSharpener = near
                // (over the rack: the finger on it; a pencil from a groove springs it up if it lies flat)
                let over = !near && layout.rack.contains(at)
                if over && !h.overRack && !h.fromRack {
                    ConsoleHaptics.shared.play(.smallButton, .press)
                    if !rackUp && !layout.cups {
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.62)) { rackUp = true }
                        ConsoleSounds.shared.play(.select)
                    }
                }
                h.overRack = over
                if h != held { held = h }
            }, ended: { _ in
                guard let h = held, h.tool == tool else { return }
                if h.inSharpener { ConsoleHaptics.shared.play(.smallButton, .release) }
                withAnimation(.spring(response: 0.38, dampingFraction: 0.72)) { held = nil }
                if h.fromRack && !h.overRack { takeOutPencil(tool) }
                else if !h.fromRack && h.overRack { putBackPencil(tool) }
                // a stub that would not sharpen any more: put back, it is a new pencil
                if stub == tool {
                    stub = nil
                    withAnimation(.easeOut(duration: 0.3)) { store.newPencil(tool) }
                    model.say(String(localized: "换了一支新的\(tool.title)"))
                }
            })
    }

    /// The pencil a finger holds, over everything in the box; in the sharpener, its point hidden in the hole.
    @ViewBuilder private func heldPencil(_ layout: PencilOpenLayout, k: Double) -> some View {
        if let h = held {
            Group {
                if h.inSharpener {
                    heldPicture(h.tool, back: sharpeningBack(h.tool, layout), layout, k: k)
                        .rotationEffect(.degrees(wobble ? 0.5 : -0.5), anchor: UnitPoint(x: layout.hole.x / layout.size.width, y: layout.hole.y / layout.size.height))
                        .mask(alignment: .topLeading) {
                            Rectangle().frame(width: (layout.toolsAcross ? layout.size.width : layout.hole.x) * k,
                                              height: (layout.toolsAcross ? layout.hole.y : layout.size.height) * k)
                        }
                } else {
                    PencilAt(place: heldAt) { back in heldPicture(h.tool, back: back, layout, k: k) }
                }
            }
            .frame(width: layout.size.width * k, height: layout.size.height * k, alignment: .topLeading)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
    private func heldPicture(_ tool: PencilTool, back: CGPoint, _ layout: PencilOpenLayout, k: Double) -> some View {
        toolPicture(tool, at: Pose(back: back, axis: channel(layout)), layout: layout, k: k)
            .shadow(color: Color(red: 0.24, green: 0.16, blue: 0.08).opacity(0.3), radius: 2.2 * k, x: 3 * k, y: 4.5 * k)
    }

    /// Held in the sharpener: a turn every so often, the pencil a little shorter each time.
    private func sharpen(_ tool: PencilTool) async {
        model.say(String(localized: "按住别松手，在削\(tool.title)"))
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(PencilSharpening.turnSeconds))
            guard !Task.isCancelled, sharpening == tool else { return }
            if !turnOnce(tool) { return }
        }
    }
    @discardableResult private func turnOnce(_ tool: PencilTool) -> Bool {
        let done = withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) { store.sharpen(tool) }
        guard done.turned else {
            ConsoleHaptics.shared.play(.sliderStop, .press)
            stub = tool
            model.say(String(localized: "这支\(tool.title)只剩一小截了，削不动了：松手放回去，换一支新的"))
            return false
        }
        withAnimation(.linear(duration: 0.08)) { wobble.toggle() }
        ConsoleSounds.shared.play(.sharpen)
        ConsoleHaptics.shared.play(.smallButton, .press)
        return true
    }

    /// The curls of shaving in the sharpener (a new one drops out of the blade's slot into them); a tap puts the
    /// newest on the cover.
    private func shavings(_ layout: PencilOpenLayout, k: Double) -> some View {
        let r = layout.shavings, ts = layout.toolScale, size = PencilToolArt.shaving
        let count = store.sharpener.count
        return ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                ForEach(store.sharpener) { bit in
                    let at = CGPoint(x: r.minX + bit.x * r.width, y: r.minY + bit.y * r.height)
                    PencilImages.image(bit.tool.shavingFile(bit.shape)).resizable()
                        .frame(width: size.width * ts * k, height: size.height * ts * k)
                        .rotationEffect(.radians(bit.turn))
                        .shadow(color: Color(red: 0.24, green: 0.16, blue: 0.08).opacity(0.25), radius: 0.6 * k, x: 0.8 * k, y: 1.0 * k)
                        .position(x: at.x * k, y: at.y * k)
                        .transition(.asymmetric(insertion: .offset(x: (layout.hole.x - at.x) * k, y: (layout.hole.y - at.y) * k).combined(with: .scale(scale: 0.4)),
                                                removal: .scale(scale: 1.3).combined(with: .opacity)))
                }
            }
            .frame(width: layout.size.width * k, height: layout.size.height * k, alignment: .topLeading)
            .mask(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 8 * k, style: .continuous)
                    .frame(width: r.width * k, height: (r.height + 6) * k)
                    .offset(x: r.minX * k, y: (r.minY - 6) * k)
            }
            .allowsHitTesting(false)
            Button { model.focus = "pencil.shavings"; stickShaving() } label: {
                Color.clear.frame(width: r.width * k, height: r.height * k).contentShape(Rectangle())
                    .overlay { if model.focusKeyed, model.focus == "pencil.shavings" { PencilCursorGlow(shape: RoundedRectangle(cornerRadius: 8 * k), s: k) } }
            }
            .buttonStyle(.plain)
            .contextMenu {
                Button { stickShaving() } label: { Label("贴一片到盒盖上", systemImage: "pin") }
                Button(role: .destructive) { withAnimation { store.emptySharpener() }; model.say(String(localized: "木屑倒掉了")) } label: { Label("倒掉", systemImage: "trash") }
            }
            .position(x: r.midX * k, y: r.midY * k)
            .accessibilityLabel(Text("卷笔刀里的木屑"))
            .accessibilityValue(Text(verbatim: String(localized: "\(count) 片")))
            .accessibilityIdentifier("app.pencil.shavings")
        }
    }
    private func stickShaving() {
        let done = withAnimation(.easeOut(duration: 0.2)) { store.stickShaving() }
        if done {
            ConsoleSounds.shared.play(.click)
            model.say(String(localized: "一片木屑贴到盒盖上了"))
        } else {
            ConsoleHaptics.shared.play(.sliderStop, .press)
            model.say(String(localized: "卷笔刀里还没有木屑：按住一支铅笔，拖到卷笔刀里削一削"))
        }
    }
    private func stickTool(_ tool: PencilTool) {
        withAnimation(.easeOut(duration: 0.2)) { store.stick(tool) }
        ConsoleSounds.shared.play(.click)
        model.say(String(localized: "贴到盒盖上了"))
    }
    private func takeOffTool(_ tool: PencilTool) {
        if let piece = store.lid.first(where: { $0.kind == .tool && $0.tool == tool }) { withAnimation(.easeOut(duration: 0.2)) { store.takeOff(piece.id) } }
        ConsoleSounds.shared.play(.back)
        model.say(String(localized: "放回铅笔盒了"))
    }

    // MARK: One of the box's things out of its well, on a finger (12-22)

    /// How fast a finger goes across (points a second) that turns the book's page from over a thing and does not take
    /// it; how far across it goes, and in how long, to be a swipe after all; when the lid comes at the soonest.
    private static let swift = 600.0, swipeWay = 80.0, swipeTime = 0.24, lidAfter = 0.3

    /// One of the box's things is on a finger.
    private var onFinger: Bool { taken != nil && takenPlace.hold == .finger }
    /// A finger on one of the box's things in its well takes it along. One that goes across as fast as a swipe turns the
    /// book's page, as one on a bare place does, and so does one on the hollow of a thing that is on the lid; one that
    /// turns out to be a swipe a moment later lets the thing go back into its well, and has the page from there on. (On
    /// the thing's own button: in a gesture of the page round it a finger's moves came only once it was lifted, all at
    /// once.)
    private func takeDrag(_ spot: Spot, in well: CGRect, _ layout: PencilOpenLayout, k: Double) -> DragToItsEnd {
        DragToItsEnd(space: layout.book ? Self.still : Self.space, onButton: true, begin: { value in
            guard !onFinger else { return false }
            // (to the right: the other page lies there)
            let way = value.translation
            let swipe = layout.book && way.width > abs(way.height) * 1.2 && value.velocity.width >= Self.swift
            if !swipe, let thing = takeable(spot, in: well) { takeUp(thing, layout) }
            else if layout.book { pageBegins(value, layout, k: k) }
            else { return false }
            takenPlace.drags(spot.thing)
            return true
        }, moved: { value in
            guard onFinger, let now = taken, now.thing == spot.thing else { pageMoves(value); return }
            let dx = value.translation.width
            if layout.book, !lidUnder, dx > Self.swipeWay, dx > abs(value.translation.height) * 3, Date().timeIntervalSince(now.since) < Self.swipeTime {
                putBackTaken()
                pageBegins(value, layout, k: k)
                pageMoves(value)
            } else {
                carryTaken(PencilLayout.followed(value.translation, from: DragToItsEnd.leastOnButton), layout, k: k)
            }
        }, ended: { value in
            takenPlace.lifts()
            guard onFinger, let now = taken, now.thing == spot.thing else { pageEnds(value, layout, k: k); return }
            // (a short swipe, over before it had gone that far, and still going as the finger was lifted)
            let dx = value.translation.width
            if layout.book, !lidUnder, dx > Self.swipeWay / 2, dx > abs(value.translation.height) * 3, value.velocity.width >= Self.swift / 2,
               Date().timeIntervalSince(now.since) < Self.swipeTime {
                putBackTaken()
                turnToPage(0)
            } else {
                letGoTaken(layout)
            }
        })
    }
    /// The thing there, if a finger can take it: it lies in its well, and nothing else is being done.
    private func takeable(_ spot: Spot, in well: CGRect) -> Taken? {
        // (one on its way back to its well is no longer on a finger)
        guard !lidShut, !lidMoving, pageDrag == 0, held == nil, taken == nil || takenPlace.hold == .home, swapping == nil, sheet == nil,
              store.has(spot.thing), !store.onLid(spot.thing) else { return nil }
        return Taken(thing: spot.thing, home: CGPoint(x: Double(well.midX) + spot.dx, y: Double(well.midY) + spot.dy), well: well, u: spot.u, turn: spot.turn)
    }
    private func takeUp(_ thing: Taken, _ layout: PencilOpenLayout) {
        played[thing.thing] = nil
        handledNew.insert(thing.thing)
        takenPlace.at = thing.home
        takenPlace.hold = .finger
        taken = thing
        model.focus = PencilEntry.thing(thing.thing).id
        ConsoleHaptics.shared.play(.smallButton, .press)
        // (out of its well and held still there: the lid comes all the same)
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.lidAfter + 0.05) { if taken?.id == thing.id { lidComes(layout) } }
    }
    /// A phone's: the lid lies over this page once it is shut.
    private func lidLies(_ layout: PencilOpenLayout) -> Bool { layout.tallLid && !onDesk(layout) }
    /// What a thing is carried about in: the page that shows, or all of the open box (points of the drawing).
    private func takenRoom(_ layout: PencilOpenLayout) -> CGRect {
        layout.book ? CGRect(x: Double(page) * layout.pageWidth, y: 0, width: layout.pageWidth, height: Double(layout.size.height)) : CGRect(origin: .zero, size: layout.size)
    }
    /// `way`: how far it has come from its well with the finger (points).
    private func carryTaken(_ way: CGSize, _ layout: PencilOpenLayout, k: Double) {
        guard let now = taken, takenPlace.hold == .finger else { return }
        let room = takenRoom(layout)
        let at = PencilLayout.spot(CGPoint(x: now.home.x + way.width / max(k, 0.01) - room.minX, y: now.home.y + way.height / max(k, 0.01) - room.minY), on: room.size, tall: layout.tallLid)
        takenPlace.at = CGPoint(x: at.x + room.minX, y: at.y + room.minY)
        lidComes(layout)
    }
    /// The thing is out of its well: the lid comes down over the box under it, to be put down on where it is wanted.
    private func lidComes(_ layout: PencilOpenLayout) {
        guard lidLies(layout), !lidUnder, let now = taken, takenPlace.hold == .finger, !now.well.contains(takenPlace.at),
              Date().timeIntervalSince(now.since) > Self.lidAfter else { return }
        bringLid(layout)
    }
    private func bringLid(_ layout: PencilOpenLayout) {
        lidUnder = true
        underTurn = 0
        underCame = false
        // (drawn first standing open, then brought down)
        DispatchQueue.main.async {
            withAnimation(.easeIn(duration: 0.3)) { underTurn = 1 } completion: {
                guard lidUnder, underTurn == 1 else { return }
                underCame = true
                ConsoleSounds.shared.play(.lidShut)
                ConsoleHaptics.shared.play(.faceButton, .press)
                layTaken(layout)
            }
        }
    }
    /// Let go of: over its well, it goes back into it; anywhere else, onto the lid. On a phone it lies on the lid that has
    /// come under it, just there, and the box is shut.
    private func letGoTaken(_ layout: PencilOpenLayout) {
        guard let now = taken, takenPlace.hold == .finger else { return }
        guard lidUnder || !now.well.contains(takenPlace.at), !lidShut, !lidMoving else { putBackTaken(); return }
        ConsoleHaptics.shared.play(.smallButton, .release)
        if lidLies(layout) {
            takenPlace.hold = .lid
            // (once it has come down onto the lid: PencilTakenThing's spring)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24) { if taken?.id == now.id { layTaken(layout) } }
            if !lidUnder { bringLid(layout) }
            return
        }
        store.stick(now.thing)
        withAnimation(.easeOut(duration: 0.2)) { taken = nil }
        takenPlace.hold = .home
        ConsoleSounds.shared.play(now.thing.isMagnet ? .magnet : .click)
        model.say(String(localized: "贴到盒盖上了"))
    }
    /// Let go of, and the lid all the way down under it: it is one of the lid's things now, and the lid is shut (as the
    /// lid under it was drawn, so nothing moves).
    private func layTaken(_ layout: PencilOpenLayout) {
        guard let now = taken, takenPlace.hold == .lid, underCame else { return }
        let room = takenRoom(layout), y = Double(takenPlace.at.y - room.minY) / Double(room.height)
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            store.stick(now.thing, x: Double(takenPlace.at.x - room.minX) / Double(room.width), y: PencilLidPlacement.keptY(y, tall: true),
                        tallY: PencilLidPlacement.tallSpot(y, tall: true), angle: now.turn)
            lidShut = true
            taken = nil
            lidUnder = false
            underTurn = 0
            underCame = false
        }
        takenPlace.hold = .home
        ConsoleSounds.shared.play(now.thing.isMagnet ? .magnet : .click)
        NSLog("[pencil] the box shut under a thing carried out of it")
    }
    private func putBackTaken() {
        guard let now = taken, takenPlace.hold == .finger else { return }
        ConsoleHaptics.shared.play(.smallButton, .release)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
            takenPlace.at = now.home
            takenPlace.hold = .home
        } completion: {
            if taken?.id == now.id { taken = nil }
        }
        guard lidUnder else { return }
        underCame = false
        withAnimation(.easeOut(duration: 0.24)) { underTurn = 0 } completion: { if underTurn == 0 { lidUnder = false } }
    }
    /// The thing on the finger; a phone's lid is as big as the page.
    private func takenThing(_ now: Taken, _ layout: PencilOpenLayout, k: Double) -> AnyView {
        AnyView(PencilTakenThing(thing: now.thing, u: now.u, onLid: lidUnder ? layout.pageWidth / Double(PencilArt.lid.width) : nil, turn: now.turn, k: k, place: takenPlace)
            .frame(width: layout.size.width * k, height: layout.size.height * k))
    }

    // MARK: The wells

    @ViewBuilder private func well(_ layout: PencilOpenLayout, _ index: Int, k: Double) -> some View {
        let rect = layout.wells[index], spots = layout.spots(layer: tray)[index]
        if let first = spots.first, !spots.contains(where: { store.has($0.thing) }), let source = first.thing.source {
            missing(rect, spots: spots, title: first.thing.title, source: source, k: k)
        } else {
            ForEach(spots, id: \.thing) { spot in thing(spot, in: rect, layout, k: k) }
            // (12-15: a well of two or three things too, once all it has are on the lid: it read as a well whose
            // things are still to come)
            if allOnLid(spots.map(\.thing)) {
                Text("在盒盖上").font(.system(size: 9.5 * k, weight: .medium, design: .rounded)).foregroundStyle(PencilInk.pencil.opacity(0.85))
                    .position(x: rect.midX * k, y: (rect.maxY - 12) * k)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    /// One of the box's things in its well, or, while it is on the cover, the hollow it left.
    private func thing(_ spot: Spot, in rect: CGRect, _ layout: PencilOpenLayout, k: Double) -> some View {
        let art = spot.thing.art, u = spot.u * k
        let onLid = store.onLid(spot.thing)
        // (12-22: on a finger, the hollow it left is there too)
        let away = onLid || taken?.thing == spot.thing
        let entry = PencilEntry.thing(spot.thing)
        let w = art.size.width * u, h = art.size.height * u
        let shape = RoundedRectangle(cornerRadius: 6 * k, style: .continuous)
        return Button {
            // (12-22: a finger that has dragged is no touch on it, wherever it is lifted)
            guard takenPlace.dragged != spot.thing, taken?.thing != spot.thing else { return }
            if onLid { takeOff(entry) } else { touch(spot.thing) }
        } label: {
            ZStack {
                if away {
                    hollow(art.file, w: w, h: h, k: k)
                } else {
                    PencilImages.image(art.shadowFile).resizable().frame(width: w, height: h)
                        .offset(Self.unturned(CGSize(width: art.shadow.width * u, height: art.shadow.height * u), by: spot.turn))
                    ZStack {
                        if spot.thing.play != nil {
                            PencilThingFace(thing: spot.thing, k: u, played: played[spot.thing])
                        } else {
                            PencilImages.image(art.file).resizable()
                        }
                        if spot.thing == .calendar { PencilCalendarPage(k: u) }
                    }
                    .frame(width: w, height: h)
                }
                if !away, isNew(spot.thing) {
                    Text("新").font(.system(size: 7.5 * k, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                        .padding(.horizontal, 3.5 * k).background(Color(red: 0.78, green: 0.24, blue: 0.2), in: Capsule())
                        .rotationEffect(.radians(-spot.turn))
                        .offset(x: w * 0.3, y: -h * 0.3)
                }
            }
            // (the touch: about what is drawn; the picture's edges are its shadow's room)
            .frame(width: w * 0.74, height: h * 0.74)
            .contentShape(shape)
            .overlay { if model.focusKeyed, model.focus == entry.id { PencilCursorGlow(shape: shape, s: k) } }
            .rotationEffect(.radians(spot.turn))
        }
        .buttonStyle(MenuPressStyle())
        .modifier(takeDrag(spot, in: rect, layout, k: k))
        .contextMenu {
            Text(verbatim: Self.words(spot.thing))
            if onLid {
                Button { takeOff(entry) } label: { Label("放回铅笔盒", systemImage: "tray.and.arrow.down") }
            } else {
                Button { stick(entry) } label: { Label("贴到盒盖上", systemImage: "pin") }
            }
        }
        .position(x: (rect.midX + spot.dx) * k, y: (rect.midY + spot.dy) * k)
        .accessibilityLabel(Text(verbatim: spot.thing.title))
        .accessibilityValue(onLid ? Text("盒盖上") : Text("托盘里"))
        .accessibilityIdentifier("app.\(entry.id)")
    }

    /// The hollow a thing leaves in its well: its shape pressed in, the
    /// light from the upper left (its upper left wall in shade, its lower
    /// right lit). `filled`: its floor is paler than the well's (a thing has lain there); not filled, its walls
    /// alone show, a little shade in it (the hollow moulded for a thing still to come).
    private func hollow(_ file: String, w: Double, h: Double, k: Double, filled: Bool = true) -> some View {
        let image = PencilImages.image(file).renderingMode(.template).resizable()
        return ZStack {
            if filled {
                image.foregroundStyle(PencilInk.hollowLit.opacity(0.75)).offset(x: 1 * k, y: 1 * k)
                image.foregroundStyle(PencilInk.hollowShade.opacity(0.55)).offset(x: -1 * k, y: -1 * k)
                image.foregroundStyle(PencilInk.floor)
            } else {
                ZStack {
                    image.foregroundStyle(PencilInk.hollowLit.opacity(0.8)).offset(x: 1 * k, y: 1 * k)
                    image.foregroundStyle(PencilInk.hollowShade.opacity(0.6)).offset(x: -1 * k, y: -1 * k)
                    image.blendMode(.destinationOut)
                }
                .compositingGroup()
                image.foregroundStyle(PencilInk.hollowShade.opacity(0.07))
            }
        }
        .frame(width: w, height: h)
    }

    /// A well whose thing the box does not have yet: the hollow moulded for it in the well's floor, the thing's own
    /// shape where it will lie (its walls alone: the floor in it is the well's own, where a thing that is on the lid
    /// leaves a paler one), and no words in the well (it was drawn round in pencil with its name and how far off it
    /// is: six such wells read as a list). Touched, it says what is to come and when.
    private func missing(_ rect: CGRect, spots: [Spot], title: String, source: TinThing, k: Double) -> some View {
        let left = String(localized: "还差 \(max(1, source.games - tin.games)) 张游戏")
        return Button {
            ConsoleHaptics.shared.play(.sliderStop, .press)
            // (its name, and what is said of it: BoxWords shows them on one line or two)
            model.say(BoxWords.named(title, String(localized: "卡带架上攒到 \(source.games) 张游戏，它就来了")))
        } label: {
            ZStack {
                ForEach(spots, id: \.thing) { spot in
                    let art = spot.thing.art, u = spot.u * k
                    hollow(art.file, w: art.size.width * u, h: art.size.height * u, k: k, filled: false)
                        .rotationEffect(.radians(spot.turn))
                        .offset(x: spot.dx * k, y: spot.dy * k)
                }
            }
            .frame(width: rect.width * k, height: rect.height * k)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(x: rect.midX * k, y: rect.midY * k)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityValue(Text(verbatim: left))
    }

    // MARK: The straps

    private func straps(_ layout: PencilOpenLayout, k: Double) -> some View {
        let all = tucked
        let page = shownLayer, count = layers
        let pieces = Array(all[PencilOpenLayout.onPage(page, own: all.count, perPage: layout.perPage)])
        let length = layout.strapX1 - layout.strapX0
        let slide = (layout.strapX1 - layout.strapX0) * 0.5 * k
        return TimelineView(.animation(paused: !strapMotion.running)) { context in
            let _ = strapMotion.advance(to: context.date, length: length)
            ZStack(alignment: .topLeading) {
                // a swipe along the strap's place turns the page (behind what is tucked there, which takes its own touches)
                Color.clear
                    .frame(width: (length + 16) * k, height: 150 * k)
                    .contentShape(Rectangle())
                    .position(x: (layout.strapX0 + layout.strapX1) / 2 * k, y: layout.slots[0].y * k)
                    .accessibilityHidden(true)
                // what is tucked under the strap moves a little with it
                ZStack(alignment: .topLeading) {
                    ForEach(Array(pieces.enumerated()), id: \.element.id) { index, piece in
                        let slot = layout.slots[index]
                        ownPiece(piece, at: CGPoint(x: slot.x, y: slot.y), turn: slot.turn, u: layout.strapScale, k: k)
                            .offset(y: strapMotion.give(0, at: slot.x - layout.strapX0) * 0.28 * k)
                    }
                }
                .id(page)
                .transition(.asymmetric(insertion: .offset(x: pageForward ? slide : -slide).combined(with: .opacity),
                                        removal: .offset(x: pageForward ? -slide : slide).combined(with: .opacity)))
                PencilStrapBands(layout: layout, k: k, look: look, motion: strapMotion)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                ForEach(0..<layout.strapLines.count, id: \.self) { strap in strapHandle(strap, layout, k: k) }
                if all.isEmpty {
                    // (11-23: only on a new console the first time)
                    OnceHintView("pencil-straps") {
                        Text("照片和便条夹在这里").font(.system(size: 9.5 * k, weight: .regular, design: .rounded)).foregroundStyle(PencilInk.pencil.opacity(0.75))
                            .position(x: layout.strapsHint.x * k, y: layout.strapsHint.y * k)
                            .allowsHitTesting(false)
                    }
                }
                if count > 1 {
                    // (a tap on the dots turns the page too: after the last, the first)
                    Button { model.focus = "pencil.pages"; turnPage(1, around: true) } label: {
                        HStack(spacing: 5 * k) {
                            ForEach(0..<count, id: \.self) { index in
                                Circle().fill(PencilInk.pencil.opacity(index == page ? 0.85 : 0.3))
                                    .frame(width: (index == page ? 5.5 : 4.5) * k, height: (index == page ? 5.5 : 4.5) * k)
                            }
                        }
                        .padding(.horizontal, 10 * k).padding(.vertical, 7 * k)
                        .contentShape(Rectangle())
                        .overlay { if model.focusKeyed, model.focus == "pencil.pages" { PencilCursorGlow(shape: Capsule(), s: k) } }
                    }
                    .buttonStyle(MenuPressStyle())
                    .position(x: layout.pageDots.x * k, y: layout.pageDots.y * k)
                    .accessibilityLabel(Text("松紧带下的东西"))
                    .accessibilityValue(Text("第 \(page + 1) 页，共 \(count) 页"))
                    .accessibilityIdentifier("app.pencil.pages")
                }
            }
            // (with what is tucked there too: a swipe begun on a photo still turns the page)
            .simultaneousGesture(DragGesture(minimumDistance: 24, coordinateSpace: .named(Self.space)).onEnded { value in
                let dx = value.translation.width, dy = value.translation.height
                let lo = layout.slots[0].y - 80, hi = layout.slots[0].y + 80
                guard abs(dx) > 44 * k, abs(dx) > abs(dy) * 1.6, value.startLocation.y / k > lo, value.startLocation.y / k < hi,
                      value.startLocation.x / k > layout.strapX0 - 12, value.startLocation.x / k < layout.strapX1 + 12 else { return }
                turnPage(dx < 0 ? 1 : -1)
            })
            .onChange(of: layout.perPage, initial: true) { _, held in if perPage != held { perPage = held } }
        }
    }

    /// The next page of one's own under the strap, or the one before; at an end it stays (a small knock).
    private func turnPage(_ by: Int, around: Bool = false) {
        let count = layers, now = shownLayer
        var next = now + by
        if around { next = (next % count + count) % count } else { next = min(max(0, next), count - 1) }
        guard next != now else { ConsoleHaptics.shared.play(.sliderStop, .press); return }
        pageForward = by > 0
        withAnimation(.easeOut(duration: 0.22)) { layer = next }
        ConsoleSounds.shared.play(.move)
    }

    /// Where a finger takes the strap: the band and a little round it. Pulled, it follows the finger; let go, it
    /// bounces; a tap gives it a little flick.
    private func strapHandle(_ strap: Int, _ layout: PencilOpenLayout, k: Double) -> some View {
        let line = layout.strapLines[strap], x0 = layout.strapX0, x1 = layout.strapX1, mid = line + layout.strapH / 2
        return Color.clear
            .frame(width: (x1 - x0 - 16) * k, height: (layout.strapH + 14) * k)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
                .onChanged { value in
                    let x = value.location.x / k - x0
                    let moved = hypot(value.translation.width, value.translation.height) / k
                    let pull = moved < 3 ? 0 : value.location.y / k - mid
                    strapMotion.pull(strap, at: x, by: pull)
                }
                .onEnded { value in
                    let moved = hypot(value.translation.width, value.translation.height) / k
                    if moved < 3 { strapMotion.pull(strap, at: value.location.x / k - x0, by: 7) }
                    let give = abs(strapMotion.strings[strap].largest)
                    strapMotion.letGo()
                    ConsoleSounds.shared.play(.twang, scale: Float(min(1, 0.35 + give / 30)))
                    ConsoleHaptics.shared.play(give > 12 ? .faceButton : .smallButton, .release)
                })
            .position(x: (x0 + x1) / 2 * k, y: mid * k)
            .accessibilityElement()
            .accessibilityLabel(Text("松紧带"))
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: Text("拨一下")) { strapMotion.pull(strap, at: (x1 - x0) / 2, by: 16); strapMotion.letGo(); ConsoleSounds.shared.play(.twang) }
            .accessibilityAction(named: Text("下一页")) { turnPage(1) }
            .accessibilityAction(named: Text("上一页")) { turnPage(-1) }
            .accessibilityIdentifier("app.pencil.strap.\(strap)")
    }

    /// One's own photo, note or postcard under the strap, or, while it is on the cover, its place drawn round.
    private func ownPiece(_ piece: PencilPiece, at point: CGPoint, turn: Double, u: Double, k: Double) -> some View {
        let onLid = store.lid.contains { $0.id == piece.id }
        let entry = PencilEntry.own(piece.id)
        let art = piece.art, uk = u * k
        let w = art.size.width * uk, h = art.size.height * uk
        let shape = RoundedRectangle(cornerRadius: 6 * k, style: .continuous)
        return Button { if onLid { takeOff(entry) } else { stick(entry) } } label: {
            ZStack {
                if onLid {
                    shape.strokeBorder(PencilInk.pencil.opacity(0.6), style: StrokeStyle(lineWidth: max(0.6, 1 * k), dash: [5 * k, 4 * k]))
                        .frame(width: w * 0.66, height: h * 0.66)
                    Text("在盒盖上").font(.system(size: 8.5 * k, weight: .medium, design: .rounded)).foregroundStyle(PencilInk.pencil.opacity(0.85))
                } else {
                    PencilPieceView(piece: piece, u: uk, scale: 1, layer: .shadow, magnets: false)
                        .offset(Self.unturned(CGSize(width: art.shadow.width * uk, height: art.shadow.height * uk), by: turn))
                    PencilPieceView(piece: piece, u: uk, scale: 1, layer: .face, magnets: false)
                    if let scene = piece.scene, piece.kind == .postcard, store.freshPostcards.contains(scene) {
                        Text("新").font(.system(size: 7.5 * k, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                            .padding(.horizontal, 3.5 * k).background(Color(red: 0.78, green: 0.24, blue: 0.2), in: Capsule())
                            .offset(x: w * 0.3, y: -h * 0.28)
                    }
                }
            }
            .frame(width: w * 0.78, height: h * 0.78)
            .contentShape(shape)
            .overlay { if model.focusKeyed, model.focus == entry.id { PencilCursorGlow(shape: shape, s: k) } }
            .rotationEffect(.radians(onLid ? 0 : turn))
        }
        .buttonStyle(MenuPressStyle())
        .contextMenu {
            if onLid {
                Button { takeOff(entry) } label: { Label("放回铅笔盒", systemImage: "tray.and.arrow.down") }
            } else {
                Button { stick(entry) } label: { Label("贴到盒盖上", systemImage: "pin") }
            }
            if piece.kind == .note {
                Button { sheet = .write(piece.id) } label: { Label("写字", systemImage: "pencil.line") }
            }
            if piece.kind == .photo {
                Button { withAnimation(.easeOut(duration: 0.15)) { swapping = piece.id } } label: { Label("换一张", systemImage: "photo.on.rectangle.angled") }
            }
            if piece.kind == .postcard {
                // (11-16: made one's own, here as on the lid)
                Button { withAnimation(.easeOut(duration: 0.15)) { swapping = piece.id } } label: { Label("换照片", systemImage: "photo.on.rectangle.angled") }
                if piece.ownFront == true, !piece.isMadeCard {
                    Button { store.clearCardFront(piece.id) } label: { Label("换回原来的风景", systemImage: "arrow.uturn.backward") }
                }
                Button { sheet = .card(piece.id) } label: { Label("写背面", systemImage: "pencil.line") }
                if piece.isMadeCard {
                    Button(role: .destructive) { discard(piece.id) } label: { Label("扔掉", systemImage: "trash") }
                } else {
                    Text("画框寄来的：看过哪幅风景，就来一张那幅的明信片。贴到盒盖上，点一下翻到背面。")
                }
            } else {
                Button(role: .destructive) { discard(piece.id) } label: { Label("扔掉", systemImage: "trash") }
            }
        }
        .position(x: point.x * k, y: point.y * k)
        .accessibilityLabel(Text(verbatim: title(piece)))
        .accessibilityValue(onLid ? Text("盒盖上") : Text("托盘里"))
        .accessibilityIdentifier("app.\(entry.id)")
    }

    // MARK: The postcards' slot (11-16)

    /// The postcard on top of the pile (past the last, the first: one put on the cover gives way to the next).
    private var shownCard: Int { cardIndex >= 0 && cardIndex < pile.count ? cardIndex : 0 }

    /// The postcards in their slot on the lid's inside: a pile, the one on top showing whole, the edges of the next
    /// two above it. A swipe up turns to the next (after the last, the first again), a swipe down to the one
    /// before; a tap puts the one on top on the cover, as anything in the box, and the next of the pile shows
    /// (one on the cover is no longer of the pile: the cover's own menu, or 明信片, puts it back); pressed long,
    /// its menu (its back written, its picture changed).
    private func cardSlot(_ layout: PencilOpenLayout, k: Double) -> some View {
        let slot = PencilCardSlot.rect(look.style, layout.drawing)
        let all = pile, index = shownCard, u = PencilCardSlot.scale
        let middle = CGPoint(x: slot.midX, y: slot.midY + 3)
        let rise = slot.height * 0.85 * k
        let top = all.isEmpty ? nil : all[index]
        // (the next two round the pile, under the one on top)
        let under: [PencilPiece] = all.count < 2 ? [] : (1...min(2, all.count - 1)).reversed().map { all[PencilCardSlot.turned(index, by: $0, count: all.count)] }
        let lie: [(dx: Double, dy: Double, turn: Double)] = [(-5, -12, -2.2), (4, -6.5, 1.6)]
        return ZStack(alignment: .topLeading) {
            // (a swipe begins anywhere in the slot)
            Color.clear
                .frame(width: slot.width * k, height: slot.height * k)
                .contentShape(Rectangle())
                .position(x: slot.midX * k, y: slot.midY * k)
                .accessibilityHidden(true)
            if let top {
                ForEach(Array(under.enumerated()), id: \.element.id) { place, piece in
                    let at = lie[lie.count - under.count + place]
                    PencilPieceView(piece: piece, u: u * k, scale: 1, layer: .face, magnets: false)
                        .brightness(-0.05)
                        .rotationEffect(.degrees(at.turn))
                        .position(x: (middle.x + at.dx) * k, y: (middle.y + at.dy) * k)
                        .accessibilityHidden(true)
                }
                ownPiece(top, at: middle, turn: 0, u: u, k: k)
                    .id(top.id)
                    .zIndex(1)
                    .transition(cardForward
                        ? .asymmetric(insertion: .opacity, removal: .offset(y: -rise).combined(with: .opacity))
                        : .asymmetric(insertion: .offset(y: -rise).combined(with: .opacity), removal: .opacity))
            } else {
                (cards.isEmpty ? Text("明信片放在这里") : Text("都贴在盒盖上了"))
                    .font(.system(size: 9.5 * k, weight: .regular, design: .rounded)).foregroundStyle(PencilInk.pencil.opacity(0.75))
                    .position(x: slot.midX * k, y: slot.midY * k)
                    .allowsHitTesting(false)
            }
        }
        // (one put on the cover goes as one turned from goes)
        .animation(.easeOut(duration: 0.24), value: all.map(\.id))
        // (before the card's own tap: a swipe begun on it turns the pile and does not put it on the cover)
        .highPriorityGesture(DragGesture(minimumDistance: 16, coordinateSpace: .named(Self.space)).onEnded { value in
            let dx = value.translation.width, dy = value.translation.height
            let began = CGPoint(x: value.startLocation.x / k, y: value.startLocation.y / k)
            // (round 34, the book: a swipe across begun on the slot turns the book's page, as anywhere else on it)
            if layout.book, abs(dx) > 44 * k, abs(dx) > abs(dy) * 1.2 { turnToPage(dx < 0 ? 1 : 0); return }
            guard slot.insetBy(dx: -8, dy: -8).contains(began), abs(dy) > 26 * k, abs(dy) > abs(dx) * 1.3 else { return }
            turnCard(dy < 0 ? 1 : -1)
        })
    }

    /// The tag over the slot: 明信片, and which of how many is on top. It brings their tin up (PencilCardDesk).
    private func cardTag(_ layout: PencilOpenLayout, k k0: Double) -> some View {
        // (round 34, the biscuit tin: the tag and its words a quarter larger, its foot where it was, on the slot)
        let f = layout.cookie ? PencilOpenLayout.cookieTags : 1.0, k = k0 * f
        let tag = PencilCardSlot.tag(over: PencilCardSlot.rect(look.style, layout.drawing))
        let rect = CGRect(x: tag.midX - tag.width * f / 2, y: tag.maxY - tag.height * f, width: tag.width * f, height: tag.height * f).shrunk(f)
        let count = pile.count
        // (round 33: the slot right under it and the lid's tag over it take touches of their own: wider, not higher)
        return paperTag(rect, turn: 1.4, k: k, id: "pencil.card", reach: PencilTagReach(above: 2, below: 2, side: 20), run: { sheet = .cards }) {
            HStack(spacing: 4 * k) {
                Text("明信片").font(.system(size: tagFont(10.5, k: k), weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
                if count > 1 {
                    Text(verbatim: "\(shownCard + 1)/\(count)").font(.system(size: tagFont(8, k: k), weight: .semibold, design: .rounded)).opacity(0.7)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
            }
        }
        .accessibilityLabel(Text("明信片"))
        .accessibilityValue(Text(verbatim: count > 0 ? "\(shownCard + 1)/\(count)" : "0"))
        .accessibilityIdentifier("app.pencil.card")
    }

    /// The next postcard of the pile, or the one before: round and round; with one, a small knock.
    private func turnCard(_ by: Int) {
        let count = pile.count
        guard count > 1 else { ConsoleHaptics.shared.play(.sliderStop, .press); return }
        cardForward = by > 0
        withAnimation(.easeOut(duration: 0.24)) { cardIndex = PencilCardSlot.turned(shownCard, by: by, count: count) }
        ConsoleSounds.shared.play(.move)
    }
    /// That postcard on top of the pile (chosen among all of them, or just made).
    private func showCard(_ id: UUID) {
        DispatchQueue.main.async {
            guard let index = pile.firstIndex(where: { $0.id == id }), index != shownCard else { return }
            cardForward = true
            withAnimation(.easeOut(duration: 0.24)) { cardIndex = index }
        }
    }

    // MARK: The paper tags and the ribbon

    private func tags(_ layout: PencilOpenLayout, k: Double) -> some View {
        // (round 34, the biscuit tin: its tags' words a quarter larger, the tags its layout's)
        let f = layout.cookie ? PencilOpenLayout.cookieTags : 1.0, tk = k * f
        return ZStack(alignment: .topLeading) {
            // (round 33: its place and its name as they were; a touch reaches round it, the plastic box's mirror under it)
            // (round 34, the book: 返回 and 合上盒盖 are over both pages, pinnedTags)
            if !layout.book {
                paperTag(layout.back.shrunk(f), turn: -2, k: tk, id: ConsoleAppModel.barLeft, reach: PencilTagReach(above: 20, below: 8), run: { model.pop() }) {
                    HStack(spacing: 3 * tk) {
                        Image(systemName: "chevron.left").font(.system(size: tagFont(9, k: tk), weight: .bold)).accessibilityHidden(true)
                        Text("返回").font(.system(size: tagFont(11, k: tk), weight: .bold, design: .rounded))
                    }
                }
                .accessibilityLabel(Text("返回"))
                .accessibilityIdentifier(ConsoleAppModel.barLeft)
            }
            if noCover && !layout.book {
                // 11-15: hung under the lid's latch (held across, along the lid's edge, read turned)
                let tag = layout.lidTag.shrunk(f), across = layout.halvesAcross, tin = layout.cookie
                paperTag(across ? CGRect(x: tag.midX - tag.height / 2, y: tag.midY - tag.width / 2, width: tag.height, height: tag.width) : tag,
                         turn: across ? -88.5 : 1.2, k: tk, id: "pencil.lid", reach: PencilTagReach(above: 20, below: 2), run: { shutLidNow() }) {
                    HStack(spacing: 5 * tk) {
                        Image(systemName: "chevron.down").font(.system(size: tagFont(9, k: tk), weight: .bold)).accessibilityHidden(true)
                        Group {
                            if tin { Text("往右拉，盖上盖子") } else { across ? Text("往右拉，合上盒盖") : Text("往下拉，合上盒盖") }
                        }
                        .font(.system(size: tagFont(10, k: tk), weight: .bold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.7)
                    }
                }
                .accessibilityLabel(tin ? Text("盖上盖子") : Text("合上盒盖"))
                .accessibilityIdentifier("app.pencil.lid")
            }
            entryTag(layout.photo.shrunk(f), turn: -2, title: String(localized: "贴照片"), id: "pencil.photo", k: tk) { sheet = .photos }
            entryTag(layout.notes.shrunk(f), turn: 1.2, title: String(localized: "游戏笔记"), id: "pencil.notes", k: tk) { sheet = .pad }
            entryTag(layout.write.shrunk(f), turn: -1, title: String(localized: "写便条"), id: "pencil.write", k: tk) { sheet = .write(nil) }
            cardTag(layout, k: k)
        }
    }

    private func entryTag(_ rect: CGRect, turn: Double, title: String, id: String, k: Double, run: @escaping () -> Void) -> some View {
        // (round 33: the timetable close over them, the strap well under them)
        paperTag(rect, turn: turn, k: k, id: id, reach: PencilTagReach(above: 10, below: 36, side: 4), run: run) {
            Text(verbatim: title).font(.system(size: tagFont(10.5, k: k), weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityIdentifier("app.\(id)")
    }

    /// A little paper tag on the lid, its edge in ink, a soft shadow to the lower right. Round 33 (I-26): on a phone
    /// the drawing is small (the tags 16 points high, their words 6): the words at least 0.9 of their size, the tag
    /// a little taller (19) where it has the room, and a touch taken 44 high round it as far as `reach` allows —
    /// up to what else on the lid takes a touch — and `reach.side` either side. On a Duo the tags as they were, a
    /// touch 44 high round them.
    private func paperTag<Label: View>(_ rect: CGRect, turn: Double, k: Double, id: String, reach: PencilTagReach = PencilTagReach(),
                                       run: @escaping () -> Void, @ViewBuilder label: () -> Label) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5 * k, style: .continuous)
        let w = rect.width * k, h = rect.height * k
        let wanted = max(0, AppMetrics.touch - h)
        let over = min(wanted / 2, reach.above * k)
        let under = min(wanted - over, reach.below * k)
        let side = reach.side * k
        let taller = max(0, min(19 - h, 2 * min(over, under)))
        return Button { model.focus = id; run() } label: {
            label()
                .foregroundStyle(PencilInk.ink)
                .frame(width: w, height: h + taller)
                .background(shape.fill(PencilInk.paper))
                .overlay(shape.strokeBorder(PencilInk.ink.opacity(0.9), lineWidth: max(0.8, 1 * k)))
                .compositingGroup()
                .shadow(color: Color(red: 0.24, green: 0.16, blue: 0.08).opacity(0.25), radius: 0.6 * k, x: 1.5 * k, y: 2 * k)
                .overlay { if model.focusKeyed, model.focus == id { PencilCursorGlow(shape: shape, s: k) } }
                .padding(.top, over - taller / 2).padding(.bottom, under - taller / 2).padding(.horizontal, side)
                .contentShape(Rectangle())
        }
        .buttonStyle(MenuPressStyle())
        .rotationEffect(.degrees(turn))
        // (the tag where it was: what a touch takes reaches further under it than over it)
        .position(x: rect.midX * k, y: rect.midY * k + (under - over) / 2)
    }
    /// A tag's words: on a small drawing (a phone's) no smaller than 0.9 of their size.
    private func tagFont(_ size: Double, k: Double) -> Double { size * max(k, 0.9) }

    /// 11-19: the lid's mirror (the plastic box has one), over its drawn glass: a touch opens it, another shuts it.
    @ViewBuilder private func mirror(_ layout: PencilOpenLayout, k: Double) -> some View {
        if let glass = PencilMirror.glass(look.style, layout.drawing) {
            PencilMirrorGlass(open: $mirrorOpen, k: k, lit: model.focusKeyed && model.focus == "pencil.mirror")
                .frame(width: glass.width * k, height: glass.height * k)
                .position(x: glass.midX * k, y: glass.midY * k)
        }
    }

    /// 11-19: the lid's timetable: what is written in its boxes, over the card in the picture; a touch takes it
    /// out big, to be written on (PencilTimetableSheet).
    private func timetable(_ layout: PencilOpenLayout, k: Double) -> some View {
        let place = PencilTimetable.place(look.style, layout.drawing)
        let cells = PencilTimetable.whole(store.lessons(in: look.style))
        let shape = RoundedRectangle(cornerRadius: 5 * k, style: .continuous)
        return Button { model.focus = "pencil.timetable"; ConsoleSounds.shared.play(.select); sheet = .timetable } label: {
            ZStack(alignment: .topLeading) {
                ForEach(0..<PencilTimetable.count, id: \.self) { index in
                    if !cells[index].isEmpty {
                        let at = PencilTimetable.middle(place, index: index)
                        Text(verbatim: cells[index])
                            .font(hand.font(.notes, size: (layout.cookie ? 17 : 9.2) * k)).foregroundStyle(Color(red: 0.33, green: 0.32, blue: 0.35).opacity(0.85))
                            .lineLimit(1).minimumScaleFactor(0.5)
                            .frame(width: (place.cell.width - 3) * k, height: place.cell.height * k)
                            .position(x: (at.x - place.card.minX) * k, y: (at.y - place.card.minY) * k)
                    }
                }
            }
            .frame(width: place.card.width * k, height: place.card.height * k, alignment: .topLeading)
            .contentShape(shape)
            .overlay { if model.focusKeyed, model.focus == "pencil.timetable" { PencilCursorGlow(shape: shape, s: k) } }
        }
        .buttonStyle(.plain)
        .position(x: place.card.midX * k, y: place.card.midY * k)
        .accessibilityLabel(Text("课程表"))
        // (12-16: the count in words, not a fraction)
        .accessibilityValue(Text("写了 \(cells.filter { !$0.isEmpty }.count) 格，共 \(PencilTimetable.count) 格"))
        .accessibilityIdentifier("app.pencil.timetable")
    }

    /// 11-22: the canvas box's net pocket. The folded note and the eraser drawn in it answer a touch: pressed
    /// through the net, each gives and bounces back (the part of the picture where it lies, drawn again over it
    /// and grown for a moment, its edge melting into the net), with a sound of its own.
    @ViewBuilder private func netPocket(_ layout: PencilOpenLayout, k: Double) -> some View {
        if look.style == .canvas {
            ForEach(PencilNetPocket.things(layout.drawing), id: \.name) { thing in netThing(thing, layout: layout, k: k) }
        }
    }
    private func netThing(_ thing: PencilNetPocket.Thing, layout: PencilOpenLayout, k: Double) -> some View {
        let r = thing.patch
        let grown = netBounce[thing.name] ?? 1
        let edge = Gradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.78), .init(color: .clear, location: 1)])
        return ZStack {
            PencilImages.image(layout.background, look: look).resizable()
                .frame(width: layout.size.width * k, height: layout.size.height * k)
                .offset(x: (layout.size.width / 2 - r.midX) * k, y: (layout.size.height / 2 - r.midY) * k)
                .frame(width: r.width * k, height: r.height * k)
                .clipped()
                .mask { RadialGradient(gradient: edge, center: .center, startRadius: 0, endRadius: min(r.width, r.height) / 2 * k) }
                .scaleEffect(grown)
                .offset(y: thing.hops ? -(grown - 1) * 40 * k : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            Color.clear
                .frame(width: thing.touch.width * k, height: thing.touch.height * k)
                .contentShape(Rectangle())
                .onTapGesture { netTouched(thing) }
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: thing.title))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("pencil-net-\(thing.name)")
        }
        .position(x: r.midX * k, y: r.midY * k)
    }
    private func netTouched(_ thing: PencilNetPocket.Thing) {
        ConsoleSounds.shared.play(thing.sound)
        ConsoleHaptics.shared.play(.smallButton, .press)
        withAnimation(.easeOut(duration: 0.06)) { netBounce[thing.name] = 1.06 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) { netBounce[thing.name] = 1 }
        }
    }

    /// The red ribbon: 下一层, the tray's layer lifted out to the one under it; under the last, the top one again.
    private func ribbon(_ layout: PencilOpenLayout, k: Double) -> some View {
        let rect = layout.ribbon, count = PencilOpenLayout.trays
        return Button { model.focus = "pencil.layer"; nextTray() } label: {
            HStack(spacing: 4 * k) {
                Text("下一层").font(.system(size: 10.5 * k, weight: .bold, design: .rounded))
                Text(verbatim: "\(tray + 1)/\(count)").font(.system(size: 8 * k, weight: .semibold, design: .rounded)).opacity(0.85)
            }
            .foregroundStyle(Color(red: 0.97, green: 0.9, blue: 0.84))
            .frame(width: rect.width * k, height: rect.height * k)
            .contentShape(Rectangle())
            .overlay { if model.focusKeyed, model.focus == "pencil.layer" { PencilCursorGlow(shape: RoundedRectangle(cornerRadius: 7 * k), s: k) } }
        }
        .buttonStyle(MenuPressStyle())
        .position(x: rect.midX * k, y: rect.midY * k)
        .accessibilityLabel(Text("下一层"))
        .accessibilityValue(Text(verbatim: "\(tray + 1)/\(count)"))
        .accessibilityIdentifier("app.pencil.layer")
    }

    // MARK: What can be done

    /// One of the box's things touched in its well: onto the lid. One of the old everyday things (PencilPlay)
    /// first does what it does, and is heard; then (PencilPlayRule) it goes onto the lid as the others do —
    /// touched again meanwhile, at once — or it stays in its well, to be touched again.
    private func touch(_ thing: PencilThing) {
        handledNew.insert(thing)
        guard let play = thing.play else { stick(.thing(thing)); return }
        if !PencilPlayRule.staysInTray, played[thing] != nil {
            played[thing] = nil
            stick(.thing(thing))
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
            if !PencilPlayRule.staysInTray { stick(.thing(thing)) }
        }
    }
    private func stick(_ entry: PencilEntry) {
        switch entry {
        case .thing(let thing): handledNew.insert(thing); store.stick(thing)
        case .own(let id): store.stick(id)
        }
        ConsoleSounds.shared.play(.click)
        model.focus = entry.id
        model.say(String(localized: "贴到盒盖上了"))
    }
    private func takeOff(_ entry: PencilEntry) {
        switch entry {
        case .thing(let thing): if let piece = store.lid.first(where: { $0.thing == thing }) { store.takeOff(piece.id) }
        case .own(let id): store.takeOff(id)
        }
        ConsoleSounds.shared.play(.back)
        model.focus = entry.id
        model.say(String(localized: "放回铅笔盒了"))
    }
    private func discard(_ id: UUID) {
        store.discard(id)
        order.removeAll { $0 == id }
        model.focus = nil
        model.say(String(localized: "扔掉了"))
    }
    /// The red ribbon: the tray's layer lifted out, the one under it showing (under the last, the top one again).
    private func nextTray() {
        withAnimation(.easeOut(duration: 0.26)) { tray = PencilOpenLayout.tray(after: tray) }
        ConsoleSounds.shared.play(.move)
        ConsoleHaptics.shared.play(.sliderStop, .press)
    }
    private func stickPhoto(_ data: Data) {
        if store.addPhoto(data) != nil { showLast(); model.say(String(localized: "贴到盒盖上了")) } else { model.say(String(localized: "这张照片读不出来")) }
    }
    /// Something new is at the end: the strap turns to its last page.
    private func showLast() {
        DispatchQueue.main.async { if layer != layers - 1 { pageForward = true; withAnimation(.easeOut(duration: 0.22)) { layer = layers - 1 } } }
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
        return words.isEmpty ? piece.fullTitle : String(localized: "\(piece.title)：\(String(words.prefix(24)))")
    }
    /// What a thing is and where it came from (its menu, pressed long).
    static func words(_ thing: PencilThing) -> String {
        let came: String
        if let source = thing.source { came = String(localized: "卡带架上有 \(source.games) 张游戏时来的。") } else { came = String(localized: "铅笔盒里本来就有。") }
        return [thing.use, came].joined(separator: "\n")
    }
    /// A shadow's offset, as it must be given to something turned by `turn`
    /// so that it still falls to the lower right.
    static func unturned(_ offset: CGSize, by turn: Double) -> CGSize {
        CGSize(width: offset.width * cos(turn) + offset.height * sin(turn), height: -offset.width * sin(turn) + offset.height * cos(turn))
    }

    // MARK: The keys

    private func register() {
        guard model.page == .tinBox else { return }
        if lidShut && PadLayoutGate.allowed && noCover && (!asBook || look.style == .cookie) { registerDesk(); return }
        let pieces = tucked
        let mirrored = PencilMirror.glass(look.style, .upright) != nil
        // (round 34, the book: the tags over both pages, the box's rows, then the lid's: the cursor taken to the
        // other page's turns to it)
        let lidRow = (mirrored ? ["pencil.mirror"] : []) + ["pencil.card", "pencil.photo", "pencil.notes", "pencil.write", "pencil.timetable"]
        var rows: [[String]] = asBook ? [[ConsoleAppModel.barLeft, "pencil.page", "pencil.lid"]]
                                      : [[ConsoleAppModel.barLeft] + (noCover ? ["pencil.lid"] : []), lidRow]
        var lidRows: [[String]] = asBook ? [lidRow] : []
        var handlers: [String: () -> Void] = [ConsoleAppModel.barLeft: { if lidShut { openLid() } else { model.pop() } }, "pencil.lid": { shutLidNow() },
                                              "pencil.page": { turnToPage(1 - page) },
                                              "pencil.photo": { sheet = .photos }, "pencil.notes": { sheet = .pad }, "pencil.write": { sheet = .write(nil) },
                                              "pencil.card": { sheet = .cards }, "pencil.layer": { nextTray() }, "pencil.shavings": { stickShaving() },
                                              "pencil.pages": { turnPage(1, around: true) },
                                              "pencil.mirror": { mirrorOpen.toggle() }, "pencil.timetable": { sheet = .timetable }]
        for tool in PencilTool.allCases {
            handlers["pencil.tool.\(tool.rawValue)"] = { if store.onLid(tool) { takeOffTool(tool) } else { stickTool(tool) } }
            if tool.isPencil { handlers["pencil.butt.\(tool.rawValue)"] = { takeOutPencil(tool) } }
        }
        func add(_ entries: [PencilEntry]) {
            for entry in entries {
                let onLid: Bool
                switch entry {
                case .thing(let thing): onLid = store.onLid(thing)
                case .own(let id): onLid = store.lid.contains { $0.id == id }
                }
                handlers[entry.id] = {
                    if onLid { takeOff(entry) } else if case .thing(let thing) = entry { touch(thing) } else { stick(entry) }
                }
            }
        }
        // the postcard on top of the pile (left and right turn the pile), then the page under the strap
        var adjusters: [String: (Int) -> Void] = [:]
        let heap = pile
        if !heap.isEmpty {
            let top = PencilEntry.own(heap[shownCard].id)
            if asBook { lidRows.append([top.id]) } else { rows.append([top.id]) }
            add([top])
            adjusters[top.id] = { turnCard($0) }
        }
        let strap = pieces[PencilOpenLayout.onPage(shownLayer, own: pieces.count, perPage: perPage)].map { PencilEntry.own($0.id) }
        if !strap.isEmpty {
            let row = strap.map(\.id) + (layers > 1 ? ["pencil.pages"] : [])
            if asBook { lidRows.append(row) } else { rows.append(row) }
        }
        add(Array(strap))
        // the channel's tools and the sharpener, the rack's pencils while it is up, then the wells (as they lie,
        // top to bottom)
        rows.append(["pencil.tool.ruler"] + store.grooves.compactMap { $0 }.map { "pencil.tool.\($0.rawValue)" } + ["pencil.shavings"])
        let cups = look.style == .cookie
        if rackUp || cups, !store.rack.isEmpty { rows.append(store.rack.map { "pencil.butt.\($0.rawValue)" }) }
        let had = { (index: Int) in PencilOpenLayout.things(layer: tray)[index].filter { store.has($0) }.map { PencilEntry.thing($0) } }
        for half in [0..<4, 4..<8] {
            let row = half.flatMap(had)
            if !row.isEmpty { rows.append(row.map(\.id)); add(row) }
        }
        // (the biscuit tin: no red button, its pencils in their cups)
        rows.append(cups ? ["pencil.layer"] : ["pencil.rack", "pencil.layer"])
        if !cups { handlers["pencil.rack"] = { toggleRack() } }
        let start = asBook ? "pencil.tool.ruler" : (rows.dropFirst(2).first?.first ?? "pencil.photo")
        model.layout = rows + lidRows
        model.handlers = handlers
        model.adjusters = adjusters
        model.registered(initial: start)
    }
}

// MARK: - The desk (an iPad, round 34)

/// The desk's two tags as hints (PencilBoxOpen.deskOpenTag, .deskDrawerTag): what each tells is kept once it has been
/// done (the box opened from the desk; the drawer pulled out). A debug run with a new box (`--foldarc-pencil-fresh`)
/// starts with neither done and keeps nothing; `--foldarc-desk-tags` keeps both tags there all along (the iPad's UI
/// tests that use them); `--foldarc-desk-idle=<seconds>` sets how long the desk is left untouched before they come back.
enum PencilDeskHints {
    struct Learned: Equatable {
        var lid = false
        var drawer = false
    }
    private static let lidKey = "FoldArc.desk.openedLid"
    private static let drawerKey = "FoldArc.desk.openedDrawer"
    static func learned() -> Learned {
        guard !PencilBoxStore.fresh else { return Learned() }
        return Learned(lid: UserDefaults.standard.bool(forKey: lidKey), drawer: UserDefaults.standard.bool(forKey: drawerKey))
    }
    static func keep(_ learned: Learned) {
        guard !PencilBoxStore.fresh else { return }
        UserDefaults.standard.set(learned.lid, forKey: lidKey)
        UserDefaults.standard.set(learned.drawer, forKey: drawerKey)
    }
    /// How long the desk is left untouched before the tags come back (seconds).
    static let idle: Double = {
        #if DEBUG
        for argument in ProcessInfo.processInfo.arguments where argument.hasPrefix("--foldarc-desk-idle=") {
            if let seconds = Double(argument.dropFirst("--foldarc-desk-idle=".count)), seconds > 0 { return seconds }
        }
        #endif
        return 30
    }()
    static let always: Bool = {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("--foldarc-desk-tags")
        #else
        return false
        #endif
    }()
}

/// Round 34, an iPad (no hinge): the box on a school desk (PencilDesk). Open, the desk round it (PencilDeskTop behind,
/// the box's shadow on it). Shut, the box lies on the desk's glass, what is stuck on its lid under the glass round it
/// (PencilBoxLid on the desk): a touch on the box or 打开盒盖 under it opens it, 返回 at the top leaves; along the foot
/// the drawer's front, 换盒子 on it pulls the drawer out (as does a hold on a bare place of the desk), the desk sliding
/// up. In the drawer each box has its place (the one on the desk a pencilled outline, 在桌上), its name and its colours
/// under it: a touch puts that box, or that colour of it, on the desk. 存为壁纸 while the drawer is out: the desk as it
/// is, into Photos.
extension PencilBoxOpen {
    /// On the desk: an iPad with no hinge, in a window not narrow enough for the book (the biscuit tin, always).
    private func onDesk(_ layout: PencilOpenLayout) -> Bool { PadLayoutGate.allowed && noCover && (!layout.book || layout.cookie) }

    /// The open box's shadow on the desk (what shows of it: the box half while the lid turns; the biscuit tin's lid's
    /// and tin's, the tin's alone while the lid moves).
    private func deskShadow(_ layout: PencilOpenLayout, k: Double) -> AnyView {
        let w = layout.size.width * k, h = layout.size.height * k, hinge = layout.hinge * k
        let half = lidMoving, across = layout.halvesAcross, corner = layout.outlineCorner * k
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        let colour = Color(red: 0.36, green: 0.25, blue: 0.15)
        if !layout.outlines.isEmpty {
            let shown = half ? Array(layout.outlines.suffix(1)) : layout.outlines
            return AnyView(ZStack(alignment: .topLeading) {
                ForEach(shown.indices, id: \.self) { index in
                    let r = shown[index]
                    shape.fill(colour)
                        .frame(width: r.width * k, height: r.height * k)
                        .shadow(color: PencilDeskTop.shade.opacity(0.42), radius: 14, x: 5, y: 9)
                        .offset(x: r.minX * k, y: r.minY * k)
                }
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .allowsHitTesting(false)
            .accessibilityHidden(true))
        }
        let x = across && half ? w / 2 : 0, y = !across && half ? hinge : 0
        return AnyView(shape
            .fill(colour)
            .frame(width: across && half ? w / 2 : w, height: !across && half ? h - hinge : h)
            .shadow(color: PencilDeskTop.shade.opacity(0.42), radius: 14, x: 5, y: 9)
            .offset(x: x, y: y)
            .allowsHitTesting(false)
            .accessibilityHidden(true))
    }

    /// The box shut on the desk (`shutLift` 1), come there from lying over the open box (0) as its lid came down, and
    /// going back there to be opened; the desk's things coming and going with it. (An AnyView, as the open box.)
    private func deskShut(_ size: CGSize, layout: PencilOpenLayout, k: Double, place: PencilOpenPlacement) -> AnyView {
        let t = shutLift
        let top = CGSize(width: size.width, height: max(1, size.height - PencilDesk.apron))
        let lying = PencilDesk.box(in: top, style: look.style)
        let styles = PencilBoxStyle.offered(pad: PadLayoutGate.allowed)
        let depth = deskDrawer ? PencilDesk.drawer(size, boxes: styles.count, colours: styles.map(\.colours.count).max() ?? 5) : 0
        // where the shut box lay over the open box, in the window (the book: on the box's page, shown); where it lies
        // on the desk (slid up with the desk)
        let r = layout.lidOutside
        let left = layout.book ? place.center.x - layout.pageWidth * k * 1.5 : place.center.x - layout.size.width * k / 2
        let from = CGRect(x: left + r.minX * k, y: place.center.y + (r.minY - layout.size.height / 2) * k, width: r.width * k, height: r.height * k)
        let tin = look.style == .cookie
        let to = lying.rect.offsetBy(dx: 0, dy: -depth)
        let at = CGRect(x: from.minX + (to.minX - from.minX) * t, y: from.minY + (to.minY - from.minY) * t,
                        width: from.width + (to.width - from.width) * t, height: from.height + (to.height - from.height) * t)
        let s = 1.25
        let ready = t > 0.99
        return AnyView(ZStack(alignment: .topLeading) {
            // the desk's top: its glass, what lies under it, 打开盒盖 under the box
            ZStack(alignment: .topLeading) {
                PencilDeskTop(size: size, foot: PencilDesk.apron)
                    .contentShape(Rectangle())
                    .onTapGesture { if deskDrawer { deskDrawerTo(false) } }
                    .accessibilityHidden(true)
                PencilBoxLid(desk: true, deskHeld: { deskDrawerTo(true) },
                             lookingChanged: { dim in withAnimation(.easeOut(duration: 0.15)) { deskLooking = dim } })
                    // (gone with a close look up: the box and the tags lit again for the next time)
                    .onDisappear { deskLooking = nil }
                    .frame(width: top.width, height: top.height)
                    .opacity(t)
                    .allowsHitTesting(ready && !deskDrawer)
                    .accessibilityHidden(deskDrawer)
                paperTag(CGRect(x: (lying.rect.midX - 75) / s, y: (lying.rect.maxY + 12) / s, width: 150 / s, height: 34 / s), turn: 1, k: s,
                         id: "pencil.desk.open", reach: PencilTagReach(above: 6, below: 10, side: 4), run: { openLid() }) {
                    HStack(spacing: 4 * s) {
                        Image(systemName: "chevron.up").font(.system(size: tagFont(9, k: s), weight: .bold)).accessibilityHidden(true)
                        (tin ? Text("打开盖子") : Text("打开盒盖")).font(.system(size: tagFont(10.5, k: s), weight: .bold, design: .rounded))
                    }
                }
                // (a hint: the box itself opens with a touch; 12-18: dimmed with the desk while a close look is up
                // there, and no touch taken then: deskLooking)
                .colorMultiply(Color(white: 1 - (deskLooking ?? 0)))
                .opacity(deskOpenTag ? t : 0)
                .animation(.easeInOut(duration: 0.45), value: deskOpenTag)
                .allowsHitTesting(ready && !deskDrawer && deskOpenTag && deskLooking == nil)
                .accessibilityLabel(tin ? Text("打开盖子") : Text("打开盒盖"))
                .accessibilityIdentifier("app.pencil.open-lid")
            }
            .offset(y: -depth)
            // the box, lying on the desk (or on its way between there and the open box)
            Button { model.focus = "pencil.desk.open"; if deskDrawer { deskDrawerTo(false) } else { openLid() } } label: {
                PencilDeskBox(look: look, quarter: lying.quarter)
                    .shadow(color: PencilDeskTop.shade.opacity(0.4 * t), radius: 9, x: 4, y: 7)
                    // (12-18) dimmed with the desk while a close look is up there (a grey multiplied in: its corners
                    // stay clear), and no touch taken then: a touch on it comes to the dimmed desk under it, which
                    // puts the close look away (deskLooking)
                    .colorMultiply(Color(white: 1 - (deskLooking ?? 0)))
                    .frame(width: at.width, height: at.height)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .allowsHitTesting(ready && deskLooking == nil)
            .position(x: at.midX, y: at.midY)
            .accessibilityLabel(Text(verbatim: look.style.title))
            .accessibilityValue(Text(verbatim: look.colour.name))
            .accessibilityHint(tin ? Text("点一下，打开盖子") : Text("点一下，打开盒盖"))
            .accessibilityIdentifier("pencil-desk-box")
            if deskDrawer {
                deskDrawerWell(size, depth: depth)
                    .frame(width: size.width, height: depth)
                    .position(x: size.width / 2, y: size.height - PencilDesk.apron - depth / 2)
                    .transition(.opacity)
            }
            deskApron(size, s: s)
                // (12-18: dimmed with the desk while a close look is up there, and no touch taken then)
                .colorMultiply(Color(white: 1 - (deskLooking ?? 0)))
                .opacity(t)
                .allowsHitTesting(ready && deskLooking == nil)
            paperTag(CGRect(x: 28 / s, y: 30 / s, width: 92 / s, height: 34 / s), turn: -2, k: s, id: ConsoleAppModel.barLeft,
                     reach: PencilTagReach(above: 20, below: 8), run: { model.pop() }) {
                HStack(spacing: 3 * s) {
                    Image(systemName: "chevron.left").font(.system(size: tagFont(9, k: s), weight: .bold)).accessibilityHidden(true)
                    Text("返回").font(.system(size: tagFont(11, k: s), weight: .bold, design: .rounded))
                }
            }
            .opacity(t)
            .allowsHitTesting(ready)
            .accessibilityLabel(Text("返回"))
            .accessibilityIdentifier(ConsoleAppModel.barLeft)
            if deskDrawer { deskWallpaperKey(size, s: s).transition(.opacity) }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        // (every touch on the desk, whatever it does, puts the hints away and starts the wait again)
        .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in deskTouched() })
        .task(id: deskTouches) {
            try? await Task.sleep(for: .seconds(PencilDeskHints.idle))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.6)) { deskIdle = true }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pencil-desk"))
    }

    /// The desk's tags as hints: 打开盒盖 until the box has been opened from the desk once, 换盒子 until the drawer has
    /// been pulled out once (关上抽屉, the drawer out, always); either, once the desk has been left untouched a while,
    /// while keys move the cursor (the tags are what it lands on), or with VoiceOver.
    private var deskOpenTag: Bool { PencilDeskHints.always || !deskLearned.lid || deskIdle || model.focusKeyed || voiceOver }
    private var deskDrawerTag: Bool { PencilDeskHints.always || deskDrawer || !deskLearned.drawer || deskIdle || model.focusKeyed || voiceOver }
    private func deskTouched() {
        if deskIdle { withAnimation(.easeOut(duration: 0.25)) { deskIdle = false } }
        let now = Date()
        guard now.timeIntervalSince(deskTouchedAt) > 1 else { return }
        deskTouchedAt = now
        deskTouches &+= 1
    }
    /// What a tag tells has been done: it is not there again but as a hint.
    private func deskLearn(lid: Bool = false, drawer: Bool = false) {
        var learned = deskLearned
        if lid { learned.lid = true }
        if drawer { learned.drawer = true }
        guard learned != deskLearned else { return }
        deskLearned = learned
        PencilDeskHints.keep(learned)
    }

    /// The drawer's front along the window's foot: darker wood, its brass pull, and on it 换盒子 (the drawer in) or
    /// 关上抽屉 (out). A touch anywhere on it does the same.
    private func deskApron(_ size: CGSize, s: Double) -> some View {
        let h = PencilDesk.apron, y = size.height - h
        let words: LocalizedStringKey = deskDrawer ? "关上抽屉" : "换盒子"
        return ZStack(alignment: .topLeading) {
            PencilDeskApron()
                .frame(width: size.width, height: h)
                .contentShape(Rectangle())
                .onTapGesture { deskDrawerTo(!deskDrawer) }
                .position(x: size.width / 2, y: y + h / 2)
                .accessibilityHidden(true)
            paperTag(CGRect(x: (size.width / 2 + 60) / s, y: (y + 7) / s, width: 128 / s, height: 32 / s), turn: -0.8, k: s,
                     id: "pencil.desk.drawer", reach: PencilTagReach(above: 6, below: 4, side: 4), run: { deskDrawerTo(!deskDrawer) }) {
                HStack(spacing: 4 * s) {
                    Image(systemName: deskDrawer ? "chevron.down" : "chevron.up").font(.system(size: tagFont(9, k: s), weight: .bold)).accessibilityHidden(true)
                    Text(words).font(.system(size: tagFont(10.5, k: s), weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7)
                }
            }
            // (换盒子 a hint: a touch anywhere on the drawer's front pulls it out)
            .opacity(deskDrawerTag ? 1 : 0)
            .animation(.easeInOut(duration: 0.45), value: deskDrawerTag)
            .allowsHitTesting(deskDrawerTag)
            .accessibilityLabel(Text(words))
            .accessibilityIdentifier("app.pencil.desk-drawer")
        }
    }

    /// The drawer pulled out: its floor and sides, each box in its place, its name and its colours.
    private func deskDrawerWell(_ size: CGSize, depth: Double) -> some View {
        let styles = PencilBoxStyle.offered(pad: PadLayoutGate.allowed)
        let columns = PencilDesk.columns(size, boxes: styles.count)
        let w = PencilDesk.slotWidth(size, boxes: styles.count)
        let boxH = w * PencilArt.lid.width / PencilArt.lid.height
        let rows = stride(from: 0, to: styles.count, by: columns).map { Array(styles[$0..<min($0 + columns, styles.count)]) }
        return ZStack(alignment: .top) {
            // (its wood is a picture only: VoiceOver finds the boxes and their colours, not an unnamed picture)
            PencilDrawerWell()
                .accessibilityHidden(true)
            VStack(spacing: 18) {
                ForEach(rows.indices, id: \.self) { row in
                    HStack(alignment: .top, spacing: 24) {
                        ForEach(rows[row]) { style in deskSlot(style, width: w, boxH: boxH) }
                    }
                }
            }
            .padding(.top, 28)
        }
        .clipped()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pencil-desk-drawer")
    }

    /// A box's place in the drawer: the box lying there (the one on the desk: its outline, 在桌上), its name on a slip,
    /// its colours (the one it is in ringed).
    private func deskSlot(_ style: PencilBoxStyle, width w: Double, boxH: Double) -> some View {
        let here = style == look.style
        let worn = here ? look : PencilBoxLook.remembered(style)
        let id = "pencil.desk.box.\(style.rawValue)"
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return VStack(spacing: 10) {
            Button { model.focus = id; deskWear(worn) } label: {
                ZStack {
                    if here {
                        shape.strokeBorder(PencilInk.ink.opacity(0.55), style: StrokeStyle(lineWidth: 1.3, dash: [7, 6]))
                        Text("在桌上").font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(PencilInk.ink.opacity(0.75))
                    } else {
                        PencilDeskBox(look: worn, quarter: true, preview: true)
                            .padding(6)
                            .shadow(color: PencilDeskTop.shade.opacity(0.35), radius: 4, x: 2, y: 3)
                    }
                }
                .frame(width: w, height: boxH)
                .contentShape(Rectangle())
                .overlay { if model.focusKeyed, model.focus == id { PencilCursorGlow(shape: shape, s: 1) } }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: style.title))
            .accessibilityValue(here ? Text("在桌上") : Text(verbatim: worn.colour.name))
            .accessibilityIdentifier("pencil-desk-style-\(style.rawValue)")
            Text(verbatim: style.title)
                .font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(PencilInk.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 8)
                .frame(width: w - 12, height: 26)
                .background(RoundedRectangle(cornerRadius: 3, style: .continuous).fill(PencilInk.paper))
                .overlay(RoundedRectangle(cornerRadius: 3, style: .continuous).strokeBorder(PencilInk.ink.opacity(0.8), lineWidth: 0.8))
                .shadow(color: PencilDeskTop.shade.opacity(0.3), radius: 1, x: 1.5, y: 1.5)
                .accessibilityHidden(true)
            // its colours, five to a row, a touch reaching 44 wide round each
            let colours = style.colours
            VStack(spacing: 0) {
                ForEach(Array(stride(from: 0, to: colours.count, by: 5)), id: \.self) { start in
                    HStack(spacing: 0) {
                        ForEach(colours[start..<min(start + 5, colours.count)], id: \.id) { colour in
                            let one = PencilBoxLook(style: style, colour: colour)
                            let on = one.id == look.id
                            Button { model.focus = id; deskWear(one) } label: {
                                Circle().fill(Color(red: colour.red, green: colour.green, blue: colour.blue))
                                    .overlay(Circle().strokeBorder(PencilInk.ink.opacity(0.7), lineWidth: 0.8))
                                    .frame(width: 18, height: 18)
                                    .padding(3)
                                    .overlay { if on { Circle().strokeBorder(PencilInk.ink, lineWidth: 1.6) } }
                                    .frame(width: 44, height: 32)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(verbatim: "\(style.title)：\(colour.name)"))
                            .accessibilityAddTraits(on ? .isSelected : [])
                            .accessibilityIdentifier("pencil-desk-colour-\(one.id)")
                        }
                    }
                }
            }
        }
        .frame(width: w)
    }

    /// 存为壁纸 while the drawer is out: at the top on the right; what it said for a moment under it.
    private func deskWallpaperKey(_ size: CGSize, s: Double) -> some View {
        ZStack(alignment: .topLeading) {
            paperTag(CGRect(x: (size.width - 28 - 120) / s, y: 30 / s, width: 120 / s, height: 34 / s), turn: 1.5, k: s, id: "pencil.desk.wallpaper",
                     reach: PencilTagReach(above: 20, below: 8), run: { saveDeskWallpaper(size) }) {
                HStack(spacing: 4 * s) {
                    Image(systemName: "square.and.arrow.down").font(.system(size: tagFont(9, k: s), weight: .bold)).accessibilityHidden(true)
                    Text("存为壁纸").font(.system(size: tagFont(10.5, k: s), weight: .bold, design: .rounded))
                }
                .opacity(deskSaving ? 0.5 : 1)
            }
            .accessibilityLabel(Text("存为壁纸"))
            .accessibilityIdentifier("pencil-desk-wallpaper")
            if let said = deskSaid {
                Text(verbatim: said)
                    .font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(PencilInk.ink.opacity(0.88), in: Capsule())
                    .fixedSize()
                    .position(x: size.width - 28 - 60, y: 30 + 34 + 26)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
    }

    /// The drawer pulled out or pushed in.
    private func deskDrawerTo(_ open: Bool) {
        guard deskDrawer != open, lidShut, !lidFlipping else { return }
        if open { deskLearn(drawer: true) }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) { deskDrawer = open }
        ConsoleSounds.shared.play(open ? .select : .back)
        ConsoleHaptics.shared.play(.faceButton, .press)
        NSLog("[pencil] the desk's drawer %@", open ? "pulled out" : "pushed in")
    }

    /// A box (or a colour of it) put on the desk: the box lying there now, the open box and the library's small one with it.
    private func deskWear(_ wanted: PencilBoxLook) {
        guard wanted.id != lookID else { ConsoleHaptics.shared.play(.smallButton, .press); return }
        withAnimation(.easeInOut(duration: 0.25)) { lookID = wanted.id }
        UserDefaults.standard.set(wanted.colour.id, forKey: PencilBoxLook.colourKey(wanted.style))
        ConsoleSounds.shared.play(.select)
        ConsoleHaptics.shared.play(.faceButton, .press)
        NSLog("[pencil] look %@, from the desk's drawer", wanted.id)
    }

    /// The desk as it is (its wood and glass, what lies under the glass, the box on it; no tags, no drawer), at the
    /// display's own pixels, into Photos (add only: the system asks the first time).
    private func saveDeskWallpaper(_ size: CGSize) {
        guard !deskSaving else { return }
        let picture = PencilDeskPicture(look: look, size: size, pieces: store.lid.sorted { $0.z < $1.z })
        let renderer = ImageRenderer(content: picture)
        renderer.scale = displayScale
        #if os(iOS)
        guard let image = renderer.uiImage, let jpeg = image.jpegData(compressionQuality: 0.92) else { deskSay(String(localized: "没存上")); return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("zero-desk-\(UUID().uuidString).jpg")
        do { try jpeg.write(to: url, options: .atomic) } catch { deskSay(String(localized: "没存上")); return }
        deskSaving = true
        ConsoleSounds.shared.play(.click)
        Task { @MainActor in
            let outcome = await SystemPhotos.add(url)
            try? FileManager.default.removeItem(at: url)
            deskSaving = false
            switch outcome {
            case .added:
                deskSay(String(localized: "已存到「照片」"))
                ConsoleHaptics.shared.play(.faceButton, .press)
                NSLog("[pencil] the desk saved as a wallpaper (%ld x %ld)", Int(image.size.width * image.scale), Int(image.size.height * image.scale))
            case .notAllowed:
                deskSay(String(localized: "「照片」没让存：设置 › Zero EMU › 照片"))
                NSLog("[pencil] the desk as a wallpaper: Photos did not allow it")
            case .failed, .off:
                deskSay(String(localized: "没存上"))
                NSLog("[pencil] the desk as a wallpaper: not saved")
            }
        }
        #endif
    }
    private func deskSay(_ words: String) {
        withAnimation(.easeOut(duration: 0.15)) { deskSaid = words }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            if deskSaid == words { withAnimation(.easeOut(duration: 0.3)) { deskSaid = nil } }
        }
    }

    /// The keys on the desk: 返回 and 打开盒盖, 换盒子; the drawer out, its boxes and 存为壁纸.
    private func registerDesk() {
        var rows: [[String]] = [[ConsoleAppModel.barLeft, "pencil.desk.open"], ["pencil.desk.drawer"]]
        var handlers: [String: () -> Void] = [ConsoleAppModel.barLeft: { model.pop() }, "pencil.desk.open": { openLid() },
                                              "pencil.desk.drawer": { deskDrawerTo(!deskDrawer) }]
        if deskDrawer {
            rows[0].append("pencil.desk.wallpaper")
            handlers["pencil.desk.wallpaper"] = { saveDeskWallpaper(deskSize) }
            var boxes: [String] = []
            for style in PencilBoxStyle.offered(pad: PadLayoutGate.allowed) {
                let id = "pencil.desk.box.\(style.rawValue)"
                boxes.append(id)
                handlers[id] = { deskWear(style == look.style ? look : PencilBoxLook.remembered(style)) }
            }
            rows.insert(boxes, at: 1)
        }
        model.layout = rows
        model.handlers = handlers
        model.adjusters = [:]
        model.registered(initial: "pencil.desk.open")
    }
    /// The window's size for 存为壁纸 from a key (the desk's last drawn size).
    private var deskSize: CGSize { PencilDeskTop.lastSize }
}

/// Round 34, an iPad: the desk's top, its wood filling what there is, the glass over it (a greenish edge, a light line
/// inside that, two long light streaks), stopping over the drawer's front (`foot`). Behind the open box and under the
/// shut one.
struct PencilDeskTop: View {
    var size: CGSize
    var foot = 0.0
    /// The desk's shadows' colour.
    static let shade = Color(red: 0.25, green: 0.15, blue: 0.06)
    /// The last size drawn (for what a key does away from the view's geometry).
    @MainActor static var lastSize = CGSize(width: 820, height: 1180)
    var body: some View {
        let glass = RoundedRectangle(cornerRadius: 22, style: .continuous)
        let w = max(0, size.width - 28), h = max(0, size.height - foot - 28)
        return ZStack(alignment: .topLeading) {
            PencilDeskWood()
                .frame(width: size.width, height: size.height)
            glass.fill(Color(red: 0.81, green: 0.90, blue: 0.87).opacity(0.12))
                .overlay(glass.strokeBorder(Color(red: 0.50, green: 0.68, blue: 0.61), lineWidth: 3))
                .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous).strokeBorder(Color(red: 0.91, green: 0.96, blue: 0.95).opacity(0.65), lineWidth: 1).padding(4))
                .overlay(alignment: .topLeading) {
                    Canvas { context, area in
                        var streak = Path()
                        streak.move(to: CGPoint(x: 106, y: 16)); streak.addLine(to: CGPoint(x: 26, y: 286))
                        context.stroke(streak, with: .color(.white.opacity(0.16)), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        var thin = Path()
                        thin.move(to: CGPoint(x: 156, y: 16)); thin.addLine(to: CGPoint(x: 86, y: 246))
                        context.stroke(thin, with: .color(.white.opacity(0.14)), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        var low = Path()
                        low.move(to: CGPoint(x: area.width - 46, y: area.height - 330)); low.addLine(to: CGPoint(x: area.width - 146, y: area.height - 50))
                        context.stroke(low, with: .color(.white.opacity(0.12)), style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    }
                    .blur(radius: 1.5)
                    .allowsHitTesting(false)
                }
                .frame(width: w, height: h)
                .offset(x: 14, y: 14)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
        .onAppear { PencilDeskTop.lastSize = size }
        .onChange(of: size) { _, now in PencilDeskTop.lastSize = now }
    }
}

/// The desk's wood (one picture, its middle filling what there is).
struct PencilDeskWood: View {
    var body: some View {
        GeometryReader { proxy in
            PencilImages.image("pencilbox-desk-wood.jpg").resizable().scaledToFill()
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
        }
    }
}

/// The drawer's front: the desk's wood darker, a line of light along its top, its brass pull.
struct PencilDeskApron: View {
    var body: some View {
        ZStack {
            PencilDeskWood().overlay(Color(red: 0.42, green: 0.27, blue: 0.15).opacity(0.55))
            VStack(spacing: 0) {
                Rectangle().fill(Color(red: 0.33, green: 0.22, blue: 0.12)).frame(height: 1.5)
                Rectangle().fill(Color(red: 0.93, green: 0.80, blue: 0.62).opacity(0.6)).frame(height: 1)
                Spacer(minLength: 0)
            }
            Capsule()
                .fill(LinearGradient(colors: [Color(red: 0.95, green: 0.85, blue: 0.57), Color(red: 0.70, green: 0.54, blue: 0.26)], startPoint: .top, endPoint: .bottom))
                .overlay(Capsule().strokeBorder(Color(red: 0.43, green: 0.33, blue: 0.13), lineWidth: 1))
                .frame(width: 92, height: 18)
                .shadow(color: PencilDeskTop.shade.opacity(0.45), radius: 1.5, x: 1.5, y: 2)
        }
    }
}

/// The drawer pulled out: its floor a lighter wood, its sides and back dark, the desk's edge's shadow across the top.
struct PencilDrawerWell: View {
    var body: some View {
        ZStack(alignment: .top) {
            Color(red: 0.52, green: 0.36, blue: 0.21)
            PencilDeskWood()
                .overlay(Color(red: 0.97, green: 0.88, blue: 0.72).opacity(0.42))
                .padding(.horizontal, 22).padding(.bottom, 8)
            LinearGradient(colors: [Color(red: 0.30, green: 0.19, blue: 0.10).opacity(0.62), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: 46)
        }
        .allowsHitTesting(false)
    }
}

/// Round 34: the open box's pictures' outlines on the desk (PencilOpenLayout.outlines), points of the drawing at `k`,
/// their corners round; none, the whole frame (its corners `corner`).
struct PencilOutlines: Shape {
    var rects: [CGRect]
    var corner: Double
    var k: Double
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let size = CGSize(width: corner * k, height: corner * k)
        if rects.isEmpty {
            path.addRoundedRect(in: rect, cornerSize: size, style: .continuous)
        } else {
            for r in rects { path.addRoundedRect(in: CGRect(x: r.minX * k, y: r.minY * k, width: r.width * k, height: r.height * k), cornerSize: size, style: .continuous) }
        }
        return path
    }
}

extension CGRect {
    /// This rect in points `f` times larger: the same place drawn at `k * f`.
    func shrunk(_ f: Double) -> CGRect { f == 1 ? self : CGRect(x: minX / f, y: minY / f, width: width / f, height: height / f) }
}

/// Round 34: the shut box as it lies on the desk (or in its drawer): the lid's picture in `look`, the lid's own
/// corners (the hinge's small, the others wide), turned a quarter to the right when `quarter` (its hinge at the top).
/// Its frame is the box as it lies. `preview`: a small picture of it, kept with others (the drawer's boxes, each in
/// its own look), not the box's own.
struct PencilDeskBox: View {
    var look: PencilBoxLook
    var quarter: Bool
    var preview = false
    @Environment(\.displayScale) private var displayScale
    var body: some View {
        GeometryReader { proxy in
            let w = quarter ? proxy.size.height : proxy.size.width, h = quarter ? proxy.size.width : proxy.size.height
            let tin = look.style == .cookie
            let u = w / (tin ? PencilArt.cookieLid.width : PencilArt.lid.width)
            picture(height: h)
                .resizable()
                .frame(width: w, height: h)
                // (the biscuit tin's lid round at every corner; a pencil box's small at its hinge)
                .clipShape(tin ? AnyShape(RoundedRectangle(cornerRadius: 46 * u, style: .continuous))
                               : AnyShape(UnevenRoundedRectangle(topLeadingRadius: 8 * u, bottomLeadingRadius: 8 * u, bottomTrailingRadius: 56 * u,
                                                                 topTrailingRadius: 56 * u, style: .continuous)))
                .rotationEffect(.degrees(quarter ? 90 : 0))
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }
    private func picture(height: Double) -> Image {
        let file = PencilBoxLid.lidFile(tall: false)
        if preview, let small = PencilImages.preview(file, look: look, height: max(60, height * displayScale)) { return PencilImages.image(small) }
        return PencilImages.image(file, look: look)
    }
}

/// Round 34: the desk as a wallpaper: its wood and glass, what lies under the glass, the box lying on it.
struct PencilDeskPicture: View {
    var look: PencilBoxLook
    var size: CGSize
    var pieces: [PencilPiece]
    var body: some View {
        let top = CGSize(width: size.width, height: max(1, size.height - PencilDesk.apron))
        let lying = PencilDesk.box(in: top, style: look.style)
        return ZStack(alignment: .topLeading) {
            PencilDeskTop(size: size)
            PencilLidPicture(look: look, canvas: top, pieces: pieces, desk: true)
            PencilDeskBox(look: look, quarter: lying.quarter)
                .shadow(color: PencilDeskTop.shade.opacity(0.4), radius: 9, x: 4, y: 7)
                .frame(width: lying.rect.width, height: lying.rect.height)
                .offset(x: lying.rect.minX, y: lying.rect.minY)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .environment(\.colorScheme, .light)
    }
}

/// 11-15 (a phone): the lid turning over onto the box, 0 open … 1 shut,
/// drawn flat: its inside foreshortened toward the hinge (the drawing's
/// middle, PencilOpenLayout.hinge) until it stands
/// on edge, then its outside coming down over the box; darker the more it stands up. Each frame of a turn drawn as it is
/// (Animatable), the inside giving way to the outside half way.
private struct LidTurnFace: ViewModifier, Animatable {
    var turn: Double
    let outside: Bool
    let across: Bool
    var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }
    func body(content: Content) -> some View {
        let c = cos(min(1, max(0, turn)) * Double.pi)
        let open = outside ? max(0, -c) : max(0, c)
        return content
            .colorMultiply(Color(white: 1 - 0.38 * (1 - open)))
            .scaleEffect(x: across ? max(0.001, open) : 1, y: across ? 1 : max(0.001, open), anchor: .center)
            .opacity(open > 0.002 ? 1 : 0)
    }
}

/// Round 34 (the book): the lid about its hinge at the box page's left edge, `turn` 0 standing on edge … 1 shut on
/// the box: turned in perspective, its free edge rising toward the eye as it opens (the view's x-axis turned
/// toward the eye: a turn the other way about y, `sign`); darker the more it stands up. Each frame drawn as it is.
private struct BookLidSwing: ViewModifier, Animatable {
    var turn: Double
    var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }
    static let sign = -1.0
    func body(content: Content) -> some View {
        let open = (1 - min(1, max(0, turn))) * 90
        return content
            .colorMultiply(Color(white: 1 - 0.38 * sin(open * Double.pi / 180)))
            .rotation3DEffect(.degrees(Self.sign * open), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.4)
            .opacity(open < 89.5 ? 1 : 0)
    }
}

/// Round 34 (the book): the shadow the swinging lid throws on the box page, past its free edge, softer and longer
/// the more it stands up; none shut or open.
private struct BookLidShade: View, Animatable {
    var turn: Double
    let width: Double
    let k: Double
    var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }
    var body: some View {
        let t = min(1, max(0, turn)), a = (1 - t) * Double.pi / 2
        let edge = width * cos(a), reach = (70 * sin(a) + 10) * k
        return LinearGradient(colors: [Color.black.opacity(0.34 * sin(a) + 0.06), .clear], startPoint: .leading, endPoint: .trailing)
            .frame(width: reach)
            .offset(x: edge)
            .opacity(t > 0.002 && t < 0.998 ? 1 : 0)
    }
}

/// The red button pressed: it goes down into its socket, a little darker.
private struct PencilPushStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .brightness(configuration.isPressed ? -0.1 : 0)
            .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
    }
}

/// The two straps' strings, run while either moves (PencilStrapString: a pull let go of bounces and settles).
/// Plain values, not published: the straps' TimelineView reads them each frame; `running` starts and stops it.
@MainActor final class PencilStrapMotion: ObservableObject {
    private(set) var strings = [PencilStrapString(length: 242), PencilStrapString(length: 242)]
    private var held: Int?
    private var last: Date?
    @Published private(set) var running = false
    /// Each frame: on by the time since the last (a held one stays as the finger has it).
    func advance(to date: Date, length: Double) {
        if abs(strings[0].length - length) > 0.5 { strings = [PencilStrapString(length: length), PencilStrapString(length: length)]; held = nil }
        let dt = last.map { date.timeIntervalSince($0) } ?? 0
        last = date
        for i in strings.indices where i != held { strings[i].step(dt) }
        if held == nil, !strings.contains(where: \.moving), running {
            last = nil
            DispatchQueue.main.async { if self.held == nil, !self.strings.contains(where: \.moving) { self.running = false } }
        }
    }
    func pull(_ strap: Int, at x: Double, by d: Double) {
        guard strings.indices.contains(strap) else { return }
        held = strap
        strings[strap].pull(at: x, by: d)
        if !running { running = true }
    }
    func letGo() {
        held = nil
        last = nil
        if !running { running = true }
    }
    func give(_ strap: Int, at x: Double) -> Double { strings.indices.contains(strap) ? strings[strap].give(at: x) : 0 }
}

/// The straps drawn as their strings lie: each band cut into thin upright slices, each slice moved by the give
/// where it is; the soft shadow under the band follows it; the ends (clips, caps, tacks, stitched ends) stay.
struct PencilStrapBands: View {
    var layout: PencilOpenLayout
    var k: Double
    var look: PencilBoxLook
    @ObservedObject var motion: PencilStrapMotion
    private static let slices = 36
    var body: some View {
        let band = PencilImages.image("pencilbox-strap-band.png", look: look).resizable()
        let end = PencilImages.image("pencilbox-strap-end.png", look: look).resizable()
        Canvas { context, _ in
            let bandImage = context.resolve(band), endImage = context.resolve(end)
            let x0 = layout.strapX0, x1 = layout.strapX1, h = layout.strapH, n = Self.slices
            for (strap, line) in layout.strapLines.enumerated() {
                let w = (x1 - x0) / Double(n)
                // the shadow: the band's shape, a little to the lower right, soft
                var shade = Path()
                for i in 0...n { let x = x0 + Double(i) * w; let p = CGPoint(x: (x + 1.5) * k, y: (line + 3.5 + motion.give(strap, at: x - x0)) * k); if i == 0 { shade.move(to: p) } else { shade.addLine(to: p) } }
                for i in stride(from: n, through: 0, by: -1) { let x = x0 + Double(i) * w; shade.addLine(to: CGPoint(x: (x + 1.5) * k, y: (line + 3.5 + h + motion.give(strap, at: x - x0)) * k)) }
                shade.closeSubpath()
                context.drawLayer { layer in
                    layer.addFilter(.blur(radius: 2.4 * k))
                    layer.fill(shade, with: .color(Color(red: 0.16, green: 0.12, blue: 0.07).opacity(0.38)))
                }
                // the band, slice by slice (its picture is `bandLength` points long, 11 + 2 high, the band from 1 down)
                for i in 0..<n {
                    let x = x0 + Double(i) * w, give = motion.give(strap, at: x + w / 2 - x0)
                    let slice = CGRect(x: x * k, y: (line - 12 + give) * k, width: w * k + 0.6, height: (h + 24) * k)
                    context.drawLayer { layer in
                        layer.clip(to: Path(slice))
                        layer.draw(bandImage, in: CGRect(x: x0 * k, y: (line - 1 + give) * k, width: layout.bandLength * k, height: 13 * k))
                    }
                }
                // the ends (their picture 18 × 23 points, the band's line 6 down)
                for x in [x0, x1] { context.draw(endImage, in: CGRect(x: (x - 9) * k, y: (line - 6) * k, width: 18 * k, height: 23 * k)) }
            }
        }
        .frame(width: layout.size.width * k, height: layout.size.height * k)
    }
}

enum PencilSheet: Identifiable, Equatable {
    /// (11-16: `card`, a postcard taken out big, its back up to be written on; `cards`, the postcards' tin)
    /// (11-19: `timetable`, the lid's timetable taken out big to be written on)
    case photos, pad, write(UUID?), card(UUID), cards, timetable
    var id: String {
        switch self {
        case .photos: return "photos"
        case .cards: return "cards"
        case .timetable: return "timetable"
        case .pad: return "pad"
        case .write(let id): return "write-\(id?.uuidString ?? "new")"
        case .card(let id): return "card-\(id.uuidString)"
        }
    }
}

// MARK: - 照片

/// The album's pictures (newest first) and, above them, Photos' own picker.
struct PencilPhotoSheet: View {
    /// (11-16: the picture is for a postcard made of it)
    var forCard = false
    var picked: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var photos: [CameraPhoto] = []
    /// Round 33: the picture chosen being read (fetched from iCloud, made small: PencilPicked); it could not be.
    @State private var reading = false
    @State private var unreadable = false
    #if os(iOS)
    @State private var item: PhotosPickerItem?
    #endif
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    #if os(iOS)
                    PhotosPicker(selection: $item, matching: .images, photoLibrary: .shared()) {
                        Label(PadLayoutGate.says(String(localized: "从 iPad 照片里选"), else: String(localized: "从 iPhone 照片里选")), systemImage: "photo.on.rectangle")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color(red: 0.97, green: 0.94, blue: 0.87), in: RoundedRectangle(cornerRadius: 12))
                    }
                    .disabled(reading)
                    .accessibilityIdentifier("pencil-photos-picker")
                    Text("只有你选的那几张会给 App，App 不读相册里别的照片。").font(.footnote).foregroundStyle(.white.opacity(0.85))
                    #endif
                    if reading {
                        HStack(spacing: 8) {
                            ProgressView().tint(.white)
                            Text("正在读取这张照片…").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("pencil-photos-reading")
                    } else if unreadable {
                        Text("这张照片读不出来，换一张试试。").font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                            .accessibilityIdentifier("pencil-photos-unreadable")
                    }
                    Text("掌机相册").font(.headline).foregroundStyle(.white).padding(.top, 6)
                    if photos.isEmpty {
                        Text("掌机相册里还没有照片：用相机拍几张。").font(.subheadline).foregroundStyle(.white.opacity(0.85))
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                            ForEach(photos) { photo in
                                Button { read(photo.url) } label: {
                                    PencilThumb(url: photo.url).frame(height: 92).clipped().clipShape(RoundedRectangle(cornerRadius: 6))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text(verbatim: photo.name))
                                .accessibilityIdentifier("pencil-album-photo")
                            }
                        }
                    }
                }
                .padding()
            }
            // (its own ground, as the box's other sheets have: the system's is dark in Dark Mode, under words drawn dark)
            .frame(maxWidth: .infinity)
            .background(PencilSheetGround())
            .navigationTitle(forCard ? Text("做一张明信片") : Text("贴一张照片"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } } }
        }
        .task { photos = CameraRoll.listShown().filter { !$0.isVideo }.sorted { $0.date > $1.date }.prefix(90).map { $0 } }
        #if os(iOS)
        .onChange(of: item) { _, chosen in
            guard let chosen, !reading else { return }
            reading = true
            unreadable = false
            Task { @MainActor in
                let data = await PencilPicked.load(chosen)
                reading = false
                // (let go of, so the same one can be picked again after it could not be read)
                item = nil
                if let data { picked(data) } else { unreadable = true }
            }
        }
        #endif
    }
    /// One of the album's, read and made small off the main thread.
    private func read(_ url: URL) {
        guard !reading else { return }
        reading = true
        unreadable = false
        Task { @MainActor in
            let data = await Task.detached(priority: .userInitiated) { PencilPicked.small(at: url) }.value
            reading = false
            if let data { picked(data) } else { unreadable = true }
        }
    }
}

/// A picture's small copy, read off the main thread.
struct PencilThumb: View {
    var url: URL
    @State private var image: CGImage?
    var body: some View {
        // (12-18) The picture fills the cell from its middle as the cell's overlay, and takes no touches: the cell
        // keeps the size the grid gives it (as a ZStack's child the picture gave the cell its own size, a wide one
        // lying over its neighbours), and a touch is the cell's alone (past the cell only the picture's drawing is
        // cut: a touch on the cell above or under a tall picture — a receipt, a strip — chose the tall one).
        Color(white: 0.85)
            .overlay { if let image { Image(decorative: image, scale: 1).resizable().scaledToFill().allowsHitTesting(false) } }
            .clipped()
            .contentShape(Rectangle())
            .task(id: url) {
                let url = url
                image = await Task.detached(priority: .userInitiated) { PencilThumb.read(url) }.value
            }
    }
    nonisolated static func read(_ url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 300,
                                        kCGImageSourceCreateThumbnailWithTransform: true]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

// MARK: - 游戏笔记

/// The pad's written pages, newest first: one copied onto a note.
struct PencilPadSheet: View {
    var picked: (PencilNote) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var sheets: [StickySheet] = []
    var body: some View {
        NavigationStack {
            ScrollView {
                if sheets.isEmpty {
                    Text("游戏笔记里还没有写过的便签。").font(.subheadline).foregroundStyle(.white.opacity(0.85)).padding()
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 10)], spacing: 10) {
                        ForEach(sheets) { sheet in
                            Button { picked(PencilNote(drawing: sheet.drawing, width: sheet.width, height: sheet.height, text: "", grid: sheet.grid == true)) } label: {
                                PencilPadThumb(sheet: sheet).frame(height: 140)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("pencil-pad-sheet")
                        }
                    }
                    .padding()
                }
            }
            // (as wide as the sheet whatever it holds: with no pages yet it was only as wide as its one line)
            .frame(maxWidth: .infinity)
            .background(PencilSheetGround())
            .navigationTitle(Text("贴一页游戏笔记"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } } }
        }
        .task { sheets = Array(StickyPadFiles.load().sheets.filter { $0.strokes > 0 }.reversed()) }
    }
}

struct PencilPadThumb: View {
    var sheet: StickySheet
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4).fill(StickyPaper.of(sheet).face)
            #if os(iOS)
            if let drawing = try? PKDrawing(data: sheet.drawing) {
                Image(uiImage: drawing.image(from: CGRect(x: 0, y: 0, width: sheet.width, height: sheet.height), scale: 1))
                    .resizable().scaledToFit().padding(6)
            }
            #endif
        }
        .shadow(color: .black.opacity(0.15), radius: 2, x: 1, y: 2)
    }
}

// MARK: - 镜子 (11-19)

#if os(iOS)
/// The plastic box's mirror, really one: the camera that faces the person looking at the display (the camera
/// program's 内侧 one), its picture running only while the mirror is open. Nothing of it is kept.
final class PencilMirrorCamera: NSObject, ObservableObject, @unchecked Sendable {
    enum State: Equatable { case off, asking, on, refused, blank }
    @Published private(set) var state = State.off
    /// Counts up each time the picture has started running (the glass sets its picture level then).
    @Published private(set) var runs = 0
    let session = AVCaptureSession()
    private(set) var device: AVCaptureDevice?
    private let queue = DispatchQueue(label: "foldarc.pencil.mirror")
    private var wanted = false

    func open() {
        wanted = true
        guard !CameraFeed.usesTestPicture else { state = .blank; return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            start()
        case .notDetermined:
            state = .asking
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self, self.wanted else { return }
                    NSLog("[pencil] the mirror: the camera %@", granted ? "may be used" : "may not be used")
                    if granted { self.start() } else { self.state = .refused }
                }
            }
        default:
            state = .refused
        }
    }

    func close() {
        wanted = false
        guard state != .off else { return }
        state = .off
        let running = session
        queue.async { if running.isRunning { running.stopRunning() } }
        NSLog("[pencil] the mirror shut")
    }

    private func start() {
        guard let device = CameraFeed.device(for: .inner), let input = try? AVCaptureDeviceInput(device: device) else {
            state = .blank
            NSLog("[pencil] the mirror: no camera faces this way")
            return
        }
        self.device = device
        state = .on
        NSLog("[pencil] the mirror open")
        let wanted = session
        queue.async { [weak self] in
            wanted.beginConfiguration()
            for old in wanted.inputs { wanted.removeInput(old) }
            if wanted.canSetSessionPreset(.high) { wanted.sessionPreset = .high }
            if wanted.canAddInput(input) { wanted.addInput(input) }
            wanted.commitConfiguration()
            if !wanted.isRunning { wanted.startRunning() }
            DispatchQueue.main.async { self?.runs += 1 }
        }
    }
}

/// The camera's picture in the mirror's glass: filling it, level however the iPhone is held, and the wrong way
/// round as a mirror's is.
private struct PencilMirrorPicture: UIViewRepresentable {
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
#endif

/// The plastic box's mirror, over its drawn glass. Shut it is the drawing, as it was; a touch opens it — the
/// camera's picture in the glass, a streak of light over it and the glass's edge — and another shuts it. It
/// shuts by itself when the box is left or the app is.
struct PencilMirrorGlass: View {
    @Binding var open: Bool
    /// Screen points a point of the box's picture.
    var k: Double
    var lit: Bool
    #if os(iOS)
    @StateObject private var camera = PencilMirrorCamera()
    /// (12-16) The iPhone Duo shut over the open box: the library, and the box in it, stay under the cover's face;
    /// the mirror shuts, its camera not left running unseen.
    @ObservedObject private var display = DisplayRoleMonitor.shared
    #endif
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PencilMirror.corner * k, style: .continuous)
        return Button { open.toggle() } label: {
            ZStack {
                if open {
                    reflection
                    // (the glass over it)
                    GeometryReader { proxy in
                        Path { path in
                            path.move(to: CGPoint(x: proxy.size.width * 0.2, y: proxy.size.height + 10))
                            path.addLine(to: CGPoint(x: proxy.size.width * 0.62, y: -10))
                        }
                        .stroke(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 8 * k, lineCap: .round))
                    }
                    .allowsHitTesting(false)
                    shape.strokeBorder(PencilInk.ink.opacity(0.9), lineWidth: max(0.8, 0.9 * k))
                } else {
                    Color.clear
                }
            }
            .clipShape(shape)
            .contentShape(shape)
            .overlay { if lit { PencilCursorGlow(shape: shape, s: k) } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("镜子"))
        .accessibilityValue(open ? Text("开着") : Text("关着"))
        .accessibilityIdentifier("app.pencil.mirror")
        #if os(iOS)
        .onChange(of: open) { _, now in
            if now { camera.open() } else { camera.close() }
            ConsoleHaptics.shared.play(.smallButton, .press)
        }
        .onChange(of: phase) { _, now in if now != .active { open = false } }
        .onChange(of: display.onCover) { _, onCover in
            guard onCover, open else { return }
            open = false
            NSLog("[pencil] the mirror shut: Zero EMU went to the cover")
        }
        .onDisappear { camera.close(); open = false }
        #endif
    }

    @ViewBuilder private var reflection: some View {
        #if os(iOS)
        switch camera.state {
        case .on:
            PencilMirrorPicture(camera: camera)
        case .refused:
            ZStack {
                silver
                Text("没有相机权限")
                    .font(.system(size: 9.5 * k, weight: .bold, design: .rounded)).foregroundStyle(PencilInk.ink.opacity(0.8))
                    .multilineTextAlignment(.center).padding(4 * k)
            }
        case .off, .asking, .blank:
            silver
        }
        #else
        silver
        #endif
    }
    /// A mirror with nothing to show: the light of a ceiling in it.
    private var silver: some View {
        LinearGradient(colors: [Color(red: 0.93, green: 0.96, blue: 0.97), Color(red: 0.71, green: 0.78, blue: 0.83)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

// MARK: - 课程表 (11-19)

/// (12-22) How far a finger has dragged the book's pages (points): only what goes with them follows it, not the box drawn
/// again for every move.
@MainActor private final class PencilPageSlide: ObservableObject {
    @Published var x = 0.0
}
/// `page`: where the page shown lies.
private struct PencilPageSlid: ViewModifier {
    @ObservedObject var slide: PencilPageSlide
    let page: Double
    func body(content: Content) -> some View { content.offset(x: page + slide.x) }
}

/// (12-22) Where a finger has a pencil, and what is drawn there, drawn again for each of its moves.
@MainActor private final class PencilPlace: ObservableObject {
    @Published var p = CGPoint.zero
}
private struct PencilAt<Drawn: View>: View {
    @ObservedObject var place: PencilPlace
    @ViewBuilder let drawn: (CGPoint) -> Drawn
    var body: some View { drawn(place.p) }
}

/// (12-22) Where one of the box's things on a finger is (its middle, points of the open box's drawing), and what holds it:
/// the finger; the lid it was let go of over; its well, or its way back to it. Only PencilTakenThing follows it.
/// `dragged`: a finger that came down on that thing drags (it, or the book's page), or did a moment ago: its lifting is
/// no touch on the thing's button.
@MainActor private final class PencilTakenPlace: ObservableObject {
    enum Hold { case home, finger, lid }
    @Published var at = CGPoint.zero
    @Published var hold = Hold.home
    private(set) var dragged: PencilThing?
    private var count = 0
    func drags(_ thing: PencilThing) {
        dragged = thing
        count += 1
    }
    func lifts() {
        let now = count
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { if self.count == now { self.dragged = nil } }
    }
}

/// (12-22) One of the box's things on a finger, over everything in the box, drawn as big as in its well (`u`): a little
/// bigger once it is lifted, and as big as on the lid (`onLid`; nil, it is not put down on one) once that has come under
/// it; its shadow farther from it until it lies there.
private struct PencilTakenThing: View {
    let thing: PencilThing
    let u: Double
    let onLid: Double?
    let turn: Double
    let k: Double
    @ObservedObject var place: PencilTakenPlace
    /// (it is there first as it lay in its well, and is lifted from there)
    @State private var up = false

    var body: some View {
        let art = thing.art, s = u * k, w = Double(art.size.width) * s, h = Double(art.size.height) * s
        let high = up && place.hold == .finger
        let size = !up || place.hold == .home ? 1 : (onLid.map { $0 / max(u, 0.001) } ?? 1.1)
        ZStack {
            PencilImages.image(art.shadowFile).resizable()
                .frame(width: w, height: h)
                .rotationEffect(.radians(turn))
                .offset(x: Double(art.shadow.width) * s * (high ? 1.8 : 1), y: Double(art.shadow.height) * s * (high ? 1.8 : 1))
                .opacity(high ? 0.8 : 1)
            ZStack {
                if thing.play != nil {
                    PencilThingFace(thing: thing, k: s, played: nil)
                } else {
                    PencilImages.image(art.file).resizable()
                }
                if thing == .calendar { PencilCalendarPage(k: s) }
            }
            .frame(width: w, height: h)
            .rotationEffect(.radians(turn))
        }
        .scaleEffect(size)
        .animation(.spring(response: 0.26, dampingFraction: 0.82), value: size)
        .animation(.spring(response: 0.26, dampingFraction: 0.82), value: high)
        .position(x: Double(place.at.x) * k, y: Double(place.at.y) * k)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { up = true }
    }
}

/// The timetable taken out of the lid, big, to be written on where it lies: a touch on a box and what is typed
/// goes into it (one field nobody sees holds it; the card shows it, and a mark where the next goes); the return
/// key goes on to the lesson under it. Under the card a row of subjects to put in the box with one touch, the
/// box rubbed out, all of them rubbed out. 完成 keeps it; 取消 leaves it as it was (asked first once something
/// is written: round 33). What is written is kept as a draft as it goes (PencilDrafts): the sheet taken away
/// with the box (the Duo shut, the program closed), the box opens it again with it.
struct PencilTimetableSheet: View {
    var style: PencilBoxStyle
    var done: () -> Void
    @ObservedObject private var store = PencilBoxStore.shared
    @ObservedObject private var hand = PencilHandFont.shared
    @State private var cells: [String]
    /// The timetable as the box has it (what 取消 leaves).
    @State private var kept: [String]
    @State private var askingCancel = false
    /// 完成 or 取消 chosen: nothing more is kept as a draft.
    @State private var closing = false
    /// (12-18) Why 完成 could not write the timetable down (the sheet stays up with it).
    @State private var said: String?
    /// The box being written in.
    @State private var chosen: Int?
    @FocusState private var typing: Bool
    private static let paper = Color(red: 0.97, green: 0.95, blue: 0.89)
    private static let pencil = Color(red: 0.33, green: 0.32, blue: 0.35)
    /// The card's own size, in the points its picture draws it with (the big one is this, scaled).
    private static let card = CGSize(width: 214, height: 152)
    private static let subjects = [String(localized: "语文"), String(localized: "数学"), String(localized: "英语"), String(localized: "体育"), String(localized: "音乐"),
                                   String(localized: "美术"), String(localized: "自然"), String(localized: "劳动"), String(localized: "自习")]

    init(style: PencilBoxStyle, done: @escaping () -> Void) {
        self.style = style
        self.done = done
        let saved = PencilTimetable.whole(PencilBoxStore.shared.lessons(in: style))
        _kept = State(initialValue: saved)
        // (round 33: what was being written when the sheet last went, if anything was)
        if let draft = PencilDrafts.shared.draft(.timetable)?.cells, draft.count == PencilTimetable.count {
            _cells = State(initialValue: draft)
        } else {
            _cells = State(initialValue: saved)
        }
    }
    /// Something here is not as the box has it.
    private var dirty: Bool { cells != kept }

    /// The colours each box's card is printed in: its title and days, its lines.
    private var colours: (title: Color, lines: Color) {
        switch style {
        case .tin: return (Color(red: 0.42, green: 0.54, blue: 0.35), Color(red: 0.56, green: 0.69, blue: 0.54))
        case .plastic: return (Color(red: 0.69, green: 0.31, blue: 0.25), Color(red: 0.88, green: 0.65, blue: 0.60))
        case .wood: return (Color(red: 0.31, green: 0.48, blue: 0.61), Color(red: 0.62, green: 0.71, blue: 0.79))
        case .canvas: return (Color(red: 0.24, green: 0.36, blue: 0.49), Color(red: 0.62, green: 0.70, blue: 0.78))
        case .cookie: return (Color(red: 0.42, green: 0.54, blue: 0.35), Color(red: 0.56, green: 0.69, blue: 0.54))
        }
    }
    /// Round 33: what is typed goes in as it is (cut to what the box holds once the box is left: cut while an input
    /// method is still putting the characters together, pinyin before they are chosen, it broke off what was being
    /// typed); what a box will not hold is drawn faint meanwhile.
    private var typed: Binding<String> {
        Binding(get: { chosen.map { cells[$0] } ?? "" },
                set: { new in if let chosen { cells[chosen] = String(new.filter { !$0.isNewline }) } })
    }
    /// The box written in cut to what it holds.
    private func settle() {
        guard let chosen, cells.indices.contains(chosen) else { return }
        let held = PencilTimetable.held(cells[chosen])
        if held != cells[chosen] { cells[chosen] = held }
    }
    /// Kept as a draft while it is not as the box has it.
    private func keepDraft() {
        guard !closing else { return }
        if dirty { PencilDrafts.shared.keep(.timetable, PencilDrafts.Draft(cells: cells)) } else { PencilDrafts.shared.drop(.timetable) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PencilSheetGround()
                GeometryReader { proxy in
                    ScrollView {
                        VStack(spacing: 14) {
                            card(width: min(proxy.size.width - 28, 540))
                            Text("点一格，直接写在里面；按换行写下一节。")
                                .font(.system(size: 12.5, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.92))
                                .multilineTextAlignment(.center).padding(.horizontal, 18)
                            if let said {
                                Text(verbatim: said)
                                    .font(.system(size: 12.5, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.92))
                                    .multilineTextAlignment(.center).padding(.horizontal, 18)
                            }
                            chips
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 14).padding(.bottom, 24)
                        // (a touch beside the card and the buttons: the keyboard away)
                        .contentShape(Rectangle())
                        .onTapGesture { typing = false }
                    }
                }
            }
            .navigationTitle(Text("课程表"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        typing = false
                        if dirty { askingCancel = true } else { closing = true; done() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        typing = false
                        settle()
                        // 12-18: its draft goes only once the box has the timetable on disk (PencilDrafts.finish); not
                        // written down, the sheet stays up with what is written in it, and says why.
                        if let failure = PencilDrafts.shared.finish(.timetable, write: { store.setTimetable(cells) }) { said = failure; return }
                        closing = true
                        ConsoleSounds.shared.play(.click)
                        done()
                    }
                    .accessibilityIdentifier("pencil-timetable-done")
                }
            }
            .onAppear { hand.ensure(.notes) }
            // Round 33: with something changed, a swipe down does not take it away; 取消 asks.
            .interactiveDismissDisabled(dirty)
            // (12-15: an alert, not a confirmation dialog: on iOS 26 that came as a popover with only 不保存 drawn.)
            .alert(Text("不保存课程表的改动？"), isPresented: $askingCancel) {
                Button("不保存", role: .destructive) {
                    closing = true
                    PencilDrafts.shared.drop(.timetable)
                    done()
                }
                Button("接着写", role: .cancel) { }
            } message: {
                Text("课程表还是原来的样子。")
            }
        }
        .onChange(of: cells) { _, _ in keepDraft() }
        .onChange(of: typing) { _, now in if !now { settle() } }
        .onAppear { PencilDrafts.shared.show(.timetable); keepDraft() }
        .onDisappear { PencilDrafts.shared.hide(.timetable) }
    }

    private func choose(_ index: Int) {
        settle()
        chosen = index
        typing = true
    }
    /// On to the box written in next (after the last, the keyboard is put away).
    private func goOn() {
        settle()
        guard let chosen else { return }
        if let next = PencilTimetable.next(after: chosen) {
            self.chosen = next
        } else {
            self.chosen = nil
            typing = false
        }
    }

    private func card(width: Double) -> some View {
        let s = width / Self.card.width, height = Self.card.height * s
        let place = PencilTimetable.Place(card: CGRect(origin: .zero, size: Self.card))
        let printed = colours
        let shape = RoundedRectangle(cornerRadius: 5 * s, style: .continuous)
        return ZStack(alignment: .topLeading) {
            shape.fill(Self.paper)
            shape.strokeBorder(PencilInk.ink.opacity(0.85), lineWidth: max(1, 0.7 * s))
            Text(verbatim: "课 程 表")
                .font(.system(size: 12 * s, weight: .bold)).foregroundStyle(printed.title)
                .position(x: width / 2, y: 18 * s)
                .accessibilityHidden(true)
            Path { path in
                for column in 0...PencilTimetable.days {
                    let x = (place.grid.x + place.cell.width * Double(column)) * s
                    path.move(to: CGPoint(x: x, y: place.grid.y * s))
                    path.addLine(to: CGPoint(x: x, y: (place.grid.y + place.cell.height * Double(PencilTimetable.lessons + 1)) * s))
                }
                for row in 0...(PencilTimetable.lessons + 1) {
                    let y = (place.grid.y + place.cell.height * Double(row)) * s
                    path.move(to: CGPoint(x: place.grid.x * s, y: y))
                    path.addLine(to: CGPoint(x: (place.grid.x + place.cell.width * Double(PencilTimetable.days)) * s, y: y))
                }
            }
            .stroke(printed.lines, lineWidth: max(0.8, 0.6 * s))
            .accessibilityHidden(true)
            ForEach(0..<PencilTimetable.days, id: \.self) { day in
                Text(verbatim: PencilTimetable.dayNames[day])
                    .font(.system(size: 9 * s, weight: .semibold)).foregroundStyle(printed.title)
                    .position(x: (place.grid.x + place.cell.width * (Double(day) + 0.5)) * s, y: (place.grid.y + place.cell.height / 2) * s)
                    .accessibilityHidden(true)
            }
            ForEach(0..<PencilTimetable.count, id: \.self) { index in
                box(index, place: place, s: s)
            }
            // (what is typed goes into this; nothing of it is seen, and no touch reaches it)
            TextField("", text: typed)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .submitLabel(.next)
                .foregroundStyle(.clear)
                .tint(.clear)
                .focused($typing)
                .onSubmit {
                    goOn()
                    // (the return key puts the keyboard away: it is wanted again for the next box)
                    if chosen != nil { DispatchQueue.main.async { typing = true } }
                }
                .frame(width: place.cell.width * s, height: place.cell.height * s)
                .position(x: PencilTimetable.middle(place, index: chosen ?? 0).x * s, y: PencilTimetable.middle(place, index: chosen ?? 0).y * s)
                .allowsHitTesting(false)
                .accessibilityLabel(Text("课程表"))
                .accessibilityIdentifier("pencil-timetable-field")
        }
        .frame(width: width, height: height)
        .compositingGroup()
        .shadow(color: .black.opacity(0.25), radius: 7, x: 2, y: 5)
    }

    /// One box of the card: what is written in it, the mark where the next goes when it is the one written in.
    private func box(_ index: Int, place: PencilTimetable.Place, s: Double) -> some View {
        let at = PencilTimetable.middle(place, index: index)
        let day = index % PencilTimetable.days, lesson = index / PencilTimetable.days
        let written = cells[index], held = PencilTimetable.held(written)
        return Button { choose(index) } label: {
            HStack(spacing: 0.6 * s) {
                HStack(spacing: 0) {
                    Text(verbatim: held).foregroundStyle(Self.pencil)
                    // (typed past what the box holds: faint until the box is left, then cut)
                    if held.count < written.count {
                        Text(verbatim: String(written.dropFirst(held.count))).foregroundStyle(Self.pencil.opacity(0.35))
                    }
                }
                .font(hand.font(.notes, size: 10.5 * s))
                .lineLimit(1).minimumScaleFactor(0.5)
                if chosen == index {
                    TimelineView(.periodic(from: .now, by: 0.5)) { context in
                        Rectangle().fill(PencilInk.tealDeep)
                            .opacity(Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 0 ? 1 : 0.12)
                    }
                    .frame(width: max(1.5, 0.5 * s), height: place.cell.height * 0.66 * s)
                }
            }
            .frame(width: (place.cell.width - 2) * s, height: (place.cell.height - 1) * s)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(x: at.x * s, y: at.y * s)
        // (12-16: in English the day's number, not the Chinese one's character: "Day 1, lesson 1")
        .accessibilityLabel(Text("星期\(UILanguage.isChinese ? PencilTimetable.dayNames[day] : String(day + 1))，第 \(lesson + 1) 节"))
        .accessibilityValue(Text(verbatim: cells[index]))
        .accessibilityAddTraits(chosen == index ? .isSelected : [])
        .accessibilityIdentifier("pencil-timetable-\(day)-\(lesson)")
    }

    /// Under the card: a subject put into the box being written in (then on to the next), that box rubbed out,
    /// all of them rubbed out.
    private var chips: some View {
        let columns = [GridItem(.adaptive(minimum: 68), spacing: 8)]
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(Array(Self.subjects.enumerated()), id: \.offset) { place, subject in
                chip(Text(verbatim: subject), name: "pencil-timetable-subject-\(place)") {
                    let index = chosen ?? cells.firstIndex(where: \.isEmpty) ?? 0
                    cells[index] = subject
                    chosen = index
                    goOn()
                    ConsoleSounds.shared.play(.click)
                }
            }
            chip(Text("擦掉这一格"), name: "pencil-timetable-rub") {
                if let chosen { cells[chosen] = ""; ConsoleSounds.shared.play(.back) }
            }
            .disabled(chosen == nil)
            .opacity(chosen == nil ? 0.5 : 1)
            chip(Text("全部擦掉"), name: "pencil-timetable-rub-all") {
                cells = Array(repeating: "", count: PencilTimetable.count)
                ConsoleSounds.shared.play(.back)
            }
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: 540)
    }
    private func chip(_ title: Text, name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            title
                .font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(PencilInk.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 8).frame(maxWidth: .infinity, minHeight: 40)
                .background(Capsule().fill(PencilInk.paper))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(name)
    }
}

// MARK: - 明信片: the tin and the big postcard

/// 11-17, 明信片's sheet. A little tin with every postcard standing in it, a blank one in front of them; the one
/// touched is taken out and shown big (PencilBigCard): looked at on both sides, given a picture, written on.
/// Opened for one postcard (held in its slot, or on the cover), it shows that one big at once, its back up.
struct PencilCardDesk: View {
    enum Start: Equatable { case tin, card(UUID) }
    var start: Start
    /// The postcards, in the order the box has them.
    var cards: [PencilPiece] = []
    /// Shut: the postcard the pile is to turn to (nil: none).
    var done: (UUID?) -> Void
    /// 11-22: opened by a touch on the postcode or the lines of the postcard on the lid: written there first.
    var writeFirst: PencilBigCard.Field?
    @ObservedObject private var store = PencilBoxStore.shared
    @State private var out: UUID?
    /// The one out was made just now, of nothing yet (given up, or left with nothing on it, it is thrown away).
    @State private var made = false
    /// The one touched in the tin, on its way out.
    @State private var lifted: UUID?

    init(start: Start, cards: [PencilPiece] = [], writeFirst: PencilBigCard.Field? = nil, done: @escaping (UUID?) -> Void) {
        self.start = start
        self.cards = cards
        self.writeFirst = writeFirst
        self.done = done
        if case .card(let id) = start { _out = State(initialValue: id) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                PencilSheetGround()
                if let out {
                    PencilBigCard(id: out, backFirst: start != .tin, made: made, toTin: start == .tin ? backToTin : nil,
                                  writeFirst: start == .tin ? nil : writeFirst, done: { kept in done(kept ? out : nil) })
                        .id(out)
                        .transition(.scale(scale: 0.7).combined(with: .opacity))
                } else {
                    PencilCardTin(cards: cards, onLid: Set(store.lid.map(\.id)), lifted: lifted, take: take, make: make)
                        .transition(.opacity)
                        .navigationTitle(Text("明信片"))
                        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("取消") { done(nil) } } }
                }
            }
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
        }
    }

    /// The big postcard put back: the tin again.
    private func backToTin(_ kept: Bool) {
        withAnimation(.easeOut(duration: 0.2)) { out = nil; made = false; lifted = nil }
    }
    /// One touched in the tin: it rises a little, and is out.
    private func take(_ id: UUID) {
        guard lifted == nil else { return }
        ConsoleSounds.shared.play(.cardFlip)
        ConsoleHaptics.shared.play(.smallButton, .press)
        withAnimation(.easeOut(duration: 0.16)) { lifted = id }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.17) {
            withAnimation(.easeOut(duration: 0.22)) { made = false; out = id }
        }
    }
    /// The blank one in front: a new postcard, nothing on it yet.
    private func make() {
        guard lifted == nil, let id = store.addBlankCard() else { return }
        ConsoleSounds.shared.play(.cardFlip)
        ConsoleHaptics.shared.play(.smallButton, .press)
        withAnimation(.easeOut(duration: 0.22)) { made = true; out = id }
    }
}

/// The postcards' tin (PencilCardTinLayout): its lid open behind, the postcards standing in a row, each showing
/// its top over the one in front; in front of them all a blank one, a new one's place; the tin's front wall over
/// their feet.
struct PencilCardTin: View {
    var cards: [PencilPiece]
    var onLid: Set<UUID>
    var lifted: UUID?
    var take: (UUID) -> Void
    var make: () -> Void
    /// The box the tin is opened from: a postcard on its lid is said to be there in that box's words.
    @Environment(\.boxKind) private var box
    private static let ink = Color(red: 0.23, green: 0.17, blue: 0.14)
    private static let teal = Color(red: 0.17, green: 0.37, blue: 0.34)
    /// A postcard with nothing on it (the place of a new one).
    private static let blank = PencilPiece(id: UUID(), kind: .postcard, x: 0.5, y: 0.5, angle: 0, scale: 1, z: 0, magnet: nil)

    var body: some View {
        GeometryReader { proxy in
            let size = PencilCardTinLayout.size
            let k = max(0.6, min(1.7, min((proxy.size.width - 24) / size.width, (proxy.size.height - 86) / size.height)))
            ScrollView {
                VStack(spacing: 12) {
                    tin(k)
                    Text("点一张，抽出来看；最前面空白的那张是新做一张。")
                        .font(.system(size: 13, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.92))
                        .multilineTextAlignment(.center).padding(.horizontal, 18)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
            }
        }
    }

    private func tin(_ k: Double) -> some View {
        let size = PencilCardTinLayout.size, count = cards.count
        let head = PencilCardTinLayout.headroom(count: count)
        // (index 0, the first the box has, stands nearest the front, just behind the blank one)
        let row = Array(cards.reversed().enumerated())
        let wall = size.height - PencilCardTinLayout.rim
        return ZStack(alignment: .topLeading) {
            PencilImages.image("pencilbox-cardtin-back.png").resizable()
                .frame(width: size.width * k, height: size.height * k)
                .position(x: size.width / 2 * k, y: (head + size.height / 2) * k)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            ForEach(row, id: \.element.id) { place, piece in
                standing(piece, place: place, name: cards.count - 1 - place, head: head, k: k)
            }
            standing(Self.blank, place: count, name: nil, head: head, k: k)
            // (its front wall, over the cards' feet; no touch goes through it to them)
            PencilImages.image("pencilbox-cardtin-front.png").resizable()
                .frame(width: size.width * k, height: size.height * k)
                .position(x: size.width / 2 * k, y: (head + size.height / 2) * k)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            Color.clear
                .frame(width: size.width * k, height: wall * k)
                .contentShape(Rectangle())
                .onTapGesture { }
                .position(x: size.width / 2 * k, y: (head + PencilCardTinLayout.rim + wall / 2) * k)
                .accessibilityHidden(true)
        }
        .frame(width: size.width * k, height: (size.height + head) * k, alignment: .topLeading)
        .compositingGroup()
        .shadow(color: .black.opacity(0.28), radius: 9 * k, x: 3 * k, y: 6 * k)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pencil-cardtin")
    }

    /// One postcard standing in the tin (`name`: which of the box's it is; nil, the blank one).
    private func standing(_ piece: PencilPiece, place: Int, name: Int?, head: Double, k: Double) -> some View {
        let at = PencilCardTinLayout.place(place, count: cards.count)
        let face = CGSize(width: PencilCard.face.width * at.scale * k, height: PencilCard.face.height * at.scale * k)
        // (what is touched is what shows of it: its top, down to the one in front, or to the tin's rim; the rest
        // of its picture hangs below, behind them)
        let strip = PencilCardTinLayout.shows(place, count: cards.count) * k
        let hang = (face.height - strip) / 2
        let art = piece.art
        var shown = piece
        shown.back = nil
        let rise = lifted == piece.id ? -46.0 * k : 0
        return Button { if name == nil { make() } else { take(piece.id) } } label: {
            ZStack {
                PencilPieceView(piece: shown, u: k, scale: at.scale, layer: .shadow, magnets: false)
                    .offset(x: art.shadow.width * k * at.scale, y: hang + art.shadow.height * k * at.scale)
                PencilPieceView(piece: shown, u: k, scale: at.scale, layer: .face, magnets: false)
                    .offset(y: hang)
                if name == nil {
                    Label("新做一张", systemImage: "plus")
                        .font(.system(size: 13 * k, weight: .heavy, design: .rounded)).foregroundStyle(Self.teal)
                        .offset(y: -strip / 2 + 20 * k)
                } else if onLid.contains(piece.id) {
                    Text(verbatim: box.onLidCaption)
                        .font(.system(size: 8.5 * k, weight: .heavy, design: .rounded)).foregroundStyle(Self.ink)
                        .padding(.horizontal, 5 * k).padding(.vertical, 1.5 * k)
                        .background(Color(red: 0.97, green: 0.94, blue: 0.87), in: Capsule())
                        .offset(x: face.width / 2 - 30 * k, y: -strip / 2 + 11 * k)
                }
            }
            .frame(width: face.width, height: strip)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(y: rise)
        .position(x: at.middle.x * k, y: (at.top + head) * k + strip / 2)
        .accessibilityLabel(Text(verbatim: name == nil ? String(localized: "新做一张") : piece.fullTitle))
        .accessibilityValue(Text(verbatim: onLid.contains(piece.id) ? box.onLid : ""))
        .accessibilityIdentifier(name.map { "pencil-cards-\($0)" } ?? "pencil-cards-new")
    }
}

/// 11-17: a postcard taken out and shown big. Its picture side: a touch turns it over (one made here with no
/// picture yet has 添加照片 in its middle); under it, a new picture for it, onto the lid or back off it, thrown
/// away (one made here). Its back is written on where it lies: a touch on the postcode's boxes or on the lines
/// and what is typed goes straight into them (two fields nobody sees hold it; the card shows it, and a mark
/// where the next goes); a touch on the stamp goes to the stamps under the card (another scenery's, a picture of
/// one's own); a touch anywhere else puts the keyboard away, or turns the card back. 11-22: the postcode's whole
/// row and the whole right part under the stamp take the touch (PencilCard.part); opened to be written on, the
/// keyboard comes up at once, on the part touched on the lid (`writeFirst`) or on the lines.
struct PencilBigCard: View {
    var id: UUID
    var backFirst = false
    /// Opened by a touch on the postcode or on the lines of the postcard on the lid: written there first.
    var writeFirst: Field?
    /// Made just now: given up, or left with nothing on it, it is thrown away.
    var made = false
    /// Back to the tin it came out of (nil: it was opened by itself); `true`: the postcard is still there.
    var toTin: ((Bool) -> Void)?
    /// Finished with (`true`: the postcard is there, to be turned to in its slot).
    var done: (Bool) -> Void
    /// The box the postcard is opened from: the key that puts it on the lid or brings it back says so in that box's
    /// words.
    @Environment(\.boxKind) private var box
    @ObservedObject private var store = PencilBoxStore.shared
    @State private var back: Bool
    /// Half way over (squeezed to its edge).
    @State private var turning = false
    @State private var words: String
    @State private var postcode: String
    @State private var choosingStamp = false
    @State private var choosingPhoto = false
    @State private var stampsLit = false
    @State private var discarding = false
    @State private var said: String?
    /// The three lines are full: said while more is typed than they hold (round 33: it stays typed until the
    /// lines are left, then is cut — cut while an input method was still putting it together, it broke off).
    @State private var full = false
    /// Round 33: what its back had when it came out (what 不要这次写的 puts back), and whether it was made just now
    /// (said by the tin, or by the draft it opened on).
    @State private var keptWords: String
    @State private var keptPostcode: String
    @State private var madeHere: Bool
    @State private var askingRevert = false
    /// Put back, finished with or thrown away: nothing more is kept as a draft.
    @State private var closing = false
    /// 11-22: its own picture being dragged and pinched on its front (PencilCardPlace).
    @GestureState private var moving: CGSize = .zero
    @GestureState private var pinching: Double = 1
    @FocusState private var focus: Field?
    #if os(iOS)
    /// The keyboard on the screen (its own notes say).
    @State private var keyboardUp = false
    #endif
    /// 12-10: counted up each time the keyboard has come up or changed its height (the scroll follows it).
    @State private var keyboardShows = 0
    /// (12-18) Where the keyboard's top edge is in the window while it is up or coming up (nil: none in the way),
    /// and how tall what is under the card's back stands, down to 不要这次写的's foot: the card is drawn as wide as
    /// lets them all fit with the keyboard up (cardWidth).
    @State private var keyboardTop: Double? = nil
    @State private var under = 0.0
    @ObservedObject private var hand = PencilHandFont.shared
    enum Field { case postcode, words }
    private static let paper = Color(red: 0.98, green: 0.97, blue: 0.94)
    private static let ink = Color(red: 0.23, green: 0.17, blue: 0.14)
    private static let tealDeep = Color(red: 0.17, green: 0.37, blue: 0.34)

    init(id: UUID, backFirst: Bool = false, made: Bool = false, toTin: ((Bool) -> Void)? = nil, writeFirst: Field? = nil,
         done: @escaping (Bool) -> Void) {
        self.id = id
        self.backFirst = backFirst
        self.writeFirst = writeFirst
        self.made = made
        self.toTin = toTin
        self.done = done
        let piece = PencilBoxStore.shared.piece(id)
        // (round 33: what was being written on its back when its sheet last went, if anything was)
        let draft = PencilDrafts.shared.draft(.card(id))
        _back = State(initialValue: backFirst || draft != nil)
        _keptWords = State(initialValue: piece?.words ?? "")
        _keptPostcode = State(initialValue: piece?.postcode ?? "")
        _words = State(initialValue: draft?.words ?? piece?.words ?? "")
        _postcode = State(initialValue: draft?.postcode ?? piece?.postcode ?? "")
        _madeHere = State(initialValue: made || draft?.made == true)
    }
    /// Its back is not as the box has it.
    private var dirty: Bool { PencilCard.held(words) != keptWords || PencilCard.digits(postcode) != keptPostcode }
    /// Kept as a draft while its back is not as the box has it.
    private func keepDraft() {
        guard !closing else { return }
        if dirty {
            PencilDrafts.shared.keep(.card(id), PencilDrafts.Draft(words: words, postcode: postcode, made: madeHere ? true : nil))
        } else {
            PencilDrafts.shared.drop(.card(id))
        }
    }

    /// The postcard as it will be: the side that is up, what is typed on its back.
    private var shown: PencilPiece? {
        guard var piece = store.piece(id) else { return nil }
        let held = PencilCard.held(words), digits = PencilCard.digits(postcode)
        piece.back = back ? true : nil
        piece.words = held.isEmpty ? nil : held
        piece.postcode = digits.isEmpty ? nil : digits
        return piece
    }
    private var onLid: Bool { store.lid.contains { $0.id == id } }

    /// (12-18) The card's width: `roomy`, as wide as the sheet has room for; with the keyboard up on its back, as
    /// wide as lets 不要这次写的 stand over the keyboard with the card's top edge still clear of the header. The
    /// keyboard's coming lifts what is under the back over it (12-10: 不要这次写的's point 95 percent down at the
    /// view's, its height 42); on a short phone with the whole keyboard up the card's top edge went up behind the header.
    /// So the lift is held to the room over the card's paper (the gap of 14 over the card and the margin round the
    /// paper in its picture) less 4 points, and the card drawn as much smaller as that needs, never under 60 percent
    /// of `roomy`; with room enough (a larger phone, an iPad, the number pad) it is as it was. `top`: the scroll's
    /// top edge (the header's foot) in the window's points, as `keyboardTop` is.
    private func cardWidth(_ roomy: Double, top: Double) -> Double {
        guard back, focus != nil, let keyboardTop, under > 0 else { return roomy }
        let view = keyboardTop - top
        guard view > 0 else { return roomy }
        let art = PencilCard.size
        let margin = Double(art.height - PencilCard.face.height) / 2
        // 不要这次写的's foot once the scroll has lifted it, from the scroll's top; before the lift it is at
        // 14 + the card (art.height × k) + 14 + `under`. The lift, that less `foot`, held to 14 + margin × k − 4:
        let foot = view * 0.95 + 42 * 0.05
        let k = (foot - under - 18) / (Double(art.height) - margin)
        return min(roomy, max(roomy * 0.6, k * Double(art.width)))
    }

    var body: some View {
        GeometryReader { proxy in
            let width = cardWidth(min(proxy.size.width - 28, 500), top: proxy.frame(in: .global).minY)
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(spacing: 14) {
                        if let piece = shown {
                            card(piece, width: width) {
                                focus = nil
                                withAnimation(.easeOut(duration: 0.2)) { scroll.scrollTo("stamps", anchor: .bottom); stampsLit = true }
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { withAnimation(.easeOut(duration: 0.4)) { stampsLit = false } }
                            }
                            // (11-23: how to use it, only on a new console the first time: OnceHintView)
                            if back {
                                VStack(spacing: 14) {
                                    OnceHintView("postcard-back") { Text("点横线或邮编的格子，直接写在明信片上；点邮票换一张；点别处翻回正面。").modifier(Hint()) }
                                    if full {
                                        Text("三条横线写满了，后面的字不会写上去。").modifier(Hint())
                                    }
                                    stamps.id("stamps")
                                    chip("放弃本次修改", symbol: "arrow.uturn.backward", name: "pencil-bigcard-revert") { focus = nil; askingRevert = true }
                                        .disabled(!dirty)
                                        .opacity(dirty ? 1 : 0.45)
                                        .id("revert")
                                }
                                // (12-18) how tall it stands, down to 不要这次写的's foot (cardWidth)
                                .onGeometryChange(for: Double.self, of: { Double($0.size.height) }) { under = $0 }
                            } else {
                                if piece.isMadeCard && piece.ownFront != true {
                                    OnceHintView("postcard-add-photo") { Text("点中间的按钮添加照片；点别处翻到背面。").modifier(Hint()) }
                                } else if piece.ownFront == true {
                                    OnceHintView("postcard-crop") { Text("在明信片上拖动照片，挑露出来的部分（两指可以放大）；点一下翻到背面。").modifier(Hint()) }
                                } else {
                                    OnceHintView("postcard-flip") { Text("点一下明信片，翻到背面。").modifier(Hint()) }
                                }
                                actions(piece)
                            }
                            if let said {
                                Text(verbatim: said).modifier(Hint())
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 14).padding(.bottom, 24)
                    // (12-18: the card drawn smaller and back as the keyboard comes and goes: cardWidth)
                    .animation(.easeOut(duration: 0.25), value: width)
                }
                // 12-10: the keyboard up (or grown: an input method's row of candidates), what is under the
                // postcard's back is brought up over it — 不要这次写的 stood half behind the keyboard.
                .onChange(of: keyboardShows) { _, _ in
                    guard back, focus != nil else { return }
                    withAnimation(.easeOut(duration: 0.25)) { scroll.scrollTo("revert", anchor: UnitPoint(x: 0.5, y: 0.95)) }
                }
            }
        }
        // (what is typed is kept to what the card holds: six digits; the three lines' worth of words)
        .onChange(of: postcode) { _, typed in
            let kept = PencilCard.digits(typed)
            if kept != typed { postcode = kept }
            keepDraft()
        }
        .onChange(of: words) { _, typed in
            let over = PencilCard.held(typed) != typed
            if over != full { withAnimation(.easeOut(duration: 0.15)) { full = over } }
            keepDraft()
        }
        // (the lines left: what they do not hold is cut now)
        .onChange(of: focus) { old, now in
            guard old == .words, now != .words else { return }
            let held = PencilCard.held(words)
            if held != words { words = held }
        }
        // (a draft no longer unlike what the box has goes now: it would open the sheet again once it went)
        .onAppear { PencilDrafts.shared.show(.card(id)); keepDraft() }
        .onDisappear {
            PencilDrafts.shared.hide(.card(id))
            // (round 33: one made just now and left with nothing on it — the sheet swiped away, or gone with the
            // box — is not kept; with words being written on it, it stays, and its draft opens it again)
            if madeHere, !closing, !choosingPhoto, PencilDrafts.shared.draft(.card(id)) == nil, store.piece(id)?.isBlankCard == true {
                store.discard(id)
                NSLog("[pencil] a blank postcard made just now, left: thrown away")
            }
        }
        .onAppear {
            hand.ensure(.notes)
            // Opened to be written on (写字, 写背面, a touch on the card on the lid): the keyboard comes up at once,
            // on the part touched there, else on the lines, as a note's 写字 does.
            // Asked for once the sheet has come up (asked for while it was still coming, on the phone the focus was
            // kept but the text field never took it: the mark where the words go, and no keyboard); asked for again
            // if the keyboard has not come by then.
            if backFirst {
                let first = writeFirst ?? .words
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { if back, focus == nil { write(first) } }
                #if os(iOS)
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { if back, focus == first, !keyboardUp { write(first) } }
                #endif
            }
        }
        #if os(iOS)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in keyboardUp = true; keyboardShows += 1 }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in keyboardUp = false }
        // (12-18: where its top edge will be, as it comes or changes its height; gone, none: cardWidth. Only a keyboard
        // along the display's foot, as wide as the display: a floating one, as an iPad's small number pad over the card,
        // leaves the room as it is.)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
            guard let end = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue, end.height > 0, end.width >= 360 else { return }
            keyboardTop = Double(end.minY)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardTop = nil }
        #endif
        #if DEBUG && os(iOS)
        // 11-23: on the phone the keyboard does not come for a postcard opened from the lid: what the focus, the text
        // fields and the keyboard do, into the trace and the log (nothing of what is written).
        .onChange(of: focus) { _, now in keyboardTrace("focus is now " + (now == nil ? "nil" : String(describing: now!))) }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { note in
            let frame = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue ?? .zero
            keyboardTrace("the keyboard will show at \(Int(frame.minX)),\(Int(frame.minY)) \(Int(frame.width))x\(Int(frame.height))")
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in keyboardTrace("the keyboard did show") }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in keyboardTrace("the keyboard did hide") }
        .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { _ in keyboardTrace("a text field began editing") }
        .onReceive(NotificationCenter.default.publisher(for: UITextView.textDidBeginEditingNotification)) { _ in keyboardTrace("a text view began editing") }
        .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidEndEditingNotification)) { _ in keyboardTrace("a text field ended editing") }
        .onReceive(NotificationCenter.default.publisher(for: UITextView.textDidEndEditingNotification)) { _ in keyboardTrace("a text view ended editing") }
        #endif
        .navigationTitle(back ? Text("明信片背面") : Text("明信片正面"))
        .toolbar {
            // Round 33: its top left keeps what is written whichever way it was opened (it gave it up when the
            // postcard was opened by itself): back to the tin, named as the tin's page is; opened by itself there
            // is only 完成. Giving up what was written is 不要这次写的, under its back.
            ToolbarItem(placement: .cancellationAction) {
                if let toTin {
                    Button { if let still = leave(keeping: true) { toTin(still) } } label: { Label("明信片", systemImage: "chevron.backward").labelStyle(.titleAndIcon) }
                        .accessibilityIdentifier("pencil-bigcard-tin")
                }
            }
            ToolbarItem(placement: .confirmationAction) { Button("完成") { if let still = leave(keeping: true) { done(still) } }.accessibilityIdentifier("pencil-card-done") }
        }
        // (12-18: 放弃本次修改, was 不要这次写的: every change since the card was opened goes, not the last word typed)
        .alert(Text("放弃本次修改？"), isPresented: $askingRevert) {
            Button("放弃修改", role: .destructive) { revert() }
            Button("继续写", role: .cancel) { }
        } message: {
            Text("写的字和邮编都回到这次打开时的样子。")
        }
        .overlay {
            if choosingStamp, let piece = store.piece(id) {
                PencilPhotoSwap(piece: piece, target: .stamp) { withAnimation(.easeOut(duration: 0.15)) { choosingStamp = false } }
            }
        }
        .sheet(isPresented: $choosingPhoto) {
            PencilPhotoSheet(forCard: true) { data in
                choosingPhoto = false
                if store.setCardFront(id, picture: data) {
                    ConsoleSounds.shared.play(.click)
                    said = nil
                } else {
                    said = String(localized: "这张照片读不出来")
                }
            }
        }
        .alert(Text("扔掉这张明信片？"), isPresented: $discarding) {
            Button("扔掉", role: .destructive) {
                closing = true
                store.discard(id)
                ConsoleSounds.shared.play(.back)
                if let toTin { toTin(false) } else { done(false) }
            }
            Button("留着", role: .cancel) { }
        }
    }

    private struct Hint: ViewModifier {
        func body(content: Content) -> some View {
            content.font(.system(size: 12.5, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.92))
                .multilineTextAlignment(.center).padding(.horizontal, 18)
        }
    }

    /// Leaving it: what is typed is written on its back (`keeping`), or left as it was; one made just now with
    /// nothing on it, or given up, is thrown away. True: the postcard is still there. (12-18) Nil: not left — what
    /// was typed could not be written down (PencilDrafts.finish): the sheet stays up with the words and the
    /// postcode, and their draft, and says why. (The draft went first before, and the write's failure was only
    /// logged.) Nothing typed since it came out, it is left as before.
    private func leave(keeping: Bool) -> Bool? {
        focus = nil
        if keeping, let failure = PencilDrafts.shared.finish(.card(id), write: { store.write(card: id, words: words, postcode: postcode) }), dirty {
            said = failure
            return nil
        }
        closing = true
        PencilDrafts.shared.drop(.card(id))
        if madeHere, !keeping || store.piece(id)?.isBlankCard == true {
            store.discard(id)
            return false
        }
        if keeping { ConsoleSounds.shared.play(.click) }
        return store.piece(id) != nil
    }
    /// 不要这次写的: its back as it was when it came out.
    private func revert() {
        focus = nil
        words = keptWords
        postcode = keptPostcode
        PencilDrafts.shared.drop(.card(id))
        ConsoleSounds.shared.play(.back)
    }

    /// A touch on the card, at a point of it (its middle at 0, 0, in a lid's points): on its back the postcode's
    /// row, the lines or the stamp (PencilCard.part); anywhere else the keyboard put away, or the card turned over.
    private func touched(_ point: CGPoint, stampTouched: () -> Void) {
        switch back ? PencilCard.part(at: point) : .none {
        case .postcode: write(.postcode)
        case .lines: write(.words)
        case .stamp: stampTouched()
        case .none: if focus != nil { focus = nil } else { flip() }
        }
    }

    /// The keyboard asked for, at `field`. A focus that is already there but has no keyboard (the text field never
    /// took it) does not change by being asked for again: it is let go of first and asked for on the next turn.
    private func write(_ field: Field) {
        #if DEBUG && os(iOS)
        keyboardTrace("asked for \(field)")
        #endif
        #if os(iOS)
        if focus == field, !keyboardUp {
            focus = nil
            DispatchQueue.main.async { focus = field }
            return
        }
        #endif
        focus = field
    }
    #if DEBUG && os(iOS)
    /// One line about the keyboard: the focus, whether the keyboard is up, a hardware keyboard joined to the phone,
    /// the key window's screen and its scene's state.
    private func keyboardTrace(_ what: String) {
        let scenes: [UIWindowScene] = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows: [UIWindow] = scenes.flatMap { $0.windows }
        let key: UIWindow? = windows.first { $0.isKeyWindow }
        var keyText = "none"
        if let key, let scene = key.windowScene {
            keyText = "\(Int(scene.screen.bounds.width))x\(Int(scene.screen.bounds.height)) state \(scene.activationState.rawValue)"
        }
        let focusText: String = focus == nil ? "nil" : String(describing: focus!)
        let upText = keyboardUp ? "up" : "down"
        let hardText = GCKeyboard.coalesced == nil ? "none" : "joined"
        let line = "[keyboard] \(what) · focus \(focusText) · on-screen keyboard \(upText) · hardware keyboard \(hardText) · key window \(keyText) · windows \(windows.count)"
        NSLog("%@", line)
        OrientationTrace.shared.event(line)
    }
    #endif

    private func flip() {
        guard !turning else { return }
        focus = nil
        withAnimation(.easeIn(duration: 0.11)) { turning = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
            back.toggle()
            withAnimation(.easeOut(duration: 0.14)) { turning = false }
        }
        ConsoleSounds.shared.play(.cardFlip)
        ConsoleHaptics.shared.play(.smallButton, .press)
    }

    /// The mark where the next that is typed goes: a thin bar, coming and going.
    private func caret(height: Double, k: Double) -> some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            Rectangle().fill(Self.tealDeep)
                .frame(width: max(1.5, 0.45 * k), height: height)
                .opacity(Int(context.date.timeIntervalSinceReferenceDate * 2) % 2 == 0 ? 1 : 0.12)
        }
        .frame(width: max(1.5, 0.45 * k), height: height)
        .accessibilityHidden(true)
    }

    private func card(_ piece: PencilPiece, width: Double, stampTouched: @escaping () -> Void) -> some View {
        let art = piece.art, k = width / art.size.width
        let first = PencilCard.box(0), last = PencilCard.box(PencilCard.boxes - 1)
        let top = PencilCard.lineYs[0] - 10, bottom = PencilCard.lineYs[PencilCard.lineYs.count - 1] + 3
        let blank = piece.isMadeCard && piece.ownFront != true
        let boxesSize = CGSize(width: (last.x - first.x + PencilCard.boxSide + 4) * k, height: (PencilCard.boxSide + 6) * k)
        let boxesAt = CGSize(width: (first.x + last.x) / 2 * k, height: first.y * k)
        let linesSize = CGSize(width: (PencilCard.lineLength + 6) * k, height: (bottom - top) * k)
        let linesAt = CGSize(width: (PencilCard.lineStart + PencilCard.lineLength / 2) * k, height: (top + bottom) / 2 * k)
        // where the next digit goes, and the next word: the line the words have come to, and what is on it
        let digits = PencilCard.digits(postcode).count
        let written = PencilCard.held(words), lines = PencilCard.lines(of: written)
        let endsLine = written.last?.isNewline == true
        let reached = endsLine ? lines.count : max(0, lines.count - 1)
        let line = min(PencilCard.lineYs.count - 1, reached)
        let onLine = line < lines.count ? lines[line] : ""
        return ZStack {
            PencilPieceView(piece: piece, u: 1, scale: k, layer: .shadow, magnets: false).offset(x: art.shadow.width * k, y: art.shadow.height * k)
                .accessibilityHidden(true)
            PencilPieceView(piece: piece, u: 1, scale: k, layer: .face, magnets: false)
                .accessibilityHidden(true)
            #if os(iOS)
            // (its own picture while a finger drags or pinches it: drawn from the picture as it was given)
            if !back, piece.ownFront == true, moving != .zero || pinching != 1, let source = store.cardSource(piece.id) {
                livePicture(source, piece: piece, k: k)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            #endif
            // (anywhere a touch has nothing of its own: the keyboard put away, or the card turned over; 11-22: on a
            // front with a picture of one's own, a drag or a pinch places the picture)
            Color.clear.contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { value in
                    // (the point on the card: its middle at 0, 0, in a lid's points)
                    let w = Double(art.size.width) * k, h = Double(art.size.height) * k
                    let at = CGPoint(x: (Double(value.location.x) - w / 2) / k, y: (Double(value.location.y) - h / 2) / k)
                    touched(at, stampTouched: stampTouched)
                })
                #if os(iOS)
                .gesture(placing(piece, k: k), including: !back && piece.ownFront == true ? .all : .subviews)
                #endif
                .accessibilityElement()
                .accessibilityLabel(back ? Text("明信片背面") : Text("明信片正面"))
                .accessibilityValue(Text(verbatim: back ? [piece.postcode ?? "", piece.words ?? ""].filter { !$0.isEmpty }.joined(separator: "，") : piece.cardName))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction(named: back ? Text("翻到正面") : Text("翻到背面")) { flip() }
                #if os(iOS)
                .modifier(PencilPlaceActions(on: !back && piece.ownFront == true) { dx, dy, closer in
                    let window = PencilCard.frontWindow
                    place(piece.id, moved: CGSize(width: dx * window.width * k * 0.12, height: dy * window.height * k * 0.12), pinched: closer, k: k)
                })
                #endif
                .accessibilityIdentifier(back ? "pencil-card-back" : "pencil-card-front")
            #if DEBUG
            // (for the UI tests: where its own picture sits)
            if !back, piece.ownFront == true {
                Color.clear.frame(width: 1, height: 1)
                    .accessibilityElement()
                    .accessibilityIdentifier("pencil-card-place")
                    .accessibilityValue(Text(verbatim: (piece.frontPlace ?? PencilCardPlace.middle).map { String(format: "%.2f", $0) }.joined(separator: " ")))
                    .allowsHitTesting(false)
            }
            #endif
            if back {
                // being written on: the mark where the next goes (the paper itself stays as it is everywhere)
                if focus == .postcode {
                    caret(height: 6.2 * k, k: k)
                        .offset(x: (digits < PencilCard.boxes ? PencilCard.box(digits).x : last.x + 2.7) * k, y: first.y * k)
                }
                if focus == .words {
                    HStack(alignment: .bottom, spacing: 0.6 * k) {
                        Text(verbatim: onLine).font(hand.font(.notes, size: PencilCard.wordSize * k)).lineLimit(1).hidden()
                        caret(height: 7.4 * k, k: k)
                    }
                    .frame(width: PencilCard.lineLength * k, height: 10 * k, alignment: .bottomLeading)
                    .offset(x: (PencilCard.lineStart + PencilCard.lineLength / 2) * k, y: (PencilCard.lineYs[line] - 5.4) * k)
                    .allowsHitTesting(false)
                }
                // what is typed goes into these two; nothing of them is seen (the card shows it), and no touch
                // reaches them (the card's own touch takes it, so the typing always goes on at the end)
                TextField("", text: $postcode)
                    #if os(iOS)
                    .keyboardType(.numberPad)
                    #endif
                    .textFieldStyle(.plain)
                    .foregroundStyle(.clear)
                    .tint(.clear)
                    .focused($focus, equals: .postcode)
                    .frame(width: boxesSize.width, height: boxesSize.height)
                    .offset(boxesAt)
                    .allowsHitTesting(false)
                    .accessibilityLabel(Text("邮编"))
                    .accessibilityIdentifier("pencil-card-postcode")
                TextField("", text: $words, axis: .vertical)
                    .lineLimit(1...3)
                    .autocorrectionDisabled()
                    .textFieldStyle(.plain)
                    .foregroundStyle(.clear)
                    .tint(.clear)
                    .focused($focus, equals: .words)
                    .frame(width: linesSize.width, height: linesSize.height)
                    .offset(linesAt)
                    .allowsHitTesting(false)
                    .accessibilityLabel(Text("横线上"))
                    .accessibilityIdentifier("pencil-card-words")
            } else if blank {
                Button { choosingPhoto = true } label: {
                    Label("添加照片", systemImage: "plus")
                        .font(.system(size: max(15, 6.4 * k), weight: .heavy, design: .rounded)).foregroundStyle(.white)
                        .padding(.horizontal, max(16, 7 * k)).frame(minHeight: max(44, 15 * k))
                        .background(Capsule().fill(Color(red: 0.25, green: 0.52, blue: 0.48)))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("pencil-bigcard-add")
            }
        }
        .frame(width: art.size.width * k, height: art.size.height * k)
        .scaleEffect(x: turning ? 0.04 : 1, y: 1)
        // (a drag down on the picture moves the picture, not the sheet; round 33: with something written on its
        // back, a swipe down does not take it away either)
        .interactiveDismissDisabled(dirty || (!back && piece.ownFront == true))
    }

    #if os(iOS)
    /// 11-22: a drag or a pinch on the front places its own picture; when the finger lifts the window's part is
    /// cut again (PencilBoxStore.placeCardFront). Each counts for itself, so a drag and a pinch at once both hold.
    private func placing(_ piece: PencilPiece, k: Double) -> some Gesture {
        SimultaneousGesture(
            DragGesture(minimumDistance: 6)
                .updating($moving) { value, state, _ in state = value.translation }
                .onEnded { value in place(piece.id, moved: value.translation, pinched: 1, k: k) },
            MagnifyGesture()
                .updating($pinching) { value, state, _ in state = Double(value.magnification) }
                .onEnded { value in place(piece.id, moved: .zero, pinched: Double(value.magnification), k: k) }
        )
    }
    private func place(_ id: UUID, moved: CGSize, pinched: Double, k: Double) {
        guard let card = store.piece(id), let source = store.cardSource(id) else { return }
        let window = PencilCard.frontWindow
        let place = PencilCardPlace.moved(card.frontPlace, size: source.size, window: CGSize(width: window.width * k, height: window.height * k),
                                          moved: moved, pinched: pinched)
        store.placeCardFront(id, place: place)
    }
    /// The picture as it sits while it is dragged or pinched, in the front's window.
    private func livePicture(_ source: UIImage, piece: PencilPiece, k: Double) -> some View {
        let window = PencilCard.frontWindow
        let size = CGSize(width: window.width * k, height: window.height * k)
        let place = PencilCardPlace.moved(piece.frontPlace, size: source.size, window: size, moved: moving, pinched: pinching)
        let part = PencilCardPlace.part(of: source.size, place: place)
        let s = size.width / max(1, part.width)
        return Image(uiImage: source).resizable()
            .frame(width: source.size.width * s, height: source.size.height * s)
            .offset(x: (source.size.width / 2 - part.midX) * s, y: (source.size.height / 2 - part.midY) * s)
            .frame(width: size.width, height: size.height)
            .clipped()
            .overlay(Rectangle().strokeBorder(PencilCardBack.line, lineWidth: max(0.5, 0.45 * k)))
            .offset(x: window.midX * k, y: window.midY * k)
    }
    #endif

    /// Under its picture side: what can be done with it.
    private func actions(_ piece: PencilPiece) -> some View {
        let blank = piece.isMadeCard && piece.ownFront != true
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                if !blank {
                    chip("换照片", symbol: "photo.on.rectangle.angled", name: "pencil-bigcard-photo") { choosingPhoto = true }
                }
                if piece.ownFront == true, !piece.isMadeCard {
                    chip("换回原来的风景", symbol: "arrow.uturn.backward", name: "pencil-bigcard-scenery") { store.clearCardFront(id); ConsoleSounds.shared.play(.click) }
                }
                chip("翻到背面", symbol: "arrow.left.arrow.right", name: "pencil-bigcard-turn") { flip() }
            }
            HStack(spacing: 10) {
                if onLid {
                    chip(Text(verbatim: box.bringBack), symbol: "tray.and.arrow.down", name: "pencil-bigcard-lid") { store.takeOff(id); ConsoleSounds.shared.play(.back) }
                } else {
                    chip(Text(verbatim: box.stickAction), symbol: "pin", name: "pencil-bigcard-lid") { store.stick(id); ConsoleSounds.shared.play(.magnet) }
                }
                if piece.isMadeCard {
                    chip("扔掉", symbol: "trash", name: "pencil-bigcard-discard") { discarding = true }
                }
            }
        }
        .padding(.horizontal, 14)
    }
    private func chip(_ title: LocalizedStringKey, symbol: String, name: String, action: @escaping () -> Void) -> some View {
        chip(Text(title), symbol: symbol, name: name, action: action)
    }
    /// (its words given as they are to be shown: the box's own, BoxKind)
    private func chip(_ title: Text, symbol: String, name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label { title } icon: { Image(systemName: symbol).accessibilityHidden(true) }
                .font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(Self.ink)
                .padding(.horizontal, 14).frame(minHeight: 42)
                .background(Capsule().fill(Self.paper))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(name)
    }

    private var stamps: some View {
        let piece = store.piece(id)
        let current: FrameScene? = piece?.ownStamp == true ? nil : (piece?.stampScene ?? piece?.scene)
        return VStack(alignment: .leading, spacing: 8) {
            Text("邮票").font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(.white)
            HStack(spacing: 10) {
                ForEach(FrameScene.allCases) { scene in
                    Button {
                        store.setStamp(id, scene: scene)
                        ConsoleSounds.shared.play(.click)
                    } label: {
                        // (12-18) The postcard's picture in it is drawn well past the stamp (only its drawing is cut):
                        // it takes no touches, or the stamp to its left would lose a third of its own to it.
                        PencilStampPicture(id: id, own: false, scene: scene, k: 1.9, revision: store.revision)
                            .allowsHitTesting(false)
                            .padding(4)
                            .background(Self.paper)
                            .overlay(alignment: .bottomTrailing) { if current == scene { chosenMark } }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: scene.title))
                    .accessibilityAddTraits(current == scene ? .isSelected : [])
                    .accessibilityIdentifier("pencil-card-stamp-\(scene.rawValue)")
                }
                Button { focus = nil; withAnimation(.easeOut(duration: 0.15)) { choosingStamp = true } } label: {
                    VStack(spacing: 3) {
                        Image(systemName: "photo.on.rectangle").font(.system(size: 17, weight: .semibold)).accessibilityHidden(true)
                        Text("自己的照片").font(.system(size: 10.5, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(Self.ink)
                    .frame(width: PencilCard.stampPicture.width * 1.9 + 22, height: PencilCard.stampPicture.height * 1.9 + 8)
                    .background(Self.paper)
                    .overlay(alignment: .bottomTrailing) { if piece?.ownStamp == true { chosenMark } }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("pencil-card-stamp-own")
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 8)
        .frame(maxWidth: 480, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(stampsLit ? 0.22 : 0)).padding(.horizontal, 8))
    }
    /// The stamp that is on the card now: a small tick at its corner.
    private var chosenMark: some View {
        Image(systemName: "checkmark.circle.fill")
            .font(.system(size: 15, weight: .bold))
            .foregroundStyle(.white, Self.tealDeep)
            .offset(x: 5, y: 5)
            .accessibilityHidden(true)
    }
}

// MARK: - 写便条

/// A note written with a finger or Apple Pencil, or typed in the
/// handwriting typeface; squared paper once the tin has it.
struct PencilNoteEditor: View {
    var id: UUID?
    /// 11-15: opened on the cover (no Apple Pencil there): typing at once.
    var typingFirst = false
    var done: () -> Void
    /// The box the note is written in: a new note given up is said not to go onto the lid in that box's words.
    @Environment(\.boxKind) private var box
    @ObservedObject private var store = PencilBoxStore.shared
    @ObservedObject private var hand = PencilHandFont.shared
    @State private var text = ""
    @State private var grid = false
    @State private var tool: Tool = .pencil
    @State private var typing = false
    @State private var face: PencilHand = .notes
    @FocusState private var typingFocus: Bool
    #if os(iOS)
    /// The keyboard on the screen (its own notes say).
    @State private var keyboardUp = false
    #endif
    /// Where the keyboard's top edge is in the window, while it is up or
    /// coming up: the page makes room above it when the tools would be
    /// under it (the Duo's cover, typing).
    @State private var keyboardTop: Double? = nil
    #if os(iOS)
    @State private var drawing = PKDrawing()
    /// 撤销's steps: what the note was before each (round 33: the words too, a burst of typing one step).
    @State private var history: [NoteStep] = []
    /// When the words last changed, and the words 撤销 is putting back (not a step of their own).
    @State private var lastTyped = Date.distantPast
    @State private var restoringText: String?
    #endif
    @State private var loaded = false
    /// The writing square's side, fixed when the note opens (a note written
    /// at another size is scaled to it).
    @State private var side = 300.0
    /// Round 33: something changed here (a line, the words, the paper, the handwriting), or it opened on what was
    /// written before its sheet went (PencilDrafts): 取消 asks first, a swipe down leaves it, and what is written
    /// is kept as a draft as it goes.
    @State private var dirty = false
    /// Opened on a draft (said for a moment at the top).
    @State private var resumed = false
    @State private var resumedShown = false
    @State private var askingCancel = false
    /// 完成 or 取消 chosen: nothing more is kept as a draft.
    @State private var closing = false
    /// (12-18) Why 完成 could not write the note down, said at the top for a moment (the sheet stays up with it).
    @State private var said: String?
    enum Tool { case pencil, red, eraser }
    #if os(iOS)
    struct NoteStep { var drawing: PKDrawing; var text: String }
    #endif
    private static let ink = Color(red: 0.22, green: 0.22, blue: 0.28)

    init(id: UUID?, typingFirst: Bool = false, done: @escaping () -> Void) {
        self.id = id
        self.done = done
        let draft = PencilDrafts.shared.draft(.note(id))
        // (a draft that was being typed opens typing, as the cover's does)
        self.typingFirst = typingFirst || draft?.typing == true
        // A note being written on again starts as it was: its words, its
        // paper, its lines at the size they were written (the canvas has
        // them from the first moment). Round 33: what was being written on it
        // when its sheet went, if anything was (PencilDrafts).
        if let kept = draft?.note {
            _text = State(initialValue: kept.text)
            _grid = State(initialValue: kept.grid)
            _side = State(initialValue: kept.width)
            _face = State(initialValue: kept.hand ?? .notes)
            #if os(iOS)
            if !kept.drawing.isEmpty, let saved = try? PKDrawing(data: kept.drawing) { _drawing = State(initialValue: saved) }
            #endif
            _dirty = State(initialValue: true)
            _resumed = State(initialValue: true)
        } else if let id, let note = PencilBoxStore.shared.note(id) {
            _text = State(initialValue: note.text)
            _grid = State(initialValue: note.grid)
            _side = State(initialValue: note.width)
            _face = State(initialValue: note.hand ?? .notes)
            #if os(iOS)
            if !note.drawing.isEmpty, let saved = try? PKDrawing(data: note.drawing) { _drawing = State(initialValue: saved) }
            #endif
        } else {
            _grid = State(initialValue: PencilBoxStore.shared.squaredPaper)
        }
    }

    /// The writing square for a sheet of this size: as wide as fits beside
    /// the paper's edges, at most 300 points.
    static func side(for size: CGSize) -> Double {
        let art = PencilArt.notePlain, area = PencilArt.noteArea
        let byWidth = (size.width - 36) * area.width / art.size.width
        let byHeight = (size.height - 150) * area.height / art.size.height
        return max(150, min(300, byWidth, byHeight))
    }

    var body: some View {
        keepingDraft(editorStack)
    }

    private var editorStack: some View {
        NavigationStack {
            GeometryReader { proxy in
                let fit = Self.side(for: proxy.size)
                let sized = loaded || id != nil || resumed
                let shown = sized ? min(side, fit) : fit
                let room = Self.room(paperHeight: paperHeight(side: shown), top: proxy.frame(in: .global).minY, keyboardTop: typing ? keyboardTop : nil)
                VStack(spacing: room.spacing) {
                    paper(side: shown)
                        .scaleEffect(room.scale, anchor: .top)
                        .frame(height: paperHeight(side: shown) * room.scale, alignment: .top)
                    tools(width: proxy.size.width)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, room.top)
                .overlay(alignment: .top) { resumedNotice }
                .animation(.easeOut(duration: 0.25), value: room.scale)
                .onAppear { load(side: fit) }
                #if os(iOS)
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in keyboardUp = true }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in keyboardUp = false }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { note in
                    guard let end = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue, end.height > 0 else { return }
                    keyboardTop = Double(end.minY)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardTop = nil }
                #endif
            }
            .background(PencilSheetGround())
            .navigationTitle(id == nil ? Text("写一张便条") : Text("写字"))
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { cancel() } }
                ToolbarItem(placement: .confirmationAction) { Button("完成") { finish() }.accessibilityIdentifier("pencil-note-done") }
            }
            // Round 33: with something written, a swipe down does not take it away; 取消 asks.
            .interactiveDismissDisabled(dirty)
            // (12-15: an alert, as the timetable's: both answers drawn.)
            .alert(Text("不保存这张便条？"), isPresented: $askingCancel) {
                Button("不保存", role: .destructive) { giveUp() }
                Button("接着写", role: .cancel) { }
            } message: {
                Text(verbatim: id == nil ? box.noteNotKept : String(localized: "这次的改动不会留下，便条还是原来的样子。"))
            }
        }
    }

    /// Round 33: what is written kept as a draft as it changes (PencilDrafts); the sheet showing it said to the
    /// drafts while it is up, so the box does not open it a second time.
    private func keepingDraft<Content: View>(_ content: Content) -> some View {
        let target = PencilDrafts.Target.note(id)
        #if os(iOS)
        let drawn = content.onChange(of: drawing) { _, _ in keepDraft() }
        #else
        let drawn = content
        #endif
        return drawn
            .onChange(of: text) { old, _ in typed(from: old) }
            .onChange(of: grid) { _, _ in changed() }
            .onChange(of: face) { _, _ in changed() }
            .onChange(of: typing) { _, _ in keepDraft() }
            .onAppear { PencilDrafts.shared.show(target) }
            .onDisappear { PencilDrafts.shared.hide(target) }
    }

    /// Opened on a draft: a word at the top for a moment.
    @ViewBuilder private var resumedNotice: some View {
        if let said {
            Text(verbatim: said)
                .font(.system(size: 12.5, weight: .bold, design: .rounded)).foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12).padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.55)))
                .padding(.horizontal, 16).padding(.top, 2)
                .transition(.opacity)
                .allowsHitTesting(false)
        } else if resumedShown {
            Text("接着刚才没写完的写")
                .font(.system(size: 12.5, weight: .bold, design: .rounded)).foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 4)
                .background(Capsule().fill(Color.black.opacity(0.45)))
                .padding(.top, 2)
                .transition(.opacity)
                .allowsHitTesting(false)
                .accessibilityIdentifier("pencil-note-resumed")
        }
    }

    /// Something changed by hand (the paper, the handwriting).
    private func changed() {
        dirty = true
        keepDraft()
    }
    /// The words changed: typed, or put back by 撤销 (a burst of typing is one of 撤销's steps).
    private func typed(from old: String) {
        dirty = true
        #if os(iOS)
        if let restoring = restoringText, restoring == text {
            restoringText = nil
        } else {
            let now = Date()
            if now.timeIntervalSince(lastTyped) > 1.0 { addStep(NoteStep(drawing: drawing, text: old)) }
            lastTyped = now
        }
        #endif
        keepDraft()
    }
    #if os(iOS)
    private func addStep(_ step: NoteStep) {
        history.append(step)
        if history.count > 40 { history.removeFirst() }
    }
    /// 撤销: the last step back, a line or the words.
    private func undo() {
        guard let last = history.popLast() else { return }
        if last.text != text { restoringText = last.text; text = last.text }
        drawing = last.drawing
        lastTyped = .distantPast
        dirty = true
    }
    #endif
    /// What is written now, as a note.
    private var written: PencilNote {
        #if os(iOS)
        let data = drawing.strokes.isEmpty ? Data() : drawing.dataRepresentation()
        #else
        let data = Data()
        #endif
        return PencilNote(drawing: data, width: side, height: side, text: text, grid: grid, hand: face)
    }
    /// Kept as a draft (a new note with nothing on it: none).
    private func keepDraft() {
        guard dirty, !closing else { return }
        let note = written
        if id == nil, note.isBlank {
            PencilDrafts.shared.drop(.note(nil))
        } else {
            PencilDrafts.shared.keep(.note(id), PencilDrafts.Draft(note: note, typing: typing))
        }
    }
    /// 取消: straight away with nothing written; asked first otherwise.
    private func cancel() {
        guard dirty else { closing = true; done(); return }
        askingCancel = true
    }
    /// 不保存: what was written goes, the draft too.
    private func giveUp() {
        closing = true
        PencilDrafts.shared.drop(.note(id))
        NSLog("[pencil] a note given up (取消)")
        done()
    }

    /// The sheet of paper's height for a writing square this size.
    private func paperHeight(side: Double) -> Double {
        let art = grid ? PencilArt.noteGrid : PencilArt.notePlain
        return art.size.height * side / PencilArt.noteArea.width
    }

    /// The page's gaps and the paper's scale with the keyboard's top edge at
    /// `keyboardTop` (window points; nil, no keyboard in the way), the page
    /// starting at `top`: as they are when the tools stand clear of it;
    /// otherwise the gap over the paper first, then the one under it, then
    /// the paper itself (drawn smaller, never under about half) give way,
    /// until the tools stand 8 points over the keyboard.
    static func room(paperHeight: Double, top: Double, keyboardTop: Double?) -> (top: Double, spacing: Double, scale: Double) {
        let toolsHeight = 46.0
        guard let keyboardTop else { return (26, 16, 1) }
        var over = top + 26 + paperHeight + 16 + toolsHeight - (keyboardTop - 8)
        guard over > 0 else { return (26, 16, 1) }
        let topGap = max(4, 26 - over); over -= 26 - topGap
        let gap = max(6, 16 - over); over -= 16 - gap
        let scale = over > 0 ? max(0.55, (paperHeight - over) / max(1, paperHeight)) : 1
        return (topGap, gap, scale)
    }

    private func paper(side: Double) -> some View {
        let art = grid ? PencilArt.noteGrid : PencilArt.notePlain
        let area = PencilArt.noteArea
        let k = side / area.width
        return ZStack {
            PencilImages.image(art.file).resizable().frame(width: art.size.width * k, height: art.size.height * k)
            ZStack(alignment: .topLeading) {
                #if os(iOS)
                // While typing, the lines drawn stay where they are, under the words.
                if typing, !drawing.strokes.isEmpty {
                    Image(uiImage: drawing.image(from: CGRect(x: 0, y: 0, width: side, height: side), scale: 2))
                        .resizable().frame(width: side, height: side)
                        .allowsHitTesting(false)
                }
                #endif
                if typing {
                    TextField("", text: $text, prompt: Text("打字写在这里"), axis: .vertical)
                        .font(hand.font(face, size: 9.5 * k))
                        .lineSpacing(1.5 * k)
                        .foregroundStyle(Self.ink)
                        .lineLimit(1...6)
                        .focused($typingFocus)
                        .padding(.horizontal, 3 * k).padding(.top, 2 * k)
                        .accessibilityIdentifier("pencil-note-text")
                } else if !text.isEmpty {
                    // Drawing: the words under the lines, as the lid shows them.
                    Text(verbatim: text)
                        .font(hand.font(face, size: 9.5 * k))
                        .lineSpacing(1.5 * k)
                        .foregroundStyle(Self.ink)
                        .padding(.horizontal, 3 * k).padding(.top, 2 * k)
                        .frame(width: side, alignment: .topLeading)
                        .allowsHitTesting(false)
                        .accessibilityIdentifier("pencil-note-words")
                }
                #if os(iOS)
                if !typing {
                    PencilCanvas(drawing: $drawing, tool: tool) { before in addStep(NoteStep(drawing: before, text: text)); dirty = true }
                        .accessibilityValue(drawing.strokes.isEmpty ? Text("空白") : Text("写过"))
                        .accessibilityIdentifier("pencil-note-canvas")
                }
                #endif
            }
            .frame(width: side, height: side, alignment: .topLeading)
            .offset(x: area.midX * k, y: area.midY * k)
            PencilImages.image((PencilMagnet.red).art.file).resizable()
                .frame(width: PencilArt.magnetRed.size.width * k * 0.8, height: PencilArt.magnetRed.size.height * k * 0.8)
                .offset(x: PencilArt.noteMagnet.x * k, y: PencilArt.noteMagnet.y * k)
                .allowsHitTesting(false)
        }
        .frame(width: art.size.width * k, height: art.size.height * k)
    }

    /// The tools under the paper. Round 33: 撤销 keeps its place while typing (it takes back the words too), and
    /// the handwriting has a place of its own beside it; the gaps narrow on a narrow display, the keys stay 46.
    private func tools(width: Double) -> some View {
        let count = 6 + (store.squaredPaper ? 1 : 0)
        let spacing = min(10, max(3, (width - 16 - 46 * Double(count)) / Double(count - 1)))
        return HStack(spacing: spacing) {
            toolButton("铅笔", "pencil", on: !typing && tool == .pencil) { draw(.pencil) }
            toolButton("红笔", "pencil.tip", on: !typing && tool == .red) { draw(.red) }
            toolButton("橡皮", "eraser", on: !typing && tool == .eraser) { draw(.eraser) }
            toolButton("打字", "keyboard", on: typing) {
                if typing { typingFocus = false; typing = false; return }
                typing = true
                hand.ensure(face)
                DispatchQueue.main.async { typingFocus = true }
            }
            #if os(iOS)
            toolButton("撤销", "arrow.uturn.backward", on: false) { undo() }
            #endif
            faceButton
            if store.squaredPaper { toolButton(grid ? LocalizedStringKey("格子纸") : LocalizedStringKey("横线纸"), "square.grid.3x3", on: grid) { grid.toggle() } }
        }
        .font(.subheadline.weight(.semibold))
    }

    /// Which handwriting the words are in: 手札体, 翩翩体, 娃娃体 in turn,
    /// the button showing a character in the one chosen.
    private var faceButton: some View {
        Button {
            face = face.next
            hand.ensure(face)
        } label: {
            VStack(spacing: 3) {
                Text(verbatim: "字").font(hand.font(face, size: 19)).frame(height: 21).accessibilityHidden(true)
                Text(verbatim: face.title).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(minWidth: 46, minHeight: 46)
            .foregroundStyle(Color(red: 0.23, green: 0.17, blue: 0.14))
            .background(Color(red: 0.97, green: 0.94, blue: 0.87), in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("字体"))
        .accessibilityValue(Text(verbatim: face.title))
        .accessibilityHint(Text("点一下换下一种字体"))
        .accessibilityIdentifier("pencil-note-face")
    }

    private func draw(_ chosen: Tool) {
        typingFocus = false
        typing = false
        tool = chosen
    }

    private func toolButton(_ title: LocalizedStringKey, _ symbol: String, on: Bool, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 17, weight: .semibold)).accessibilityHidden(true)
                Text(title).font(.caption2.weight(.semibold))
            }
            .frame(minWidth: 46, minHeight: 46)
            .foregroundStyle(on ? Color.white : Color(red: 0.23, green: 0.17, blue: 0.14))
            .background(on ? Color(red: 0.72, green: 0.27, blue: 0.18) : Color(red: 0.97, green: 0.94, blue: 0.87), in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
        .accessibilityIdentifier("pencil-note-\(symbol)")
    }

    private func load(side fit: Double) {
        guard !loaded else { return }
        if resumed {
            withAnimation(.easeOut(duration: 0.2)) { resumedShown = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { withAnimation(.easeOut(duration: 0.4)) { resumedShown = false } }
            NSLog("[pencil] a note opened again on its draft")
        }
        // (a new note's draft has its lines at the size they were drawn: scaled as a note's are)
        if id == nil && !resumed {
            side = fit
        } else if side > fit + 0.5 {
            // Written on a bigger square than fits here: the lines scaled down to it.
            #if os(iOS)
            let k = fit / max(1, side)
            drawing = drawing.transformed(using: CGAffineTransform(scaleX: k, y: k))
            #endif
            side = fit
        }
        loaded = true
        if !text.isEmpty { hand.ensure(face) }
        if typingFirst {
            typing = true
            hand.ensure(face)
            // (as the postcard's: asked for once the sheet has come up, and again if no keyboard came)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { if typing { typingFocus = true } }
            #if os(iOS)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                guard typing, !keyboardUp else { return }
                typingFocus = false
                DispatchQueue.main.async { typingFocus = true }
            }
            #endif
        }
    }

    private func finish() {
        // The keyboard lets go first, so that words still being put together
        // (pinyin not yet chosen) are kept as they stand.
        typingFocus = false
        #if os(iOS)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
        DispatchQueue.main.async { save() }
    }

    private func save() {
        #if os(iOS)
        let data = drawing.strokes.isEmpty ? Data() : drawing.dataRepresentation()
        #else
        let data = Data()
        #endif
        let note = PencilNote(drawing: data, width: side, height: side, text: text, grid: grid, hand: face)
        // 12-18: the draft goes only once the note is written into the box (PencilDrafts.finish; a new one goes onto
        // the lid only then: keepNewNote). Not written down, with something written here, the sheet stays up with it
        // and says why, for a moment. (Before, the draft went anyway: the note's file was written with `try?`.)
        let failure = PencilDrafts.shared.finish(.note(id)) {
            if let id { return store.update(id, note: note) }
            return note.isBlank ? nil : store.keepNewNote(note)
        }
        if let failure, dirty {
            withAnimation(.easeOut(duration: 0.2)) { said = failure }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { if said == failure { withAnimation(.easeOut(duration: 0.4)) { said = nil } } }
            return
        }
        closing = true
        // (kept now: the draft has done its work)
        PencilDrafts.shared.drop(.note(id))
        done()
    }
}

#if os(iOS)
/// PencilKit's canvas: a finger or Apple Pencil; the pencil grey, the red,
/// the eraser.
struct PencilCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    var tool: PencilNoteEditor.Tool
    var willChange: (PKDrawing) -> Void
    func makeUIView(context: Context) -> NoteCanvasView {
        let view = NoteCanvasView()
        // (An iPad follows its own setting for Apple Pencil, as 游戏笔记 does.)
        view.drawingPolicy = PadLayoutGate.isPad && UIPencilInteraction.prefersPencilOnlyDrawing ? .pencilOnly : .anyInput
        view.backgroundColor = .clear
        view.isOpaque = false
        view.isScrollEnabled = false
        view.coordinator = context.coordinator
        view.delegate = context.coordinator
        apply(view)
        // A canvas shows lines given to it only once it is on screen with a
        // size: they wait until then.
        view.pending = drawing.strokes.isEmpty ? nil : drawing
        return view
    }
    func updateUIView(_ view: NoteCanvasView, context: Context) {
        context.coordinator.parent = self
        apply(view)
        if view.pending == nil, view.drawing != drawing { context.coordinator.quiet = true; view.drawing = drawing; context.coordinator.quiet = false }
    }
    private func apply(_ view: NoteCanvasView) {
        switch tool {
        case .pencil: view.tool = PKInkingTool(.pencil, color: UIColor(red: 0.22, green: 0.22, blue: 0.28, alpha: 1), width: 4)
        case .red: view.tool = PKInkingTool(.pencil, color: UIColor(red: 0.78, green: 0.2, blue: 0.22, alpha: 1), width: 4)
        case .eraser: view.tool = PKEraserTool(.vector)
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    final class NoteCanvasView: PKCanvasView {
        var pending: PKDrawing?
        weak var coordinator: Coordinator?
        override func didMoveToWindow() { super.didMoveToWindow(); showPending() }
        override func layoutSubviews() { super.layoutSubviews(); showPending() }
        private func showPending() {
            guard let lines = pending, window != nil, bounds.width > 1, bounds.height > 1 else { return }
            pending = nil
            coordinator?.quiet = true
            drawing = lines
            coordinator?.quiet = false
        }
    }
    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: PencilCanvas
        var quiet = false
        private var before: PKDrawing?
        init(_ parent: PencilCanvas) { self.parent = parent }
        func canvasViewDidBeginUsingTool(_ canvasView: PKCanvasView) { before = canvasView.drawing }
        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            guard !quiet else { return }
            if let before { parent.willChange(before); self.before = nil }
            let drawing = canvasView.drawing
            DispatchQueue.main.async { self.parent.drawing = drawing }
        }
    }
}
#endif

// MARK: - The corner of the library

/// The box in a corner of the library, small and quiet; its lid open a
/// crack, a petal showing, while something new is in it.
struct PencilBoxCorner: View {
    var s: Double
    /// Round 33: the look it lies in: 彩铅 a pencil shadow under it, 玻璃 on
    /// a disc of glass, 白 a soft shadow; the first look as it was.
    var style: AppStyle = .retro
    var open: () -> Void
    @ObservedObject private var tin = TinBoxStore.shared
    @ObservedObject private var box = PencilBoxStore.shared
    @AppStorage(PencilBoxLook.key) private var lookID = PencilBoxLook.standard.id
    /// The looks 玻璃's ice tray and 白's egg carton wear (each box keeps its own): the small one here wears it too.
    @AppStorage(IceTrayLook.key) private var iceLookID = IceTrayLook.standard.id
    @AppStorage(IceTrayLook.eggKey) private var eggLookID = IceTrayLook.standard.id
    /// How wide it lies in each look, its touch with it (what stands beside it is placed by it).
    static func width(_ style: AppStyle, s: Double) -> Double {
        switch style {
        case .retro: return 90 * s * 0.85
        case .pencil, .white: return 78 * s
        case .glass: return max(44, 56 * s)
        }
    }
    var body: some View {
        let fresh = !tin.unseen.isEmpty || !box.freshPostcards.isEmpty
        // The box the look shows here: 玻璃's ice tray and 白's egg carton where they are drawn (a phone, the iPhone
        // Duo), the pencil box everywhere else. Its name and its word for something new are that box's.
        let kind = style.shownBox
        Button(action: open) {
            switch kind {
            case .pencilBox:
                face(PencilImages.image(fresh ? "pencilbox-icon-open.png" : "pencilbox-icon-closed.png", look: PencilBoxLook(id: lookID)).resizable())
            case .iceTray:
                iceTray(fresh: fresh)
            case .eggCarton:
                eggCarton(fresh: fresh)
            }
        }
        .buttonStyle(MenuPressStyle())
        .accessibilityLabel(Text(verbatim: kind.title))
        .accessibilityValue(Text(verbatim: fresh ? kind.fresh : ""))
        .accessibilityIdentifier("library-pencil-box")
    }
    /// 玻璃's ice tray, small, on the disc of glass the pencil box lay on, in the look the tray wears; the tray's
    /// mark of something new at its corner while something new is in it.
    private func iceTray(fresh: Bool) -> some View {
        let side = max(44, 56 * s)
        return ZStack {
            GlassFace(shape: Circle(), lift: 0.7)
            IceArt.TrayThumb(look: IceTrayLook(id: iceLookID))
                .frame(width: 44 * s, height: 25 * s)
            if fresh { IceArt.NewMark().scaleEffect(0.56).offset(x: side * 0.34, y: -side * 0.34) }
        }
        .frame(width: side, height: side)
        .contentShape(Rectangle())
    }
    /// 白's egg carton, small, a soft shadow under it as the pencil box had, in the colour the carton wears; the
    /// carton's tag of something new at its corner while something new is in it.
    private func eggCarton(fresh: Bool) -> some View {
        ZStack {
            EggArt.CartonThumb(look: IceTrayLook(id: eggLookID))
                .frame(width: 70 * s, height: 39 * s)
                .shadow(color: .black.opacity(0.2), radius: 1.5 * s, x: 0, y: 2 * s)
            if fresh { EggArt.NewMark().scaleEffect(0.72).offset(x: 70 * s * 0.46, y: -39 * s * 0.46) }
        }
        .frame(width: 78 * s, height: 48 * s)
        .contentShape(Rectangle())
    }
    @ViewBuilder private func face(_ picture: Image) -> some View {
        switch style {
        case .retro:
            picture
                .frame(width: 90 * s * 0.85, height: 48 * s * 0.85)
                .contentShape(Rectangle())
        case .pencil:
            ZStack {
                PencilShadow().opacity(0.6)
                    .frame(width: 74 * s, height: 18 * s)
                    .offset(y: 11 * s)
                picture.frame(width: 66 * s, height: 35 * s)
            }
            .frame(width: 78 * s, height: 48 * s)
            .contentShape(Rectangle())
        case .glass:
            ZStack {
                GlassFace(shape: Circle(), lift: 0.7)
                picture.frame(width: 42 * s, height: 22 * s)
            }
            .frame(width: max(44, 56 * s), height: max(44, 56 * s))
            .contentShape(Rectangle())
        case .white:
            picture
                .frame(width: 66 * s, height: 35 * s)
                .shadow(color: .black.opacity(0.2), radius: 1.5 * s, x: 0, y: 2 * s)
                .frame(width: 78 * s, height: 48 * s)
                .contentShape(Rectangle())
        }
    }
}

#if os(iOS)
/// 11-22: VoiceOver's way to place a postcard's own picture (what a finger does on the big postcard by dragging and
/// pinching): moved a little each way, brought closer or further. Nothing on a front without such a picture.
private struct PencilPlaceActions: ViewModifier {
    var on: Bool
    /// across, down (each -1, 0 or 1), how much closer
    var nudge: (Double, Double, Double) -> Void
    @ViewBuilder func body(content: Content) -> some View {
        if on {
            content
                .accessibilityAction(named: Text("往左挪")) { nudge(-1, 0, 1) }
                .accessibilityAction(named: Text("往右挪")) { nudge(1, 0, 1) }
                .accessibilityAction(named: Text("往上挪")) { nudge(0, -1, 1) }
                .accessibilityAction(named: Text("往下挪")) { nudge(0, 1, 1) }
                .accessibilityAction(named: Text("大一点")) { nudge(0, 0, 1.25) }
                .accessibilityAction(named: Text("小一点")) { nudge(0, 0, 0.8) }
        } else {
            content
        }
    }
}
#endif

/// 11-22: the ground of the pencil box's own sheets (a photo, the pad, the timetable, the postcards, a note): the
/// outside of the box chosen — its tin, plastic, wood or canvas, in its colour; the lid's upper middle, none of its
/// edge or of the little picture in its corner — darkened a little so the words on it read. (They were all one teal
/// before, whatever the box; teal is still there while the picture is read, and in the Mac preview.)
struct PencilSheetGround: View {
    @AppStorage(PencilBoxLook.key) private var lookID = PencilBoxLook.standard.id
    private static let teal = Color(red: 0.25, green: 0.52, blue: 0.48)
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Self.teal
                #if os(iOS)
                if let ground = Self.ground(PencilBoxLook(id: lookID)) {
                    Image(uiImage: ground).resizable().scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                    Color.black.opacity(0.3)
                }
                #endif
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
    #if os(iOS)
    @MainActor private static var grounds: [String: UIImage] = [:]
    @MainActor private static func ground(_ look: PencilBoxLook) -> UIImage? {
        if let hit = grounds[look.id] { return hit }
        guard let lid = PencilImages.picture("pencilbox-lid.jpg", look: look), let whole = lid.cgImage else { return nil }
        let w = Double(whole.width), h = Double(whole.height)
        guard let part = whole.cropping(to: CGRect(x: w * 0.2, y: h * 0.1, width: w * 0.6, height: h * 0.45).integral) else { return nil }
        let made = UIImage(cgImage: part)
        grounds[look.id] = made
        return made
    }
    #endif
}

/// 11-22: the canvas box's net pocket (PencilBoxProgram.netPocket): the folded note and the eraser drawn in it, in
/// the drawing's points — the same upright and across (the lid's inside begins at the same corner in both); the
/// book has its own.
enum PencilNetPocket {
    struct Thing {
        let name: String
        let title: String
        let sound: ConsoleSound
        /// What takes the touch (around the thing's middle).
        let touch: CGSize
        /// The part of the picture drawn again over it (the thing and a little of the net around it).
        let patch: CGRect
        /// It hops a little as it grows (the eraser); the note only gives.
        let hops: Bool
    }
    /// (round 34, the book: the pocket lower on the lid's page, and a little wider)
    static func things(_ drawing: PencilDrawing) -> [Thing] {
        let book = drawing == .book
        return [
            Thing(name: "note", title: String(localized: "网兜里的纸条"), sound: .netNote, touch: CGSize(width: 78, height: 80),
                  patch: book ? CGRect(x: 54, y: 236, width: 102, height: 104) : CGRect(x: 54, y: 152, width: 102, height: 104), hops: false),
            Thing(name: "eraser", title: String(localized: "网兜里的橡皮"), sound: .netEraser, touch: CGSize(width: 66, height: 53),
                  patch: book ? CGRect(x: 93, y: 394, width: 90, height: 77) : CGRect(x: 92, y: 306, width: 90, height: 77), hops: true),
        ]
    }
}
