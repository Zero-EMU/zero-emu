import SwiftUI

// 铅笔盒's lid on the cover (PencilBox.swift): the box closed, what has been
// gathered stuck on it. A finger moves a thing (it lifts, its shadow falls
// farther, it is put down with a click); two fingers anywhere turn and size
// the one touched last; a tap: the music box plays, a photo or a note comes
// up close (a photo to be swiped through the album and changed for
// another; a note, touched again there, to be typed on), a postcard turns
// over (its back, its picture again), the rest give a little hop; held, a
// thing offers 放回铅笔盒, 摆正, 大一点, 小一点, and what can be done to the
// side that is up: a photo 换一张, a note 写字, a postcard's picture 换照片
// (换回原来的风景 once it is one's own), its back 写字 (its lines, its
// postcode, its stamp: PencilBigCard). Printed on the lid, it stays
// fixed to the hardware as the shell's print does. Held on a bare place
// (11-16), the lid draws back toward its hinge and the box's styles come
// beside it (PencilLidLooks): a touch puts one on, what is stuck on the
// lid staying where it is; a touch on the lid, or 选好了, and it is whole
// again.

// (The lid's frame in the window: PencilLidPlacement, Domain.swift.)

/// (12-23) How far each of a lid's things has gone with the finger that carries it. The lid itself knows only which are
/// carried: with how far too, everything on it was drawn again for every move of the finger, and with a lot on it a thing
/// lagged behind.
@MainActor final class LidWays: ObservableObject {
    @Published var of: [UUID: CGSize] = [:]
}
struct LidWay: ViewModifier {
    @ObservedObject var ways: LidWays
    let id: UUID
    func body(content: Content) -> some View {
        let way = ways.of[id] ?? .zero
        return content.offset(x: way.width, y: way.height)
    }
}

/// (12-22) A finger dragging one thing: one stuck on a lid (the pencil box's, the ice tray's, the egg carton's), or a
/// pencil or one of the box's things in the open box. `begin` is asked at its first move (false: this drag is not followed); `ended` comes once
/// for every drag that was, with its last value, however it ends. A DragGesture the system takes away (a second finger
/// on the same thing, a call, the system's own swipe) has no onEnded: what was dragged hung where it was, and jumped
/// back the next time anything was dragged.
struct DragToItsEnd: ViewModifier {
    var space: String
    var on = true
    /// The view is a button, with a touch of its own.
    var onButton = false
    var begin: (DragGesture.Value) -> Bool
    var moved: (DragGesture.Value) -> Void
    var ended: (DragGesture.Value) -> Void
    @GestureState private var live = false
    @State private var last: DragGesture.Value?
    @State private var refused = false
    /// How far a finger goes before it drags (PencilLayout.followed); on a button, whose touch may slip a little more.
    static let least = 6.0, leastOnButton = 10.0

    func body(content: Content) -> some View {
        dragged(content)
            .onChange(of: live) { _, now in
                guard !now else { return }
                // (after its own onEnded, where it has one)
                DispatchQueue.main.async { if let last { end(last) } }
            }
            .onDisappear { if let last { end(last) } }
    }
    /// (A button keeps a finger to itself until it is lifted: the drag goes beside its touch, and the button's own
    /// action asks whether there was one.)
    @ViewBuilder private func dragged(_ content: Content) -> some View {
        if onButton {
            content.simultaneousGesture(drag, including: on ? .all : .subviews)
        } else {
            content.gesture(drag, including: on ? .all : .subviews)
        }
    }
    private var drag: some Gesture {
        DragGesture(minimumDistance: onButton ? Self.leastOnButton : Self.least, coordinateSpace: .named(space))
            .updating($live) { _, live, _ in live = true }
            .onChanged { value in
                let no = last == nil ? !begin(value) : refused
                if no != refused { refused = no }
                last = value
                if !no { moved(value) }
            }
            .onEnded { value in end(value) }
    }
    private func end(_ value: DragGesture.Value) {
        guard last != nil else { return }
        let followed = !refused
        last = nil
        refused = false
        if followed { ended(value) }
    }
}

/// (12-22) Two fingers that turn one of a lid's things and change its size (LidFingers). `begin` is asked once, as they
/// begin: false, they turn nothing until one of them is lifted. `turned`: how much bigger, how far round (radians) and
/// how far across and down (the middle between them), but for the little that made them begin. `ended`: once, as one of
/// them is lifted, or however else they go. The fingers themselves are followed, each from when it came down
/// (SpatialEventGesture); a trackpad's two are not on the lid, and come as SwiftUI's own two gestures.
struct TwoFingerTurn: ViewModifier {
    typealias Fingers = LidFingers<SpatialEventCollection.Event.ID>
    var space: String
    var begin: (Fingers.Pair) -> Bool
    var turned: (Double, Double, CGSize) -> Void
    var ended: () -> Void
    /// They begin from this much on: a finger that drags a thing has gone its six points before, and the drag is first.
    private static let leastScale = 0.08, leastAngle = 5 * Double.pi / 180
    private final class Down {
        var fingers = Fingers()
        /// The pair that turns something, and how much of its turn made it begin; the one that was told no.
        var from: (number: Int, scale: Double, angle: Double)?
        var refused: Int?
    }
    @State private var down = Down()
    @GestureState private var touched = false
    @GestureState private var pinched = false
    private static let trackpad = -1

    func body(content: Content) -> some View {
        content
            .simultaneousGesture(SpatialEventGesture(coordinateSpace: .named(space))
                .updating($touched) { _, touched, _ in touched = true }
                .onChanged { events in
                    for event in events {
                        if event.phase == .active { down.fingers.touch(event.id, at: event.location, time: event.timestamp, keep: down.from != nil) }
                        else { down.fingers.lift(event.id) }
                    }
                    follow(down.fingers.pair)
                }
                .onEnded { _ in lifted() })
            .simultaneousGesture(MagnifyGesture().simultaneously(with: RotateGesture())
                .updating($pinched) { _, pinched, _ in pinched = true }
                .onChanged { value in
                    guard down.fingers.down.isEmpty, let at = value.first?.startLocation ?? value.second?.startLocation else { return }
                    let still = Fingers.Finger(since: 0, from: at, at: at)
                    follow(Fingers.Pair(number: Self.trackpad, one: still, other: still, scale: Double(value.first?.magnification ?? 1),
                                        angle: value.second?.rotation.radians ?? 0, middle: at, way: .zero))
                }
                .onEnded { _ in if down.from?.number == Self.trackpad { end() } })
            // (what the system took away has no onEnded)
            .onChange(of: touched) { _, now in
                guard !now else { return }
                DispatchQueue.main.async { if !touched { lifted() } }
            }
            .onChange(of: pinched) { _, now in
                guard !now else { return }
                DispatchQueue.main.async { if !pinched, down.from?.number == Self.trackpad { end() } }
            }
            .onDisappear { lifted() }
    }
    private func follow(_ pair: Fingers.Pair?) {
        guard let pair else { end(); return }
        if let from = down.from {
            guard from.number == pair.number else { end(); return }
            turned(pair.scale / from.scale, pair.angle - from.angle, pair.way)
            return
        }
        guard down.refused != pair.number, abs(pair.scale - 1) >= Self.leastScale || abs(pair.angle) >= Self.leastAngle else { return }
        guard begin(pair) else { down.refused = pair.number; return }
        // (from how the thing is: what there is of a turn or of a change of size below those is not made good later)
        let from = (number: pair.number, scale: min(1 + Self.leastScale, max(1 - Self.leastScale, pair.scale)),
                    angle: min(Self.leastAngle, max(-Self.leastAngle, pair.angle)))
        down.from = from
        turned(pair.scale / from.scale, pair.angle - from.angle, pair.way)
    }
    private func lifted() {
        down.fingers.clear()
        end()
    }
    private func end() {
        let turning = down.from != nil
        down.from = nil
        down.refused = nil
        if turning { ended() }
    }
}

struct PencilBoxLid: View {
    var flipped = false
    var interfaceRotation: Double? = nil
    /// 11-22: drawn on the cover itself (not a phone's drawn lid): a hair larger than the display, so the lid's own
    /// rounded corners lie under the display's (the plastic box's are a little rounder: its pale ground showed in
    /// the corners).
    var fillsCover = false
    /// A phone's shut box over the tall open drawing: the taller lid (PencilArt.lidTall), what is stuck on it drawn
    /// through its bands (PencilLidPlacement.drawnY), so it is where it was put on either lid.
    var tall = false
    /// Round 33: it opens a sheet again with what was being written in it (PencilDrafts) — not the lid drawn
    /// turning over a phone's box.
    var hostsDrafts = true
    /// Round 33 (I-24): told when the box's styles come beside the lid and go (a phone's shut box puts its
    /// 打开盒盖 and its latch away meanwhile: they lay over 存为壁纸 and the styles).
    var choosingChanged: ((Bool) -> Void)? = nil
    /// Round 34, an iPad: the desk under the shut box (PencilDesk). No lid drawn: what is stuck on the lid lies on the
    /// desk, where it was put in the lid's upright frame (the arrangement turned a quarter on a desk wider than tall,
    /// each thing upright); held on a bare place of the desk, `deskHeld` (its drawer pulled out) in place of the styles.
    var desk = false
    var deskHeld: (() -> Void)? = nil
    /// (12-18) The desk: told when a close look comes up there (how dark it dims the rest of the desk round it) and
    /// when it goes (nil), and nil when the lid goes. The program's own things drawn over the lid's (the shut box,
    /// 打开盒盖, the drawer's front) are dimmed as much meanwhile and take no touches: a touch on them comes to the
    /// dimmed desk under them, which puts the close look away.
    var lookingChanged: ((Double?) -> Void)? = nil
    /// A phone's shut box: its latch, in the middle of the lid's free edge (the right, as the cover shows it), opens it
    /// (a tap, or pushed back toward the hinge). (12-22) Here, under the lid's things: laid over the lid it took every
    /// touch on a thing put down there, and opened the box.
    var latch: (() -> Void)? = nil
    @ObservedObject private var store = PencilBoxStore.shared
    @ObservedObject private var drafts = PencilDrafts.shared
    @State private var draftBox = UUID()
    @ObservedObject private var music = TinMusicBox.shared
    /// The style and colour chosen in 主题 › 铅笔盒: the lid is that box's.
    @AppStorage(PencilBoxLook.key) private var lookID = PencilBoxLook.standard.id
    private static let space = "pencil-lid"
    private struct Twist: Equatable { var id: UUID; var along: Bool; var scale = 1.0; var angle = 0.0; var way = CGSize.zero }
    @State private var selected: UUID?
    /// (12-22) The things fingers carry, each how far with its own finger (points).
    @State private var carried: Set<UUID> = []
    @State private var ways = LidWays()
    /// The thing two fingers turn: whether it goes along with them (they are on it, or round it); how much bigger, how
    /// far round and how far along since they began.
    @State private var twist: Twist?
    @State private var menu: UUID?
    @State private var shown: UUID?
    @State private var hopping: UUID?
    /// 11-17: the things that are playing (touched: PencilPlay), and since when.
    @State private var played: [UUID: Date] = [:]
    /// A postcard half way over (squeezed to its edge, to come back the other side up).
    @State private var turning: UUID?
    /// 11-15: a note being written on, here on the cover (typed: the cover
    /// takes no Apple Pencil). 11-16: or a postcard's back.
    @State private var writing: Writing?
    /// 11-16: the box's styles are beside the lid (held on a bare place of it).
    @State private var choosing = false
    /// 11-22: 存为壁纸 — being saved; what was said of it for a moment.
    @State private var savingWallpaper = false
    @State private var wallpaperSaid: String?
    @Environment(\.displayScale) private var displayScale
    private enum Writing: Identifiable {
        /// A postcard: written on where it was touched (nil: on its lines, as 写字 has it).
        /// (A note: nil, a new one — its draft opened again here.)
        case note(UUID?), card(UUID, PencilBigCard.Field?)
        var id: String {
            switch self {
            case .note(let id): return "note-\(id?.uuidString ?? "new")"
            case .card(let id, _): return "card-\(id.uuidString)"
            }
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let placement = desk ? PencilLidPlacement(canvas: proxy.size, rotation: 0)
                                 : PencilLidPlacement.calculate(size: proxy.size, flipped: flipped, interfaceRotation: interfaceRotation, tall: tall)
            lid(placement.canvas)
                .frame(width: placement.canvas.width, height: placement.canvas.height)
                .rotationEffect(.degrees(placement.rotation))
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .onDisappear { music.stop(); lookingChanged?(nil) }
        .sheet(item: $writing) { what in
            switch what {
            case .note(let id): PencilNoteEditor(id: id, typingFirst: true) { writing = nil }
            case .card(let id, let first): PencilCardDesk(start: .card(id), writeFirst: first) { _ in writing = nil }
            }
        }
        .onAppear { if hostsDrafts { drafts.arrive(draftBox) } }
        .onDisappear { drafts.leave(draftBox) }
        .onChange(of: choosing) { _, now in choosingChanged?(now) }
        // (12-18: as the close look on the desk comes and goes, whichever way it goes: lookingChanged)
        .onChange(of: lookingDim(shown)) { _, now in lookingChanged?(now) }
        .task(id: hostsDrafts ? drafts.waiting(for: draftBox, timetable: false) : nil) { await reopenDraft() }
    }

    /// Round 33: a note or a postcard's back whose sheet went while it was being written (the Duo opened or shut,
    /// the program closed, the app ended) opens again here with it, once the display has settled (typed: the cover
    /// takes no Apple Pencil). The timetable waits for the open box. A sheet that does not come leaves the lid as
    /// it was; the draft waits for its sheet to be opened by hand.
    private func reopenDraft() async {
        guard hostsDrafts, let target = drafts.waiting(for: draftBox, timetable: false) else { return }
        try? await Task.sleep(for: .milliseconds(700))
        guard !Task.isCancelled, drafts.waiting(for: draftBox, timetable: false) == target, writing == nil, !choosing else { return }
        let which: Writing
        switch target {
        case .note(let id):
            if let id, store.piece(id) == nil { drafts.drop(target); return }
            which = .note(id)
        case .card(let id):
            guard store.piece(id) != nil else { drafts.drop(target); return }
            which = .card(id, nil)
        case .timetable:
            return
        }
        NSLog("[pencil] the lid opens %@ again on its draft", target.key)
        withAnimation(.easeOut(duration: 0.15)) { menu = nil; shown = nil }
        writing = which
        try? await Task.sleep(for: .milliseconds(2500))
        guard !Task.isCancelled, writing?.id == which.id, !drafts.isShown(target) else { return }
        NSLog("[pencil] the sheet of %@ did not come up on the lid: the draft waits", target.key)
        writing = nil
    }

    /// The lid's size while its styles are beside it.
    private static let chooserScale = 0.72
    /// Round 33 (I-24): how far over the display's foot the keys beside the lid stand (存为壁纸, 选好了): clear of the
    /// home indicator's place and of the strip a swipe up opens the console from on the Duo's cover (34 + 10 high).
    static let footClear = 56.0
    /// The lid's picture: the taller one for the tall open drawing's shut box.
    static func lidFile(tall: Bool) -> String { tall ? "pencilbox-lid-tall.jpg" : "pencilbox-lid.jpg" }
    private static let dark = Color(red: 0.07, green: 0.07, blue: 0.08)

    private func lid(_ canvas: CGSize) -> some View {
        let u = desk ? PencilDesk.unit(canvas) : canvas.width / PencilArt.lid.width
        let small = Self.chooserScale
        return ZStack(alignment: .topLeading) {
            if choosing { Self.dark }
            ZStack(alignment: .topLeading) {
                // (round 34, an iPad's desk: no lid, the desk under it is the program's own)
                Group {
                    if desk { Color.clear } else { PencilImages.image(Self.lidFile(tall: tall), look: PencilBoxLook(id: lookID)).resizable() }
                }
                    .frame(width: canvas.width, height: canvas.height)
                    .scaleEffect(fillsCover && !choosing ? 1.02 : 1)
                    .contentShape(Rectangle())
                    .onTapGesture { withAnimation(.easeOut(duration: 0.15)) { menu = nil; shown = nil; selected = nil } }
                    // held on a bare place: the box's styles, beside the lid (on the desk: its drawer)
                    .simultaneousGesture(LongPressGesture(minimumDuration: 0.55, maximumDistance: 12).onEnded { _ in
                        if desk { if carried.isEmpty { menu = nil; shown = nil; selected = nil; deskHeld?() } } else { startChoosing() }
                    })
                    .accessibilityHidden(true)
                // (12-22) along its two sides a hold is a hand's that holds the device, and brings nothing
                ForEach([0, Double(canvas.width) - PencilLayout.handRoom], id: \.self) { x in
                    Color.clear
                        .frame(width: PencilLayout.handRoom, height: canvas.height)
                        .contentShape(Rectangle())
                        .onTapGesture { withAnimation(.easeOut(duration: 0.15)) { menu = nil; shown = nil; selected = nil } }
                        .accessibilityHidden(true)
                        .position(x: x + PencilLayout.handRoom / 2, y: Double(canvas.height) / 2)
                }
                ForEach(store.lid.sorted { $0.z < $1.z }) { piece in
                    reachView(piece, u: u, canvas: canvas)
                }
                // (round 33: no latch while the styles are beside the lid)
                if let latch, !choosing {
                    Color.clear
                        .frame(width: 70 * u, height: 150 * u)
                        .contentShape(Rectangle())
                        .onTapGesture { latch() }
                        .gesture(DragGesture(minimumDistance: 10).onEnded { value in if value.translation.width < -12 { latch() } })
                        .accessibilityHidden(true)
                        .position(x: Double(canvas.width) - 22 * u, y: Double(canvas.height) / 2)
                }
                ForEach(store.lid.sorted { $0.z < $1.z }) { piece in
                    pieceView(piece, u: u, canvas: canvas)
                }
                if let id = menu, let piece = store.lid.first(where: { $0.id == id }) {
                    menuCard(piece, u: u, canvas: canvas)
                }
                if let id = shown, let piece = store.lid.first(where: { $0.id == id }) {
                    closeUp(piece, u: u, canvas: canvas)
                }
            }
            .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
            // (drawn back, it has the cover's own corners: the hinge's small, the others wide; a phone's lid, its own
            // four the same)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: choosing ? (tall ? 64 : 8) * u : 0, bottomLeadingRadius: choosing ? (tall ? 64 : 8) * u : 0,
                                              bottomTrailingRadius: choosing ? (tall ? 64 : 59) * u : 0, topTrailingRadius: choosing ? (tall ? 64 : 59) * u : 0, style: .continuous))
            .scaleEffect(choosing ? small : 1, anchor: .leading)
            .allowsHitTesting(!choosing)
            if choosing {
                Color.clear
                    .frame(width: canvas.width * small, height: canvas.height)
                    .contentShape(Rectangle())
                    .onTapGesture { stopChoosing() }
                    .accessibilityElement()
                    .accessibilityLabel(Text("选好了"))
                    .accessibilityAddTraits(.isButton)
                PencilLidLooks(lookID: lookID, u: u, choose: wear, done: stopChoosing)
                    .frame(width: canvas.width * (1 - small) - 4 * u, height: canvas.height)
                    .offset(x: canvas.width * small + 4 * u)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                wallpaperKey(canvas, u: u, small: small)
                    .transition(.opacity)
            }
        }
        .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
        .clipped()
        .coordinateSpace(name: Self.space)
        .modifier(TwoFingerTurn(space: Self.space, begin: { pair in twistBegins(pair, u: u, canvas: canvas) },
                                turned: { scale, angle, way in twisted(scale, angle, way, canvas: canvas) }, ended: { keepTwist(canvas: canvas) }))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pencil-lid")
    }

    // MARK: The lid as a wallpaper (11-22)

    /// Under the lid while its styles are beside it: 存为壁纸, a see-through key; what it said for a moment above it.
    private func wallpaperKey(_ canvas: CGSize, u: Double, small: Double) -> some View {
        let below = canvas.height * (1 + small) / 2
        let room = canvas.height - below
        let key = max(44, 36 * u)
        // (round 33: in the room under the small lid, but its foot clear of the display's foot; what it said for a
        // moment over it, the key itself staying where it is)
        let middle = min(below + room / 2, canvas.height - Self.footClear - key / 2)
        return Button { saveWallpaper(canvas) } label: {
            Label("存为壁纸", systemImage: "square.and.arrow.down")
                .font(.system(size: 13 * u, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                .padding(.horizontal, 16 * u).frame(minHeight: key)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                .opacity(savingWallpaper ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .disabled(savingWallpaper)
        .accessibilityIdentifier("pencil-lid-wallpaper")
        .frame(width: canvas.width * small - 16 * u)
        .overlay(alignment: .top) {
            if let said = wallpaperSaid {
                Text(verbatim: said)
                    .font(.system(size: 11 * u, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: canvas.width * small - 16 * u)
                    .alignmentGuide(.top) { d in d[.bottom] + 6 * u }
                    .transition(.opacity)
            }
        }
        .position(x: canvas.width * small / 2, y: middle)
    }
    /// The lid as the cover shows it (the box's look, what is stuck on it, upright), at the display's own pixels,
    /// into Photos (add only: the system asks the first time).
    private func saveWallpaper(_ canvas: CGSize) {
        guard !savingWallpaper else { return }
        let picture = PencilLidPicture(look: PencilBoxLook(id: lookID), canvas: canvas, pieces: store.lid.sorted { $0.z < $1.z }, tall: tall)
        let renderer = ImageRenderer(content: picture)
        renderer.scale = displayScale
        #if os(iOS)
        guard let image = renderer.uiImage, let jpeg = image.jpegData(compressionQuality: 0.92) else { said(String(localized: "没存上")); return }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("zero-lid-\(UUID().uuidString).jpg")
        do { try jpeg.write(to: url, options: .atomic) } catch { said(String(localized: "没存上")); return }
        savingWallpaper = true
        ConsoleSounds.shared.play(.click)
        Task { @MainActor in
            let outcome = await SystemPhotos.add(url)
            try? FileManager.default.removeItem(at: url)
            savingWallpaper = false
            switch outcome {
            case .added:
                said(String(localized: "已存到「照片」"))
                ConsoleHaptics.shared.play(.faceButton, .press)
                NSLog("[pencil] the lid saved as a wallpaper (%ld x %ld)", Int(image.size.width * image.scale), Int(image.size.height * image.scale))
            case .notAllowed:
                said(String(localized: "「照片」没让存：设置 › Zero EMU › 照片"))
                NSLog("[pencil] the lid as a wallpaper: Photos did not allow it")
            case .failed, .off:
                said(String(localized: "没存上"))
                NSLog("[pencil] the lid as a wallpaper: not saved")
            }
        }
        #endif
    }
    private func said(_ words: String) {
        withAnimation(.easeOut(duration: 0.15)) { wallpaperSaid = words }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            if wallpaperSaid == words { withAnimation(.easeOut(duration: 0.3)) { wallpaperSaid = nil } }
        }
    }

    // MARK: The box's styles, beside the lid (11-16)

    private func startChoosing() {
        guard carried.isEmpty, !choosing else { return }
        menu = nil; shown = nil; selected = nil
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { choosing = true }
        ConsoleHaptics.shared.play(.faceButton, .press)
        NSLog("[pencil] the box's styles, beside the lid")
    }
    private func stopChoosing() {
        guard choosing else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { choosing = false }
        ConsoleSounds.shared.play(.back)
    }
    /// A style and colour put on: the lid here, the open box and the library's small one with it.
    private func wear(_ look: PencilBoxLook) {
        guard look.id != lookID else { ConsoleHaptics.shared.play(.smallButton, .press); return }
        lookID = look.id
        UserDefaults.standard.set(look.colour.id, forKey: PencilBoxLook.colourKey(look.style))
        ConsoleSounds.shared.play(.select)
        ConsoleHaptics.shared.play(.faceButton, .press)
        NSLog("[pencil] look %@, from the lid", look.id)
    }

    // MARK: A piece

    private struct Live { var x: Double; var y: Double; var angle: Double; var scale: Double }
    private func live(_ piece: PencilPiece, canvas: CGSize) -> Live {
        let p = lies(piece, canvas: canvas)
        var at = Live(x: Double(p.x), y: Double(p.y), angle: piece.angle, scale: piece.scale)
        if let twist, twist.id == piece.id {
            at.angle += twist.angle
            at.scale = PencilLayout.clampScale(at.scale * twist.scale)
            at.x += Double(twist.way.width)
            at.y += Double(twist.way.height)
        }
        return at
    }

    /// What of a thing takes a finger, `k` screen points to a point of its picture: about what is drawn of it (the
    /// picture's edges are its shadow's room).
    private func touchSize(_ piece: PencilPiece, k: Double) -> CGSize {
        CGSize(width: Double(piece.art.size.width) * k * 0.78, height: Double(piece.art.size.height) * k * 0.78)
    }
    /// What a finger does there: carries the thing, holds it for its menu, touches it.
    private func touchArea(_ piece: PencilPiece, _ size: CGSize, turned: Double, u: Double, canvas: CGSize) -> some View {
        Color.clear
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .rotationEffect(.radians(turned))
            .modifier(drag(piece, canvas: canvas))
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in hold(piece) })
            .gesture(SpatialTapGesture(coordinateSpace: .named(Self.space)).onEnded { value in tap(piece, at: value.location, u: u, canvas: canvas) })
    }
    /// (12-22) Round a thing smaller than a finger (a pencil, the ZERO tag, one made small): the bare lid a finger's
    /// size about it takes the finger for it too. Under all the things: a touch on another one is that one's.
    @ViewBuilder private func reachView(_ piece: PencilPiece, u: Double, canvas: CGSize) -> some View {
        let at = live(piece, canvas: canvas), touch = touchSize(piece, k: u * at.scale), least = PencilLayout.leastTouch
        if min(Double(touch.width), Double(touch.height)) < least {
            touchArea(piece, CGSize(width: max(least, Double(touch.width)), height: max(least, Double(touch.height))), turned: at.angle, u: u, canvas: canvas)
                .accessibilityHidden(true)
                .position(x: at.x, y: at.y)
                .modifier(LidWay(ways: ways, id: piece.id))
        }
    }

    private func pieceView(_ piece: PencilPiece, u: Double, canvas: CGSize) -> some View {
        let at = live(piece, canvas: canvas)
        let art = piece.art
        let held = carried.contains(piece.id)
        // Lifted, its shadow falls farther and softer.
        let lift = held ? 1.7 : 1.0
        let squeeze = turning == piece.id ? 0.04 : 1.0
        return ZStack {
            PencilPieceView(piece: piece, u: u, scale: at.scale, layer: .shadow)
                .scaleEffect(x: squeeze, y: 1)
                .rotationEffect(.radians(at.angle))
                .offset(x: art.shadow.width * u * at.scale * lift, y: art.shadow.height * u * at.scale * lift)
                .opacity(held ? 0.8 : 1)
            PencilPieceView(piece: piece, u: u, scale: at.scale, layer: .face, played: played[piece.id])
                .scaleEffect(x: squeeze, y: 1)
                .rotationEffect(.radians(at.angle))
                .scaleEffect(hopping == piece.id ? 1.1 : (held ? 1.04 : 1))
            touchArea(piece, touchSize(piece, k: u * at.scale), turned: at.angle, u: u, canvas: canvas)
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: piece.fullTitle))
                .accessibilityValue(Text(verbatim: piece.kind == .postcard ? cardWords(piece) : noteWords(piece)))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("pencil-piece-\(piece.thing?.rawValue ?? piece.tool.map { "tool-\($0.rawValue)" } ?? piece.scene.map { "postcard-\($0.rawValue)" } ?? piece.kind.rawValue)")
                .accessibilityAction(named: Text("放回铅笔盒")) { store.takeOff(piece.id) }
                .accessibilityAction(named: Text("往上挪")) { nudge(piece, 0, -0.04, canvas: canvas) }
                .accessibilityAction(named: Text("往下挪")) { nudge(piece, 0, 0.04, canvas: canvas) }
                .accessibilityAction(named: Text("往左挪")) { nudge(piece, -0.05, 0, canvas: canvas) }
                .accessibilityAction(named: Text("往右挪")) { nudge(piece, 0.05, 0, canvas: canvas) }
                .accessibilityAction(named: Text("大一点")) { store.set(piece.id, angle: piece.angle, scale: piece.scale * 1.15) }
                .accessibilityAction(named: Text("小一点")) { store.set(piece.id, angle: piece.angle, scale: piece.scale / 1.15) }
                .accessibilityAction(named: Text("转一下")) { store.set(piece.id, angle: piece.angle + 0.26, scale: piece.scale) }
                .accessibilityAction(named: Text("摆正")) { store.set(piece.id, angle: 0, scale: piece.scale) }
        }
        .position(x: at.x, y: at.y)
        .modifier(LidWay(ways: ways, id: piece.id))
    }

    /// A postcard read out: the side that is up; its back, with what is written on it.
    private func cardWords(_ piece: PencilPiece) -> String {
        guard piece.back == true else { return String(localized: "正面") }
        return ([String(localized: "背面")] + [piece.postcode, piece.words].compactMap { $0 }).joined(separator: "，")
    }
    private func noteWords(_ piece: PencilPiece) -> String {
        guard piece.kind == .note else { return "" }
        return store.note(piece.id)?.text ?? ""
    }

    private func nudge(_ piece: PencilPiece, _ dx: Double, _ dy: Double, canvas: CGSize) {
        let p = lies(piece, canvas: canvas)
        put(piece, at: CGPoint(x: Double(p.x) + dx * Double(canvas.width), y: Double(p.y) + dy * Double(canvas.height)), canvas: canvas)
    }
    /// Where a thing shows on the desk (points): as it is kept, or beside the shut box lying over it.
    private func deskPoint(_ piece: PencilPiece, canvas: CGSize) -> CGPoint {
        PencilDesk.point(of: piece, on: canvas, style: PencilBoxLook(id: lookID).style)
    }

    /// Where a thing lies with nothing carrying it (its middle, points of the lid as drawn here, or of the desk).
    private func lies(_ piece: PencilPiece, canvas: CGSize) -> CGPoint {
        // (on the desk: where it is kept in the lid's upright frame, turned with the desk; beside the shut box if the
        // box would cover its middle)
        if desk { return deskPoint(piece, canvas: canvas) }
        return CGPoint(x: piece.x * Double(canvas.width), y: PencilLidPlacement.drawnY(of: piece, tall: tall) * Double(canvas.height))
    }
    /// Where it comes to lie for a finger that brings its middle to `p`, while it is carried and once it is put down.
    private func spot(_ piece: PencilPiece, _ p: CGPoint, canvas: CGSize) -> CGPoint {
        desk ? PencilDesk.spot(p, of: piece, on: canvas, style: PencilBoxLook(id: lookID).style) : PencilLayout.spot(p, on: canvas, tall: tall)
    }
    /// Put down there. On the desk it is kept in the lid's upright frame (PencilDesk.kept); on the taller lid as on the
    /// lid as drawn (PencilLidPlacement.keptY), and in a band, which that lid does not have, where it was put too
    /// (12-22: tallSpot).
    private func put(_ piece: PencilPiece, at p: CGPoint, canvas: CGSize) {
        let to = spot(piece, p, canvas: canvas)
        let x = Double(to.x) / max(1, Double(canvas.width)), y = Double(to.y) / max(1, Double(canvas.height))
        if desk {
            let kept = PencilDesk.kept(x, y, turned: PencilDesk.turned(canvas))
            store.move(piece.id, x: kept.0, y: kept.1)
        } else {
            store.move(piece.id, x: x, y: PencilLidPlacement.keptY(y, tall: tall), tallY: PencilLidPlacement.tallSpot(y, tall: tall))
        }
    }

    /// A finger carrying a thing: lifted over the others, it goes with the finger, as far as it can be put down, and is
    /// put down where it shows. (12-22) Each finger its own thing: with two fingers on two things the one lift there
    /// was went from one to the other at every move of either, and both jumped about.
    private func drag(_ piece: PencilPiece, canvas: CGSize) -> DragToItsEnd {
        DragToItsEnd(space: Self.space, begin: { _ in
            // (two fingers that turn a thing carry nothing)
            guard twist == nil else { return false }
            selected = piece.id
            menu = nil
            shown = nil
            store.raise(piece.id)
            ConsoleHaptics.shared.play(.smallButton, .press)
            return true
        }, moved: { value in
            ways.of[piece.id] = way(piece, PencilLayout.followed(value.translation, from: DragToItsEnd.least), canvas: canvas)
            if !carried.contains(piece.id) { carried.insert(piece.id) }
        }, ended: { value in
            let by = way(piece, PencilLayout.followed(value.translation, from: DragToItsEnd.least), canvas: canvas), from = lies(piece, canvas: canvas)
            carried.remove(piece.id)
            ways.of[piece.id] = nil
            put(piece, at: CGPoint(x: from.x + by.width, y: from.y + by.height), canvas: canvas)
            ConsoleHaptics.shared.play(.smallButton, .release)
            // put down: a magnet (a print's, a note's, a postcard's, a plastic letter) snaps onto the lid
            ConsoleSounds.shared.play(piece.magnet != nil || piece.thing?.isMagnet == true ? .magnet : .click)
        })
    }
    /// How far a thing goes with a finger gone this far: as far as it can be put down (`spot`).
    private func way(_ piece: PencilPiece, _ finger: CGSize, canvas: CGSize) -> CGSize {
        let from = lies(piece, canvas: canvas)
        let to = spot(piece, CGPoint(x: from.x + finger.width, y: from.y + finger.height), canvas: canvas)
        return CGSize(width: to.x - from.x, height: to.y - from.y)
    }

    /// The thing a finger at `p` is on: the topmost of what is drawn there, else a small one near it (reachView).
    private func thing(at p: CGPoint, u: Double, canvas: CGSize) -> UUID? {
        let all = store.lid.sorted { $0.z > $1.z }
        func on(_ piece: PencilPiece, least: Double) -> Bool {
            let at = live(piece, canvas: canvas), touch = touchSize(piece, k: u * at.scale)
            return PencilLayout.covers(p, thing: CGPoint(x: at.x, y: at.y), size: CGSize(width: max(least, Double(touch.width)), height: max(least, Double(touch.height))), turned: at.angle)
        }
        return (all.first { on($0, least: 0) } ?? all.first { on($0, least: PencilLayout.leastTouch) })?.id
    }
    /// Two fingers begin to turn a thing and change its size: the one they are on or round, or the one touched last
    /// (PencilLayout.turned). (12-22) Not while a thing is carried, and not with a finger that only rests on the lid: it
    /// was taken for the second of two, and what was dragged turned and changed its size all the way.
    private func twistBegins(_ pair: TwoFingerTurn.Fingers.Pair, u: Double, canvas: CGSize) -> Bool {
        guard carried.isEmpty, !choosing, shown == nil else { return false }
        var round: UUID?, nearest = Double.infinity
        for piece in store.lid {
            let at = live(piece, canvas: canvas), k = u * at.scale
            let size = CGSize(width: Double(piece.art.size.width) * k, height: Double(piece.art.size.height) * k)
            let far = hypot(Double(pair.middle.x) - at.x, Double(pair.middle.y) - at.y)
            if far < nearest, PencilLayout.isRound(pair.middle, thing: CGPoint(x: at.x, y: at.y), size: size) { round = piece.id; nearest = far }
        }
        let under = (thing(at: pair.one.from, u: u, canvas: canvas), thing(at: pair.other.from, u: u, canvas: canvas))
        let last = store.lid.contains { $0.id == selected } ? selected : nil
        guard let id = PencilLayout.turned(under: under, gone: (pair.one.gone, pair.other.gone), round: round, last: last, apart: pair.apart) else { return false }
        selected = id
        menu = nil
        twist = Twist(id: id, along: id == under.0 || id == under.1 || id == round)
        return true
    }
    /// They turn it, and carry it with them if they are on it or round it.
    private func twisted(_ scale: Double, _ angle: Double, _ finger: CGSize, canvas: CGSize) {
        guard var now = twist, var piece = store.lid.first(where: { $0.id == now.id }) else { return }
        now.scale = scale
        now.angle = angle
        piece.scale = PencilLayout.clampScale(piece.scale * scale)
        piece.angle += angle
        if now.along { now.way = way(piece, finger, canvas: canvas) }
        twist = now
    }
    /// The two fingers gone, however they went: the thing stays turned, as big and where it shows.
    private func keepTwist(canvas: CGSize) {
        guard let now = twist else { return }
        twist = nil
        guard let piece = store.lid.first(where: { $0.id == now.id }) else { return }
        store.set(now.id, angle: piece.angle + now.angle, scale: piece.scale * now.scale)
        guard now.way != .zero, let turned = store.lid.first(where: { $0.id == now.id }) else { return }
        let from = lies(turned, canvas: canvas)
        put(turned, at: CGPoint(x: from.x + now.way.width, y: from.y + now.way.height), canvas: canvas)
    }

    /// A touch on a piece, where it was on the lid. 11-22: a postcard with its back up, touched on its postcode's
    /// row or on its lines (the right part under the stamp), is written on there, straight away; touched anywhere
    /// else it turns over, as any postcard does.
    private func tap(_ piece: PencilPiece, at point: CGPoint, u: Double, canvas: CGSize) {
        selected = piece.id
        menu = nil
        switch piece.kind {
        case .photo, .note:
            withAnimation(.easeOut(duration: 0.2)) { shown = piece.id }
            ConsoleSounds.shared.play(.select)
        case .postcard:
            if piece.back == true {
                // the point on the card itself: its middle at 0, 0, turned back as the card is turned, in a lid's points
                let at = live(piece, canvas: canvas), size = max(0.01, u * at.scale)
                let dx = Double(point.x) - at.x, dy = Double(point.y) - at.y
                let c = cos(at.angle), s = sin(at.angle)
                let onCard = CGPoint(x: (dx * c + dy * s) / size, y: (-dx * s + dy * c) / size)
                let part = PencilCard.part(at: onCard)
                if part == .postcode || part == .lines {
                    ConsoleSounds.shared.play(.select)
                    writing = .card(piece.id, part == .postcode ? .postcode : .words)
                    NSLog("[pencil] a postcard's back touched to be written on, on the lid")
                    return
                }
            }
            // turned over: squeezed to its edge, then back the other side up
            guard turning == nil else { return }
            withAnimation(.easeIn(duration: 0.11)) { turning = piece.id }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.11) {
                store.flip(piece.id)
                withAnimation(.easeOut(duration: 0.14)) { turning = nil }
            }
            ConsoleSounds.shared.play(.cardFlip)
            ConsoleHaptics.shared.play(.smallButton, .press)
        case .thing, .tool, .shaving:
            if piece.thing == .musicBox { music.toggle() }
            if let play = piece.thing?.play {
                // (11-17) one of the old everyday things: it does what it does, and is heard
                let now = Date()
                played[piece.id] = now
                ConsoleSounds.shared.play(play.sound)
                DispatchQueue.main.asyncAfter(deadline: .now() + play.length + 0.05) { if played[piece.id] == now { played[piece.id] = nil } }
            } else {
                withAnimation(.spring(response: 0.16, dampingFraction: 0.45)) { hopping = piece.id }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.5)) { if hopping == piece.id { hopping = nil } }
                }
            }
            ConsoleHaptics.shared.play(.smallButton, .press)
        }
    }

    private func hold(_ piece: PencilPiece) {
        guard carried.isEmpty, twist == nil else { return }
        selected = piece.id
        withAnimation(.easeOut(duration: 0.15)) { menu = piece.id; shown = nil }
        ConsoleHaptics.shared.play(.faceButton, .press)
    }

    // MARK: The held thing's card

    private func menuCard(_ piece: PencilPiece, u: Double, canvas: CGSize) -> some View {
        let at = live(piece, canvas: canvas)
        let width = min(canvas.width * 0.56, 196 * u)
        let faceUp = piece.kind == .postcard && piece.back != true
        // (its own rows: a photo's, a note's, a postcard's back, one; a postcard's picture one, two once it is one's own)
        // (one's own picture on a postcard 画框 sent: its scenery can come back; a postcard made here has none)
        let ownFace = faceUp && piece.ownFront == true && !piece.isMadeCard
        let own: Int = piece.kind == .postcard ? (ownFace ? 2 : 1) : (piece.kind == .photo || piece.kind == .note ? 1 : 0)
        let height = Double(5 + own) * 40 * u + 12 * u
        let below = at.y + piece.art.size.height * u * at.scale * 0.42 + height / 2
        let above = at.y - piece.art.size.height * u * at.scale * 0.42 - height / 2
        let y = below + height / 2 < canvas.height - 8 ? below : above
        let x = min(max(at.x, width / 2 + 10 * u), canvas.width - width / 2 - 10 * u)
        let spot = cardSpot(x: x, y: y, below: below, above: above, size: CGSize(width: width, height: height), canvas: canvas)
        return VStack(spacing: 0) {
            if piece.kind == .photo {
                menuRow(String(localized: "换一张"), symbol: "photo.on.rectangle.angled", u: u) {
                    withAnimation(.easeOut(duration: 0.15)) { menu = nil; shown = piece.id }
                }
            }
            if piece.kind == .note {
                menuRow(String(localized: "写字"), symbol: "pencil.line", u: u) { close(); write(piece) }
            }
            if piece.kind == .postcard {
                if faceUp {
                    menuRow(String(localized: "换照片"), symbol: "photo.on.rectangle.angled", u: u) {
                        withAnimation(.easeOut(duration: 0.15)) { menu = nil; shown = piece.id }
                    }
                    if ownFace {
                        menuRow(String(localized: "换回原来的风景"), symbol: "arrow.uturn.backward", u: u) { store.clearCardFront(piece.id); close() }
                    }
                } else {
                    menuRow(String(localized: "写字"), symbol: "pencil.line", u: u) {
                        close()
                        writing = .card(piece.id, nil)
                        NSLog("[pencil] a postcard's back written on, on the cover")
                    }
                }
            }
            menuRow(String(localized: "放回铅笔盒"), symbol: "tray.and.arrow.down", u: u) { store.takeOff(piece.id); close() }
            menuRow(String(localized: "摆正"), symbol: "arrow.counterclockwise", u: u) { store.set(piece.id, angle: 0, scale: piece.scale); close() }
            menuRow(String(localized: "大一点"), symbol: "plus.magnifyingglass", u: u) { store.set(piece.id, angle: piece.angle, scale: piece.scale * 1.15) }
            menuRow(String(localized: "小一点"), symbol: "minus.magnifyingglass", u: u) { store.set(piece.id, angle: piece.angle, scale: piece.scale / 1.15) }
            menuRow(String(localized: "取消"), symbol: "xmark", u: u) { close() }
        }
        .padding(.vertical, 6 * u)
        .frame(width: width)
        .background(RoundedRectangle(cornerRadius: 12 * u, style: .continuous).fill(Color(red: 0.97, green: 0.94, blue: 0.87)))
        .overlay(RoundedRectangle(cornerRadius: 12 * u, style: .continuous).strokeBorder(Color(red: 0.23, green: 0.17, blue: 0.14), lineWidth: max(1, 1.6 * u)))
        .shadow(color: .black.opacity(0.25), radius: 6 * u, x: 2 * u, y: 3 * u)
        .position(spot)
        .transition(.opacity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pencil-menu")
    }

    /// Where the held thing's card lies: under the thing, or over it where there is no room under it, within the lid.
    /// (12-18) On the desk, clear of the shut box, which is drawn over the lid's things (an iPad's menu had its lower
    /// rows under it, and a touch there opened the box): under or over the thing where that is clear of the box, else
    /// moved out from under it (PencilDesk.clear).
    private func cardSpot(x: Double, y: Double, below: Double, above: Double, size: CGSize, canvas: CGSize) -> CGPoint {
        let h = Double(size.height)
        func held(_ y: Double) -> CGPoint { CGPoint(x: x, y: min(max(y, h / 2 + 8), Double(canvas.height) - h / 2 - 8)) }
        let laid = held(y)
        guard desk else { return laid }
        let box = deskBox(canvas)
        func clear(_ p: CGPoint) -> Bool {
            !CGRect(x: p.x - size.width / 2, y: p.y - size.height / 2, width: size.width, height: size.height).intersects(box)
        }
        if clear(laid) { return laid }
        if let other = [held(below), held(above)].first(where: clear) { return other }
        return PencilDesk.clear(laid, size: size, of: box, on: canvas)
    }

    /// (12-18) The shut box lying on the desk, in the lid's frame (the lid is as big as the desk's top it lies on).
    private func deskBox(_ canvas: CGSize) -> CGRect {
        PencilDesk.box(in: canvas, style: PencilBoxLook(id: lookID).style).rect
    }

    private func menuRow(_ title: String, symbol: String, u: Double, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8 * u) {
                Image(systemName: symbol).font(.system(size: 13 * u, weight: .semibold)).frame(width: 20 * u).accessibilityHidden(true)
                Text(verbatim: title).font(.system(size: 14 * u, weight: .semibold, design: .rounded))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12 * u)
            .frame(maxWidth: .infinity, minHeight: max(36, 40 * u))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color(red: 0.23, green: 0.17, blue: 0.14))
    }

    private func close() { withAnimation(.easeOut(duration: 0.15)) { menu = nil } }

    // MARK: A photo or a note up close

    /// (12-18) How dark a close look on the desk dims the rest of it: a photo's or a postcard's more than a note's.
    static func closeUpDim(_ kind: PencilPiece.Kind) -> Double { kind == .photo || kind == .postcard ? 0.42 : 0.35 }
    /// The close look up on the desk now (`shown`, if it is still on the lid), by how dark it dims the rest; nil, none.
    private func lookingDim(_ id: UUID?) -> Double? {
        guard desk, let id, let piece = store.lid.first(where: { $0.id == id }) else { return nil }
        return Self.closeUpDim(piece.kind)
    }

    @ViewBuilder private func closeUp(_ piece: PencilPiece, u: Double, canvas: CGSize) -> some View {
        if desk {
            // (12-18) On the desk: laid in the band the shut box leaves whole. The box is drawn over the lid's things,
            // and a photo's 就用这张 and a note's foot came under it (a touch there opened the box). The rest of the lid
            // dimmed as the close look dims its own band; a touch on it puts the close look away, as elsewhere.
            let room = PencilDesk.clearRoom(in: canvas, box: deskBox(canvas))
            let dim = Self.closeUpDim(piece.kind)
            ZStack(alignment: .topLeading) {
                Path { path in
                    path.addRect(CGRect(origin: .zero, size: canvas))
                    path.addRect(room)
                }
                .fill(Color.black.opacity(dim), style: FillStyle(eoFill: true))
                .contentShape(Rectangle())
                .onTapGesture { withAnimation(.easeOut(duration: 0.15)) { shown = nil } }
                .accessibilityHidden(true)
                closeUpLaid(piece, u: u, canvas: room.size)
                    .frame(width: room.width, height: room.height)
                    .offset(x: room.minX, y: room.minY)
            }
            .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
            .transition(.opacity)
        } else {
            closeUpLaid(piece, u: u, canvas: canvas)
        }
    }

    @ViewBuilder private func closeUpLaid(_ piece: PencilPiece, u: Double, canvas: CGSize) -> some View {
        if piece.kind == .photo || piece.kind == .postcard {
            // (a postcard: its picture changed for one of one's own)
            PencilPhotoSwap(piece: piece, target: piece.kind == .postcard ? .cardFront : .photo) { withAnimation(.easeOut(duration: 0.15)) { shown = nil } }
                .frame(width: canvas.width, height: canvas.height)
                // (12-18) one element holding its own, as the note's close look is: given the identifier with no
                // element of its own, every element inside took it (就用这张 was no longer pencil-photo-use)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("pencil-close-up")
        } else {
            noteCloseUp(piece, u: u, canvas: canvas)
        }
    }

    private func noteCloseUp(_ piece: PencilPiece, u: Double, canvas: CGSize) -> some View {
        let art = piece.art
        let k = min(canvas.width * 0.86 / art.size.width, canvas.height * 0.6 / art.size.height)
        return ZStack {
            Color.black.opacity(0.35)
                .contentShape(Rectangle())
                .onTapGesture { withAnimation(.easeOut(duration: 0.15)) { shown = nil } }
            VStack(spacing: 14 * u) {
                ZStack {
                    PencilPieceView(piece: piece, u: 1, scale: k, layer: .shadow).offset(x: art.shadow.width * k, y: art.shadow.height * k)
                    PencilPieceView(piece: piece, u: 1, scale: k, layer: .face)
                }
                .rotationEffect(.radians(piece.angle * 0.3))
                .contentShape(Rectangle())
                // The note itself, touched again: written on (typed: the cover
                // takes no Apple Pencil; a finger still draws once the editor
                // is open). No button for it (11-16): the note is the button.
                .onTapGesture { write(piece) }
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: piece.fullTitle))
                .accessibilityValue(Text(verbatim: noteWords(piece)))
                .accessibilityHint(Text("点一下，打字接着写"))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("pencil-note-write")
                Text("再点一下便条，打字接着写")
                    .font(.system(size: 12.5 * u, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.92))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: canvas.width, height: canvas.height)
        .transition(.opacity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pencil-close-up")
    }
    private func write(_ piece: PencilPiece) {
        writing = .note(piece.id)
        withAnimation(.easeOut(duration: 0.15)) { shown = nil }
        NSLog("[pencil] a note written on, on the cover")
    }
}


/// 11-16: the box's styles and colours beside the lid, to change it there: a strip of small lids under each
/// style's name (the name stays up while its colours pass under it); the one worn a little larger than the rest,
/// a tick on it. A touch puts one on: the lid beside it changes at once, what is stuck on it stays where it is.
struct PencilLidLooks: View {
    var lookID: String
    var u: Double
    var choose: (PencilBoxLook) -> Void
    var done: () -> Void
    private static let ink = Color(red: 0.23, green: 0.17, blue: 0.14)
    private static let paper = Color(red: 0.97, green: 0.94, blue: 0.87)
    private static let dark = Color(red: 0.07, green: 0.07, blue: 0.08)

    var body: some View {
        GeometryReader { proxy in
            let width = max(40, proxy.size.width - 14 * u)
            VStack(spacing: 6 * u) {
                ScrollViewReader { scroll in
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: 8 * u, pinnedViews: [.sectionHeaders]) {
                            ForEach(PencilBoxStyle.offered) { style in
                                Section {
                                    // (each known by its look's own id, so the strip can be brought to the one worn)
                                    ForEach(style.colours.map { PencilBoxLook(style: style, colour: $0) }, id: \.id) { look in
                                        thumb(look, width: width)
                                    }
                                } header: {
                                    Text(verbatim: style.title)
                                        .font(.system(size: 10.5 * u, weight: .bold, design: .rounded))
                                        .foregroundStyle(Self.paper)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.6)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 4 * u)
                                        .background(Self.dark.opacity(0.94))
                                        .accessibilityAddTraits(.isHeader)
                                }
                            }
                        }
                        .padding(.vertical, 4 * u)
                    }
                    .onAppear { scroll.scrollTo(lookID, anchor: .center) }
                }
                Button(action: done) {
                    Label("选好了", systemImage: "checkmark")
                        .font(.system(size: 12 * u, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity, minHeight: max(40, 40 * u))
                        .background(Capsule().fill(Self.paper))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Self.ink)
                .accessibilityIdentifier("pencil-looks-done")
            }
            .padding(.horizontal, 5 * u)
            // (round 33: 选好了 clear of the display's foot, as 存为壁纸 is)
            .padding(.top, 12 * u)
            .padding(.bottom, max(12 * u, PencilBoxLid.footClear))
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pencil-looks")
    }

    private func thumb(_ look: PencilBoxLook, width: Double) -> some View {
        let height = width * PencilArt.lid.height / PencilArt.lid.width
        let worn = look.id == lookID
        let corner = width * 59 / PencilArt.lid.width
        return Button { choose(look) } label: {
            Group {
                if let picture = PencilImages.preview("pencilbox-lid.jpg", look: look, height: 330) {
                    PencilImages.image(picture).resizable()
                } else {
                    Color(red: look.colour.red, green: look.colour.green, blue: look.colour.blue)
                }
            }
            .frame(width: width, height: height)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 2 * u, bottomLeadingRadius: 2 * u, bottomTrailingRadius: corner, topTrailingRadius: corner, style: .continuous))
            .overlay(alignment: .bottomTrailing) {
                if worn {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16 * u, weight: .bold))
                        .foregroundStyle(.white, Color(red: 0.17, green: 0.37, blue: 0.34))
                        .padding(5 * u)
                        .accessibilityHidden(true)
                }
            }
            .scaleEffect(worn ? 1 : 0.88)
            .animation(.spring(response: 0.25, dampingFraction: 0.8), value: worn)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: "\(look.style.title)：\(look.colour.name)"))
        .accessibilityAddTraits(worn ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("pencil-look-\(look.id)")
    }
}

/// 11-22: the lid as the cover shows it, for 存为壁纸: the box's lid in its look and what is stuck on it, each at
/// its place, turn and size (no menu, no close-up, nothing lifted).
struct PencilLidPicture: View {
    var look: PencilBoxLook
    var canvas: CGSize
    var pieces: [PencilPiece]
    /// The taller lid (a phone's, over the tall open drawing).
    var tall = false
    /// Round 34, an iPad: what lies on the desk (PencilDesk), no lid under it.
    var desk = false
    var body: some View {
        let u = desk ? PencilDesk.unit(canvas) : canvas.width / PencilArt.lid.width
        ZStack(alignment: .topLeading) {
            if !desk {
                PencilImages.image(PencilBoxLid.lidFile(tall: tall), look: look).resizable()
                    .frame(width: canvas.width, height: canvas.height)
            }
            ForEach(pieces) { piece in
                let art = piece.art
                ZStack {
                    PencilPieceView(piece: piece, u: u, scale: piece.scale, layer: .shadow)
                        .rotationEffect(.radians(piece.angle))
                        .offset(x: art.shadow.width * u * piece.scale, y: art.shadow.height * u * piece.scale)
                    PencilPieceView(piece: piece, u: u, scale: piece.scale, layer: .face)
                        .rotationEffect(.radians(piece.angle))
                }
                .position(desk ? deskAt(piece) : CGPoint(x: piece.x * canvas.width, y: PencilLidPlacement.drawnY(of: piece, tall: tall) * canvas.height))
            }
        }
        .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
        .clipped()
        .environment(\.colorScheme, .light)
    }
    private func deskAt(_ piece: PencilPiece) -> CGPoint {
        // (as the desk shows it: beside the shut box if the box would cover its middle)
        PencilDesk.point(of: piece, on: canvas, style: look.style)
    }
}
