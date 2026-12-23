import SwiftUI

// Round 34 (the next version): the box of keepsakes shut, in a look that has a box of its own (玻璃's ice tray so
// far): its outside, with what has been gathered frozen onto it. On a phone it lies over the whole display
// (IceTrayOpen, shut); on the iPhone Duo's cover it is the cover (BoxLid). It does what the pencil box's lid does
// (PencilBoxLid, copied, so that 复古's lid stays as it is): a finger moves a thing (it lifts, its shadow falls
// farther; put down, a click); two fingers anywhere turn and size the one touched last; a tap plays the music box,
// brings a photo or a note up close (a photo to be changed for another, a note to be typed on), turns a postcard over
// (its back touched on its lines or its postcode: written on there), gives the rest a little hop; held, a thing
// offers what can be done with it, in the box's own words (放回冰格). 换款式, or a bare place held, draws the lid
// back to the left with the box's looks beside it (IceLidLooks) and 存为壁纸 under it. Where its keys lie:
// IceLidLayout; how it is drawn: IceArt.
//
// 白's egg carton is shut here too (`kind`): its lid's flat top of paper pulp, what has been gathered lying on it with
// its own shadow (IceArt's parts draw EggArt's under an egg carton); 换款式 offers its pulp's colours.

struct StyledBoxLid: View {
    var kind: BoxKind = .iceTray
    var flipped = false
    var interfaceRotation: Double? = nil
    /// A phone's shut tray: over the whole display (not in the cover's frame); `bottom`, the display's safe area at
    /// its foot; `open`, the key that lifts the lid again.
    var phone = false
    var bottom = 0.0
    var open: (() -> Void)? = nil
    /// The key the keys' cursor is on, where the keys are in a list of the open tray's (a phone's shut tray).
    var lit: String? = nil
    /// It opens a sheet again with what was being written in it (PencilDrafts).
    var hostsDrafts = true
    /// The box's looks are beside the lid.
    @Binding var choosing: Bool
    @ObservedObject private var store = PencilBoxStore.shared
    @ObservedObject private var drafts = PencilDrafts.shared
    @State private var draftBox = UUID()
    @ObservedObject private var music = TinMusicBox.shared
    @AppStorage(IceTrayLook.key) private var iceLookID = IceTrayLook.standard.id
    @AppStorage(IceTrayLook.eggKey) private var eggLookID = IceTrayLook.standard.id
    /// The look worn by the box that is shut here (each box keeps its own).
    private var lookID: String { kind == .eggCarton ? eggLookID : iceLookID }
    /// What shadows and fine lines are made of: the ice tray's navy; 白 has only black.
    private var shade: Color { kind == .eggCarton ? Color.black : IceArt.navy }
    private static let space = "box-lid"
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
    /// The old everyday things that are playing (touched: PencilPlay), and since when.
    @State private var played: [UUID: Date] = [:]
    /// A postcard half way over (squeezed to its edge, to come back the other side up).
    @State private var turning: UUID?
    @State private var writing: Writing?
    @State private var savingWallpaper = false
    @State private var wallpaperSaid: String?
    @Environment(\.displayScale) private var displayScale
    private enum Writing: Identifiable {
        /// A postcard: written on where it was touched (nil: on its lines). A note: nil, a new one.
        case note(UUID?), card(UUID, PencilBigCard.Field?)
        var id: String {
            switch self {
            case .note(let id): return "note-\(id?.uuidString ?? "new")"
            case .card(let id, _): return "card-\(id.uuidString)"
            }
        }
    }

    private var look: IceTrayLook { IceTrayLook(id: lookID) }

    var body: some View {
        GeometryReader { proxy in
            let placement = phone ? PencilLidPlacement(canvas: proxy.size, rotation: 0)
                                  : PencilLidPlacement.calculate(size: proxy.size, flipped: flipped, interfaceRotation: interfaceRotation)
            let layout = IceLidLayout.calculate(size: placement.canvas, bottom: phone ? bottom : 0, phone: phone, flipped: flipped && !phone)
            lid(layout)
                .frame(width: placement.canvas.width, height: placement.canvas.height)
                .rotationEffect(.degrees(placement.rotation))
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .environment(\.icePalette, IceArt.Palette(look.tint, in: kind))
        .environment(\.boxKind, kind)
        .environment(\.colorScheme, .light)
        .onDisappear { music.stop() }
        .sheet(item: $writing) { what in
            // (a sheet does not see what is set for the view under it: its box is given to it)
            Group {
                switch what {
                case .note(let id): PencilNoteEditor(id: id, typingFirst: true) { writing = nil }
                case .card(let id, let first): PencilCardDesk(start: .card(id), writeFirst: first) { _ in writing = nil }
                }
            }
            .environment(\.boxKind, kind)
        }
        .onAppear { if hostsDrafts { drafts.arrive(draftBox) } }
        .onDisappear { drafts.leave(draftBox); choosing = false }
        .task(id: hostsDrafts ? drafts.waiting(for: draftBox, timetable: false) : nil) { await reopenDraft() }
    }

    /// A note or a postcard's back whose sheet went while it was being written opens again here with it, once the
    /// display has settled (as on the pencil box's lid). The timetable waits for the open tray.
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
        NSLog("[box] the lid opens %@ again on its draft", target.key)
        withAnimation(.easeOut(duration: 0.15)) { menu = nil; shown = nil }
        writing = which
        try? await Task.sleep(for: .milliseconds(2500))
        guard !Task.isCancelled, writing?.id == which.id, !drafts.isShown(target) else { return }
        NSLog("[box] the sheet of %@ did not come up on the lid: the draft waits", target.key)
        writing = nil
    }

    /// The lid's size while its looks are beside it.
    private static let chooserScale = 0.62
    private static let dark = Color(red: 0.07, green: 0.07, blue: 0.08)

    private func lid(_ layout: IceLidLayout) -> some View {
        let canvas = layout.size
        let u = layout.u
        let small = Self.chooserScale
        let corner = phone || interfaceRotation != nil ? 0 : 36 * u
        return ZStack(alignment: .topLeading) {
            if choosing { Self.dark }
            ZStack(alignment: .topLeading) {
                IceArt.LidOutside(corner: corner, front: front(layout))
                    .frame(width: canvas.width, height: canvas.height)
                    .contentShape(Rectangle())
                    .onTapGesture { withAnimation(.easeOut(duration: 0.15)) { menu = nil; shown = nil; selected = nil } }
                    // held on a bare place: the box's looks, beside the lid
                    .simultaneousGesture(LongPressGesture(minimumDuration: 0.55, maximumDistance: 12).onEnded { _ in startChoosing() })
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
                    AnyView(reachView(piece, layout: layout))
                }
                // (12-16: on the cover 换款式 lies on the lid itself: under what is stuck there, so that a thing under
                // it stays in reach; holding a bare place brings the looks too. On a phone the keys lie beside the
                // lid's frame or under it, over what is stuck on it as before. New things keep off them: keyBand.)
                if !choosing && !phone {
                    AnyView(keys(layout))
                }
                ForEach(store.lid.sorted { $0.z < $1.z }) { piece in
                    AnyView(pieceView(piece, layout: layout))
                }
                if !choosing && phone {
                    AnyView(keys(layout))
                }
                if let id = menu, let piece = store.lid.first(where: { $0.id == id }) {
                    AnyView(menuCard(piece, layout: layout))
                }
                if let id = shown, let piece = store.lid.first(where: { $0.id == id }) {
                    AnyView(closeUp(piece, layout: layout))
                }
            }
            .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
            .clipShape(RoundedRectangle(cornerRadius: choosing ? max(corner, 30 * u) : corner, style: .continuous))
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
                IceLidLooks(lookID: lookID, kind: kind, u: u, foot: phone ? max(bottom, 16) + 12 : IceLidLayout.coverFoot, choose: wear, done: stopChoosing)
                    .frame(width: canvas.width * (1 - small) - 4 * u, height: canvas.height)
                    .offset(x: canvas.width * small + 4 * u)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                wallpaperKey(layout, small: small)
                    .transition(.opacity)
            }
        }
        .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
        .clipped()
        .coordinateSpace(name: Self.space)
        .modifier(TwoFingerTurn(space: Self.space, begin: { pair in twistBegins(pair, layout: layout) },
                                turned: { scale, angle, way in twisted(scale, angle, way, layout: layout) }, ended: { keepTwist(layout: layout) }))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pencil-lid")
    }

    /// (12-16) Where the egg carton's lid ends at its foot (IceArt.LidFront): just over the keys' row on a phone held
    /// upright (the keys lie on the box's own front, under it); held across, where they stand beside the lid's frame,
    /// and on the cover, where 换款式 lies on the lid itself, just over the home indicator's room; its notch for a thumb
    /// in the middle. The ice tray's lid has none.
    private func front(_ layout: IceLidLayout) -> IceArt.LidFront? {
        guard kind == .eggCarton else { return nil }
        let w = Double(layout.size.width), h = Double(layout.size.height)
        let foot = phone ? max(bottom, 16) : PencilDuoFit.footRoom
        let y = phone && w <= h ? Double(layout.looksKey.minY) - 2 : h - foot - 2
        return IceArt.LidFront(y: y, notch: w / 2, radius: IceArt.LidFront.thumb * min(w, h) / 390)
    }

    // MARK: The keys at the foot

    /// 换款式, and on a phone the key that lifts the lid again.
    private func keys(_ layout: IceLidLayout) -> some View {
        ZStack(alignment: .topLeading) {
            footKey(layout.looksKey, symbol: "square.grid.2x2", title: String(localized: "换款式"), id: "pencil-lid-looks", lit: lit == "pencil.looks") {
                startChoosing()
            }
            if let rect = layout.openKey, let open {
                footKey(rect, symbol: "chevron.up", title: kind.open, id: "app.pencil.open-lid", lit: lit == ConsoleAppModel.barLeft) {
                    ConsoleSounds.shared.play(.select)
                    open()
                }
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
    }
    private func footKey(_ rect: CGRect, symbol: String, title: String, id: String, lit: Bool, run: @escaping () -> Void) -> some View {
        let shape = Capsule()
        return Button(action: run) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(.system(size: 13, weight: .semibold)).accessibilityHidden(true)
                Text(verbatim: title).font(.system(size: 16, weight: .semibold))
            }
            .foregroundStyle(IceArt.ink)
            .lineLimit(1).minimumScaleFactor(0.75)
            .frame(width: rect.width, height: rect.height)
            .background { IceArt.KeyFace(shape: shape) }
            .overlay { if lit { IceArt.CursorGlow(shape: shape) } }
            .contentShape(shape)
        }
        .buttonStyle(MenuPressStyle())
        .position(x: rect.midX, y: rect.midY)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityIdentifier(id)
    }

    // MARK: The lid as a wallpaper

    /// Under the small lid while its looks are beside it: 存为壁纸, a see-through key; what it said for a moment above it.
    private func wallpaperKey(_ layout: IceLidLayout, small: Double) -> some View {
        let canvas = layout.size
        let below = Double(canvas.height) * (1 + small) / 2
        let room = Double(canvas.height) - below
        let key = IceLidLayout.keyHeight
        let foot = phone ? max(bottom, 16) + 12 : IceLidLayout.coverFoot
        let middle = min(below + room / 2, Double(canvas.height) - foot - key / 2)
        let width = Double(canvas.width) * small - 16
        return Button { saveWallpaper(layout) } label: {
            Label("存为壁纸", systemImage: "square.and.arrow.down")
                .font(.system(size: 14, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                .padding(.horizontal, 16).frame(minHeight: key)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                .opacity(savingWallpaper ? 0.5 : 1)
        }
        .buttonStyle(.plain)
        .disabled(savingWallpaper)
        .accessibilityIdentifier("pencil-lid-wallpaper")
        .frame(width: width)
        .overlay(alignment: .top) {
            if let said = wallpaperSaid {
                Text(verbatim: said)
                    .font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(.white.opacity(0.9))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(width: width)
                    .alignmentGuide(.top) { d in d[.bottom] + 6 }
                    .transition(.opacity)
                    .accessibilityIdentifier("pencil-lid-wallpaper-said")
            }
        }
        .position(x: Double(canvas.width) * small / 2, y: middle)
    }
    /// The lid as it shows (the board in the look's tint, what is frozen on it, upright; no keys), at the display's
    /// own pixels, into Photos (add only: the system asks the first time).
    private func saveWallpaper(_ layout: IceLidLayout) {
        guard !savingWallpaper else { return }
        let picture = IceLidPicture(look: look, layout: layout, pieces: store.lid.sorted { $0.z < $1.z }, corner: 0, kind: kind, front: front(layout))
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
                NSLog("[box] the lid saved as a wallpaper (%ld x %ld)", Int(image.size.width * image.scale), Int(image.size.height * image.scale))
            case .notAllowed:
                said(String(localized: "「照片」没让存：设置 › Zero EMU › 照片"))
            case .failed, .off:
                said(String(localized: "没存上"))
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

    // MARK: The box's looks, beside the lid

    private func startChoosing() {
        guard carried.isEmpty, !choosing else { return }
        menu = nil; shown = nil; selected = nil
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { choosing = true }
        ConsoleHaptics.shared.play(.faceButton, .press)
        NSLog("[box] the box's looks, beside the lid")
    }
    private func stopChoosing() {
        guard choosing else { return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { choosing = false }
        ConsoleSounds.shared.play(.back)
    }
    /// A look put on: the lid here, the open tray with it.
    private func wear(_ chosen: IceTrayLook) {
        guard chosen.id != lookID else { ConsoleHaptics.shared.play(.smallButton, .press); return }
        if kind == .eggCarton { eggLookID = chosen.id } else { iceLookID = chosen.id }
        ConsoleSounds.shared.play(.select)
        ConsoleHaptics.shared.play(.faceButton, .press)
        NSLog("[box] look %@, from the lid", chosen.id)
    }

    // MARK: A piece

    private struct Live { var x: Double; var y: Double; var angle: Double; var scale: Double }
    private func live(_ piece: PencilPiece, layout: IceLidLayout) -> Live {
        let p = lies(piece, layout: layout)
        var at = Live(x: Double(p.x), y: Double(p.y), angle: piece.angle, scale: piece.scale)
        if let twist, twist.id == piece.id {
            at.angle += twist.angle
            at.scale = PencilLayout.clampScale(at.scale * twist.scale)
            at.x += Double(twist.way.width)
            at.y += Double(twist.way.height)
        }
        return at
    }

    /// What of a piece takes a finger, `k` screen points to a point of its picture: about what is drawn of it
    /// (the picture's edges are its shadow's room). One of the box's things on the ice tray's lid is drawn in a
    /// cube larger than its picture (IceArt.FrozenPiece: as wide as the picture's longer side and its room):
    /// there the cube takes it.
    private func touchSize(_ piece: PencilPiece, k: Double) -> CGSize {
        let art = piece.art(in: kind)
        let w = Double(art.size.width) * k, h = Double(art.size.height) * k
        guard kind == .iceTray, piece.kind == .thing else { return CGSize(width: w * 0.78, height: h * 0.78) }
        let side = max(w, h) * IceArt.FrozenPiece.room(look.shape) * 0.92
        return CGSize(width: side, height: side)
    }

    /// What a finger does there: carries the thing, holds it for its menu, touches it.
    private func touchArea(_ piece: PencilPiece, _ size: CGSize, turned: Double, layout: IceLidLayout) -> some View {
        Color.clear
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .rotationEffect(.radians(turned))
            .modifier(drag(piece, layout: layout))
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in hold(piece) })
            .gesture(SpatialTapGesture(coordinateSpace: .named(Self.space)).onEnded { value in tap(piece, at: value.location, layout: layout) })
    }
    /// (12-22) Round a thing smaller than a finger, under all the things and the keys: the bare lid a finger's size about
    /// it takes the finger for it too (PencilBoxLid.reachView).
    @ViewBuilder private func reachView(_ piece: PencilPiece, layout: IceLidLayout) -> some View {
        let at = live(piece, layout: layout), touch = touchSize(piece, k: layout.u * at.scale), least = PencilLayout.leastTouch
        if min(Double(touch.width), Double(touch.height)) < least {
            touchArea(piece, CGSize(width: max(least, Double(touch.width)), height: max(least, Double(touch.height))), turned: at.angle, layout: layout)
                .accessibilityHidden(true)
                .position(x: at.x, y: at.y)
                .modifier(LidWay(ways: ways, id: piece.id))
        }
    }

    private func pieceView(_ piece: PencilPiece, layout: IceLidLayout) -> some View {
        let at = live(piece, layout: layout)
        let u = layout.u
        let held = carried.contains(piece.id)
        // Lifted, its shadow falls farther and softer.
        let lift = held ? 1.7 : 1.0
        let touch = touchSize(piece, k: u * at.scale)
        return ZStack {
            IceArt.FrozenPiece(piece: piece, u: u, scale: at.scale, look: look, lift: lift, played: played[piece.id], squeeze: turning == piece.id ? 0.04 : 1)
                .rotationEffect(.radians(at.angle))
                .scaleEffect(hopping == piece.id ? 1.1 : (held ? 1.04 : 1))
            touchArea(piece, touch, turned: at.angle, layout: layout)
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: piece.fullTitle(in: kind)))
                .accessibilityValue(Text(verbatim: piece.kind == .postcard ? cardWords(piece) : noteWords(piece)))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("pencil-piece-\(piece.thing?.rawValue ?? piece.tool.map { "tool-\($0.rawValue)" } ?? piece.scene.map { "postcard-\($0.rawValue)" } ?? piece.kind.rawValue)")
                .accessibilityAction(named: Text(verbatim: kind.backAction)) { store.takeOff(piece.id) }
                .accessibilityAction(named: Text("往上挪")) { store.move(piece.id, x: piece.x, y: piece.y - 0.04) }
                .accessibilityAction(named: Text("往下挪")) { store.move(piece.id, x: piece.x, y: piece.y + 0.04) }
                .accessibilityAction(named: Text("往左挪")) { store.move(piece.id, x: piece.x - 0.05, y: piece.y) }
                .accessibilityAction(named: Text("往右挪")) { store.move(piece.id, x: piece.x + 0.05, y: piece.y) }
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

    /// Where a thing lies with nothing carrying it (its middle, points of the lid).
    private func lies(_ piece: PencilPiece, layout: IceLidLayout) -> CGPoint {
        let f = layout.frame
        return CGPoint(x: Double(f.minX) + piece.x * Double(f.width), y: Double(f.minY) + piece.y * Double(f.height))
    }
    /// Where it comes to lie for a finger that brings its middle to `p`, while it is carried and once it is put down
    /// (12-22: PencilLayout.spot, in the lid's frame).
    private func spot(_ p: CGPoint, layout: IceLidLayout) -> CGPoint {
        let f = layout.frame
        let at = PencilLayout.spot(CGPoint(x: p.x - f.minX, y: p.y - f.minY), on: f.size, tall: false)
        return CGPoint(x: at.x + f.minX, y: at.y + f.minY)
    }
    private func put(_ piece: PencilPiece, at p: CGPoint, layout: IceLidLayout) {
        let f = layout.frame, to = spot(p, layout: layout)
        store.move(piece.id, x: Double(to.x - f.minX) / max(1, Double(f.width)), y: Double(to.y - f.minY) / max(1, Double(f.height)))
    }

    /// A finger carrying a thing, as on the pencil box's lid (PencilBoxLid.drag): each finger its own thing, as far as
    /// it can be put down.
    private func drag(_ piece: PencilPiece, layout: IceLidLayout) -> DragToItsEnd {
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
            ways.of[piece.id] = way(piece, PencilLayout.followed(value.translation, from: DragToItsEnd.least), layout: layout)
            if !carried.contains(piece.id) { carried.insert(piece.id) }
        }, ended: { value in
            let by = way(piece, PencilLayout.followed(value.translation, from: DragToItsEnd.least), layout: layout), from = lies(piece, layout: layout)
            carried.remove(piece.id)
            ways.of[piece.id] = nil
            put(piece, at: CGPoint(x: from.x + by.width, y: from.y + by.height), layout: layout)
            ConsoleHaptics.shared.play(.smallButton, .release)
            ConsoleSounds.shared.play(.click)
        })
    }
    private func way(_ piece: PencilPiece, _ finger: CGSize, layout: IceLidLayout) -> CGSize {
        let from = lies(piece, layout: layout)
        let to = spot(CGPoint(x: from.x + finger.width, y: from.y + finger.height), layout: layout)
        return CGSize(width: to.x - from.x, height: to.y - from.y)
    }

    /// The thing a finger at `p` is on: the topmost of what is drawn there, else a small one near it (reachView).
    private func thing(at p: CGPoint, layout: IceLidLayout) -> UUID? {
        let all = store.lid.sorted { $0.z > $1.z }
        func on(_ piece: PencilPiece, least: Double) -> Bool {
            let at = live(piece, layout: layout), touch = touchSize(piece, k: layout.u * at.scale)
            return PencilLayout.covers(p, thing: CGPoint(x: at.x, y: at.y), size: CGSize(width: max(least, Double(touch.width)), height: max(least, Double(touch.height))), turned: at.angle)
        }
        return (all.first { on($0, least: 0) } ?? all.first { on($0, least: PencilLayout.leastTouch) })?.id
    }
    /// Two fingers begin to turn a thing and change its size, as on the pencil box's lid (PencilBoxLid.twistBegins).
    private func twistBegins(_ pair: TwoFingerTurn.Fingers.Pair, layout: IceLidLayout) -> Bool {
        guard carried.isEmpty, !choosing, shown == nil else { return false }
        var round: UUID?, nearest = Double.infinity
        for piece in store.lid {
            let at = live(piece, layout: layout), size = piece.art(in: kind).size, k = layout.u * at.scale
            let far = hypot(Double(pair.middle.x) - at.x, Double(pair.middle.y) - at.y)
            if far < nearest, PencilLayout.isRound(pair.middle, thing: CGPoint(x: at.x, y: at.y), size: CGSize(width: Double(size.width) * k, height: Double(size.height) * k)) {
                round = piece.id
                nearest = far
            }
        }
        let under = (thing(at: pair.one.from, layout: layout), thing(at: pair.other.from, layout: layout))
        let last = store.lid.contains { $0.id == selected } ? selected : nil
        guard let id = PencilLayout.turned(under: under, gone: (pair.one.gone, pair.other.gone), round: round, last: last, apart: pair.apart) else { return false }
        selected = id
        menu = nil
        twist = Twist(id: id, along: id == under.0 || id == under.1 || id == round)
        return true
    }
    /// They turn it, and carry it with them if they are on it or round it.
    private func twisted(_ scale: Double, _ angle: Double, _ finger: CGSize, layout: IceLidLayout) {
        guard var now = twist, let piece = store.lid.first(where: { $0.id == now.id }) else { return }
        now.scale = scale
        now.angle = angle
        if now.along { now.way = way(piece, finger, layout: layout) }
        twist = now
    }
    /// The two fingers gone, however they went: the thing stays turned, as big and where it shows.
    private func keepTwist(layout: IceLidLayout) {
        guard let now = twist else { return }
        twist = nil
        guard let piece = store.lid.first(where: { $0.id == now.id }) else { return }
        store.set(now.id, angle: piece.angle + now.angle, scale: piece.scale * now.scale)
        guard now.way != .zero else { return }
        let from = lies(piece, layout: layout)
        put(piece, at: CGPoint(x: from.x + now.way.width, y: from.y + now.way.height), layout: layout)
    }

    /// A touch on a piece, where it was on the lid: a postcard with its back up, touched on its postcode's row or on
    /// its lines, is written on there straight away; touched anywhere else it turns over.
    private func tap(_ piece: PencilPiece, at point: CGPoint, layout: IceLidLayout) {
        selected = piece.id
        menu = nil
        switch piece.kind {
        case .photo, .note:
            withAnimation(.easeOut(duration: 0.2)) { shown = piece.id }
            ConsoleSounds.shared.play(.select)
        case .postcard:
            if piece.back == true {
                // the point on the card itself: its middle at 0, 0, turned back as the card is turned, in the lid's points
                let at = live(piece, layout: layout), size = max(0.01, layout.u * at.scale)
                let dx = Double(point.x) - at.x, dy = Double(point.y) - at.y
                let c = cos(at.angle), s = sin(at.angle)
                let onCard = CGPoint(x: (dx * c + dy * s) / size, y: (-dx * s + dy * c) / size)
                let part = PencilCard.part(at: onCard)
                if part == .postcode || part == .lines {
                    ConsoleSounds.shared.play(.select)
                    writing = .card(piece.id, part == .postcode ? .postcode : .words)
                    return
                }
            }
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
            if let play = piece.thing?.play(in: kind) {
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

    private func menuCard(_ piece: PencilPiece, layout: IceLidLayout) -> some View {
        let canvas = layout.size
        let at = live(piece, layout: layout)
        let u = max(0.85, layout.u)
        let width = min(Double(canvas.width) * 0.56, 196 * u)
        let faceUp = piece.kind == .postcard && piece.back != true
        let ownFace = faceUp && piece.ownFront == true && !piece.isMadeCard
        let own: Int = piece.kind == .postcard ? (ownFace ? 2 : 1) : (piece.kind == .photo || piece.kind == .note ? 1 : 0)
        // (12-16: each row is 40 high at least, as menuRow draws it: counted so, the card stays on the display)
        let height = Double(5 + own) * max(40, 40 * u) + 12 * u
        let reach = Double(touchSize(piece, k: layout.u * at.scale).height) * 0.54
        let below = at.y + reach + height / 2
        let y = below + height / 2 < Double(canvas.height) - 8 ? below : at.y - reach - height / 2
        let x = min(max(at.x, width / 2 + 10), Double(canvas.width) - width / 2 - 10)
        let shape = RoundedRectangle(cornerRadius: 14 * u, style: .continuous)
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
                    }
                }
            }
            menuRow(kind.backAction, symbol: "tray.and.arrow.down", u: u) { store.takeOff(piece.id); close() }
            menuRow(String(localized: "摆正"), symbol: "arrow.counterclockwise", u: u) { store.set(piece.id, angle: 0, scale: piece.scale); close() }
            menuRow(String(localized: "大一点"), symbol: "plus.magnifyingglass", u: u) { store.set(piece.id, angle: piece.angle, scale: piece.scale * 1.15) }
            menuRow(String(localized: "小一点"), symbol: "minus.magnifyingglass", u: u) { store.set(piece.id, angle: piece.angle, scale: piece.scale / 1.15) }
            menuRow(String(localized: "取消"), symbol: "xmark", u: u) { close() }
        }
        .padding(.vertical, 6 * u)
        .frame(width: width)
        .background(shape.fill(Color.white.opacity(0.97)))
        .overlay(shape.strokeBorder(shade.opacity(0.14), lineWidth: 0.5))
        .shadow(color: shade.opacity(0.18), radius: 10 * u, x: 0, y: 4 * u)
        .position(x: x, y: min(max(y, height / 2 + 8), Double(canvas.height) - height / 2 - 8))
        .transition(.opacity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pencil-menu")
    }

    private func menuRow(_ title: String, symbol: String, u: Double, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8 * u) {
                Image(systemName: symbol).font(.system(size: 14 * u, weight: .semibold)).frame(width: 20 * u).accessibilityHidden(true)
                Text(verbatim: title).font(.system(size: 15 * u, weight: .medium))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14 * u)
            .frame(maxWidth: .infinity, minHeight: max(40, 40 * u))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(IceArt.ink)
    }

    private func close() { withAnimation(.easeOut(duration: 0.15)) { menu = nil } }

    // MARK: A photo or a note up close

    @ViewBuilder private func closeUp(_ piece: PencilPiece, layout: IceLidLayout) -> some View {
        if piece.kind == .photo || piece.kind == .postcard {
            PencilPhotoSwap(piece: piece, target: piece.kind == .postcard ? .cardFront : .photo) { withAnimation(.easeOut(duration: 0.15)) { shown = nil } }
                .frame(width: layout.size.width, height: layout.size.height)
                // (12-18) one element holding its own, as the note's close look is (the identifier alone was taken
                // by every element inside: 就用这张 was no longer pencil-photo-use)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("pencil-close-up")
        } else {
            noteCloseUp(piece, layout: layout)
        }
    }

    private func noteCloseUp(_ piece: PencilPiece, layout: IceLidLayout) -> some View {
        let canvas = layout.size
        let art = piece.art
        let k = min(Double(canvas.width) * 0.86 / Double(art.size.width), Double(canvas.height) * 0.6 / Double(art.size.height))
        return ZStack {
            shade.opacity(0.28)
                .contentShape(Rectangle())
                .onTapGesture { withAnimation(.easeOut(duration: 0.15)) { shown = nil } }
            VStack(spacing: 14) {
                IceArt.Glaze(width: Double(art.size.width) * k, height: Double(art.size.height) * k, s: k) {
                    PencilPieceView(piece: piece, u: 1, scale: k, layer: .face, magnets: false)
                }
                .rotationEffect(.radians(piece.angle * 0.3))
                .contentShape(Rectangle())
                // The note itself, touched again: written on (typed, as on the pencil box's lid).
                .onTapGesture { write(piece) }
                .accessibilityElement()
                .accessibilityLabel(Text(verbatim: piece.fullTitle(in: kind)))
                .accessibilityValue(Text(verbatim: noteWords(piece)))
                .accessibilityHint(Text("点一下，打字接着写"))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("pencil-note-write")
                Text("再点一下便条，打字接着写")
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.95))
                    .shadow(color: shade.opacity(0.4), radius: 3, x: 0, y: 1)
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
    }
}

extension IceTrayLook.Shape {
    var title: String {
        switch self {
        case .square: return String(localized: "方冰")
        case .round: return String(localized: "圆冰")
        case .hexagon: return String(localized: "六角冰")
        }
    }
}

extension IceTrayLook.Tint {
    var title: String {
        switch self {
        case .clear: return String(localized: "透明")
        case .blue: return String(localized: "淡蓝")
        case .mint: return String(localized: "薄荷")
        case .pink: return String(localized: "樱粉")
        case .grey: return String(localized: "雾灰")
        }
    }
    /// Its name in a box of that kind: the ice tray's frost, or the egg carton's pulp.
    func title(in box: BoxKind) -> String {
        guard box == .eggCarton else { return title }
        switch self {
        case .clear: return String(localized: "本白")
        case .blue: return String(localized: "淡蓝")
        case .mint: return String(localized: "浅绿")
        case .pink: return String(localized: "浅粉")
        case .grey: return String(localized: "纸浆灰")
        }
    }
}

/// The ice tray's looks beside its lid, to change it there: the cubes' three shapes, each a small tray in the tint
/// worn (the one worn a little larger, a tick on it), and under them the five tints as round dots. A touch puts one
/// on at once: the lid beside it changes, what is frozen on it stays where it is. The egg carton has one shape: a
/// small carton in the colour worn, and under it its pulp's five colours.
struct IceLidLooks: View {
    var lookID: String
    var kind: BoxKind = .iceTray
    var u: Double
    /// How far over the display's foot 选好了 stands (clear of the home indicator, as the lid's keys are).
    var foot: Double
    var choose: (IceTrayLook) -> Void
    var done: () -> Void
    private static let paper = Color(red: 0.97, green: 0.97, blue: 0.98)

    var body: some View {
        let worn = IceTrayLook(id: lookID)
        GeometryReader { proxy in
            let width = max(60, Double(proxy.size.width) - 16)
            VStack(spacing: 10) {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 12) {
                        Text(verbatim: kind == .eggCarton ? String(localized: "颜色") : String(localized: "款式和颜色"))
                            .font(.system(size: 12, weight: .bold)).foregroundStyle(Self.paper.opacity(0.85))
                            .frame(maxWidth: .infinity)
                            .accessibilityAddTraits(.isHeader)
                        if kind == .eggCarton {
                            EggArt.CartonThumb(look: worn)
                                .frame(width: width, height: width * 0.56)
                        } else {
                            ForEach(IceTrayLook.Shape.allCases, id: \.self) { shape in
                                shapeKey(IceTrayLook(shape: shape, tint: worn.tint), worn: shape == worn.shape, width: width)
                            }
                        }
                        tints(worn, width: width)
                    }
                    .padding(.vertical, 6)
                }
                Button(action: done) {
                    Label("选好了", systemImage: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(Self.paper))
                }
                .buttonStyle(.plain)
                .foregroundStyle(IceArt.ink)
                .accessibilityIdentifier("pencil-looks-done")
            }
            .padding(.horizontal, 8)
            .padding(.top, 12)
            .padding(.bottom, foot)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("pencil-looks")
    }

    /// A shape: a small tray of it in the tint worn, its name under it.
    private func shapeKey(_ look: IceTrayLook, worn: Bool, width: Double) -> some View {
        Button { choose(look) } label: {
            VStack(spacing: 5) {
                IceArt.TrayThumb(look: look)
                    .frame(width: width, height: width * 0.56)
                    .overlay(alignment: .bottomTrailing) {
                        if worn {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white, IceArt.accent)
                                .padding(4)
                                .accessibilityHidden(true)
                        }
                    }
                Text(verbatim: look.shape.title)
                    .font(.system(size: 12, weight: worn ? .bold : .medium))
                    .foregroundStyle(Self.paper.opacity(worn ? 1 : 0.75))
            }
            .scaleEffect(worn ? 1 : 0.9)
            .animation(.spring(response: 0.25, dampingFraction: 0.8), value: worn)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: look.shape.title))
        .accessibilityAddTraits(worn ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("pencil-look-\(look.shape.rawValue)")
    }

    /// The five tints: round dots of each one's frost, three to a row, each a touch 44 points round.
    private func tints(_ worn: IceTrayLook, width: Double) -> some View {
        let columns = [GridItem(.adaptive(minimum: 44, maximum: 56), spacing: 2)]
        return LazyVGrid(columns: columns, spacing: 2) {
            ForEach(IceTrayLook.Tint.allCases, id: \.self) { tint in
                let on = tint == worn.tint
                let palette = IceArt.Palette(tint, in: kind)
                Button { choose(IceTrayLook(shape: worn.shape, tint: tint)) } label: {
                    Circle()
                        .fill(LinearGradient(colors: [palette.frostTop, palette.waterFoot], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 1.5))
                        .frame(width: 26, height: 26)
                        .padding(3)
                        .overlay(Circle().strokeBorder(Self.paper, lineWidth: on ? 2 : 0))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(verbatim: tint.title(in: kind)))
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
                .accessibilityIdentifier("pencil-tint-\(tint.rawValue)")
            }
        }
        .frame(width: width)
    }
}

/// The ice tray's lid as it shows, for 存为壁纸: the board in the look's tint and what is frozen on it, each at its
/// place, turn and size (no keys, no menu, nothing lifted).
struct IceLidPicture: View {
    var look: IceTrayLook
    var layout: IceLidLayout
    var pieces: [PencilPiece]
    var corner: Double
    var kind: BoxKind = .iceTray
    /// (12-16) Where an egg carton's lid ends at its foot, as it shows.
    var front: IceArt.LidFront? = nil
    var body: some View {
        let f = layout.frame
        ZStack(alignment: .topLeading) {
            IceArt.LidOutside(corner: corner, front: front)
                .frame(width: layout.size.width, height: layout.size.height)
            ForEach(pieces) { piece in
                IceArt.FrozenPiece(piece: piece, u: layout.u, scale: piece.scale, look: look)
                    .rotationEffect(.radians(piece.angle))
                    .position(x: Double(f.minX) + piece.x * Double(f.width), y: Double(f.minY) + piece.y * Double(f.height))
            }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .clipped()
        .environment(\.icePalette, IceArt.Palette(look.tint, in: kind))
        .environment(\.boxKind, kind)
        .environment(\.colorScheme, .light)
    }
}
