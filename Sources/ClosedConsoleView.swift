import SwiftUI

/// The hinge as the Duo SDK reports it (11-06): its status and angle (the
/// SDK's `DeviceHinge.angle`). The camera's tent (帐篷) is the cover in use
/// with the hinge half open. nil: no hinge, or no report yet.
@MainActor final class HingePosture: ObservableObject {
    static let shared = HingePosture()
    enum Status: String, Sendable { case closed, partiallyOpen, fullyOpen }
    /// Published only when it changes: the play view redraws on it (b33:
    /// before, every report of a fold redrew it).
    @Published private(set) var status: Status?
    /// Kept, not published: nothing is drawn from it, and a fold reports it
    /// many times.
    private(set) var angle: Double?
    /// Left half open although the system calls the hinge closed
    /// (HalfOpenRest): the cover is in use with the Duo stood up. Published
    /// only when it changes, and written to the trace; nothing is drawn
    /// from it.
    @Published private(set) var restsHalfOpen = false
    private var rest = HalfOpenRest()
    private var restCheck: Task<Void, Never>?
    private func noteRest(_ now: Bool) {
        guard now != restsHalfOpen else { return }
        restsHalfOpen = now
        let line = now ? "hinge rests half open\(angle.map { String(format: " at %.0f°", $0) } ?? "") though the system calls it closed" : "hinge no longer rests half open"
        NSLog("[hinge] %@", line)
        #if os(iOS)
        OrientationTrace.shared.event(line)
        #endif
    }
    func update(status next: Status?, angle degrees: Double?) {
        angle = degrees
        // (the SDK's angle is in degrees here; the rule reads radians)
        let time = ProcessInfo.processInfo.systemUptime
        noteRest(rest.report(closed: next == .closed, angle: degrees.map { $0 * .pi / 180 }, at: time))
        restCheck?.cancel()
        if let due = rest.due {
            restCheck = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(Int(max(0, due - time) * 1000) + 20))
                guard !Task.isCancelled, let self else { return }
                self.noteRest(self.rest.tick(at: ProcessInfo.processInfo.systemUptime))
            }
        }
        if next != nil { DeviceShape.sawHinge() }
        guard next != status else { return }
        NSLog("[hinge] %@%@", next?.rawValue ?? "none", degrees.map { String(format: " %.0f°", $0) } ?? "")
        status = next
        #if os(iOS)
        // 11-06: which display is which is learned from the hinge (the
        // iPhone Duo has three screens; CoverOrientationPolicy.screenRole).
        CoverOrientationPolicy.shared.hingeChanged()
        #endif
    }
}

/// Whether this iPhone has a hinge (an iPhone Duo), as its first report of the
/// hinge tells. Words that speak of closing the phone or of its outer display
/// are said only where they are true; a phone without a hinge gets its own.
/// (Read anywhere, written once from the hinge's report on the main actor.)
enum DeviceShape {
    nonisolated(unsafe) private(set) static var hasHinge = false
    static func sawHinge() {
        guard !hasHinge else { return }
        hasHinge = true
    }
}

/// The SDK adapter reports hardware state only. Window size is never used to
/// guess that a normal iPhone, a split window, or a rotated Duo is closed.
struct DeviceHingeObserver: ViewModifier {
    var changed: (Bool?) -> Void
    #if os(iOS) && FOLDARC_DUO_SDK
    @available(iOS 27.1, *)
    private func describe(_ hinge: DeviceHinge?) -> String {
        guard let hinge else { return "nil" }
        switch hinge.status {
        case .closed: return "closed"
        case .partiallyOpen: return "partiallyOpen"
        case .fullyOpen: return "fullyOpen"
        default: return "other"
        }
    }
    #endif
    @ViewBuilder func body(content: Content) -> some View {
        #if os(iOS) && FOLDARC_DUO_SDK
        if #available(iOS 27.1, *) {
            content.onHingeChange { previous, context in
                OrientationTrace.shared.event("swiftui onHingeChange \(describe(previous.hinge)) -> \(describe(context.hinge))")
                let status: HingePosture.Status? = context.hinge.map {
                    $0.status == .closed ? .closed : $0.status == .partiallyOpen ? .partiallyOpen : .fullyOpen
                }
                let degrees = context.hinge.map { $0.angle.degrees }
                // After this update, not inside it (b33: 924 logged ten
                // "Publishing changes from within view updates" as a report
                // came in on the half-open Duo).
                Task { @MainActor in HingePosture.shared.update(status: status, angle: degrees) }
                changed(context.hinge.map { $0.status == .closed })
            }
        } else { content }
        #else
        content
        #endif
    }
}

struct ClosedConsoleView: View {
    @Binding var finish: ShellFinish
    var fromDevice = false
    /// No "back to the library" when the library is what the lid closed over.
    var showsBack = true
    /// 铅笔盒's lid (PencilBoxLid): what was open inside was the pencil box
    /// (11-15: the cover is what goes with what is inside — the box's lid
    /// over the box, the console's shell over the console; nothing to switch).
    var lid = false
    var openPreview: () -> Void
    var close: () -> Void
    /// Round 33: on the iPhone Duo's cover, the shell's way to go on with
    /// the game there (a swipe in from the long edge with the latch, or
    /// 在外屏玩 in the pull-down); nil where there is nothing to go on with
    /// there.
    var playOnCover: (() -> Void)? = nil
    /// PS-01: the ‹ saves the game and goes back (POWER), as it says.
    var backSaves = false
    /// PS-21: software sleeps under the shell (not a program, not the library).
    var softwareAsleep = true

    @ViewState private var navigationVisible = false
    /// The line saying how to play on the cover, for a moment once the
    /// shell has been up a while untouched.
    @ViewState private var coverPlayHint = false
    /// The shell was touched since it came up (the line then stays away).
    @ViewState private var shellTouched = false
    @ViewState private var finishPickerVisible = false
    /// A colour only Pro has was touched: the picker says where Pro is.
    @ViewState private var finishLockedNote = false
    @AppStorage("foldarc.coverFlipped") private var coverFlipped = false
    private var showsLid: Bool { lid }
    /// The game can go on on the cover from here: the iPhone Duo's own
    /// cover, the console's shell (not the pencil box's lid).
    private var offersCoverPlay: Bool { fromDevice && !showsLid && playOnCover != nil }
    /// A phone's drawn lid (no hinge; the console's shell, not the pencil
    /// box's lid), in one of the drawn looks, says for a moment how it is
    /// lifted, as the Duo's cover says how to play on it: nothing on it told
    /// the way back. (复古's lid stays as it always was.)
    private var offersLidHint: Bool { !fromDevice && !showsLid && style.isDrawn }
    /// Round 33: in one of the looks the lid is the look's (机身配色 is
    /// 复古's): no colours to choose here.
    @CurrentStyle private var style
    #if os(iOS)
    @ObservedObject private var displayRole = DisplayRoleMonitor.shared
    /// How the shut iPhone Duo is held, from gravity (the camera's monitor):
    /// the line about playing on the cover is turned to read upright.
    @ObservedObject private var holdMonitor = CoverHoldMonitor.shared
    #endif
    private var hold: CoverHold {
        #if os(iOS)
        return holdMonitor.hold
        #else
        return .portrait
        #endif
    }
    /// On the hardware cover the casing appears only once the display has
    /// settled in its final orientation (see DisplayRoleMonitor.coverSettled);
    /// manual previews are always visible.
    private var coverVisible: Bool {
        #if os(iOS)
        return !fromDevice || displayRole.coverSettled
        #else
        return true
        #endif
    }
    /// The drawn lid of a phone with no hinge, held upright: seen upright
    /// (FullScreenCoverPlacement), its hinge along the display's top. Not
    /// the folding console's own cover, whose hinge is down its left side.
    private func upright(_ size: CGSize) -> Bool { !fromDevice && PhoneConsoleLayout.suits(size) }
    /// What the shell says it is: the console shut, and (PS-21) the software
    /// asleep in it where there is software.
    private var shellLabel: Text {
        let name = style.isDrawn ? style.title : finish.name
        return softwareAsleep ? Text("闭合的 \(name) 全屏掌机外壳，游戏休眠") : Text("闭合的 \(name) 全屏掌机外壳")
    }
    /// Interface rotation of the hardware display, or nil for manual previews.
    private func interfaceRotation(for size: CGSize) -> Double? {
        #if os(iOS)
        guard fromDevice else { return nil }
        return displayRole.coverRotation(for: size)
        #else
        return nil
        #endif
    }

    var body: some View {
        GeometryReader { safeProxy in
            GeometryReader { proxy in
                let safe = safeProxy.safeAreaInsets
                let cameras = DeviceFoldRegions.occlusions(proxy)
                let toolbar = FullScreenCoverPlacement.toolbar(size: proxy.size,
                    insets: ViewportInsets(top: safe.top, leading: safe.leading, bottom: safe.bottom, trailing: safe.trailing),
                    occlusions: cameras)
                ZStack(alignment: .topLeading) {
                    if showsLid {
                        // The box's lid: what is on it takes the touch; the menu
                        // comes down from the top edge only. (Round 34: in the
                        // look's own shape where it has one, BoxLid.)
                        BoxLid(flipped: coverFlipped, interfaceRotation: interfaceRotation(for: proxy.size), fillsCover: fromDevice, fromDevice: fromDevice)
                    } else {
                        // (Upright it is never turned over: its hinge is where the camera housing is.)
                        FullScreenClosedShellArtwork(finish: finish, flipped: coverFlipped && !upright(proxy.size), interfaceRotation: interfaceRotation(for: proxy.size),
                                                     upright: upright(proxy.size), housing: upright(proxy.size) ? Double(safe.top) : 0)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(shellLabel)
                            .accessibilityHidden(finishPickerVisible)
                    }
                    PullDownConsoleNavigation(isPresented: $navigationVisible, rect: toolbar,
                                              activationRect: showsLid ? CGRect(x: 0, y: 0, width: proxy.size.width, height: 56) : CGRect(origin: .zero, size: proxy.size),
                                              keepsPresented: finishPickerVisible) {
                        HStack(spacing: 8) {
                            if showsBack {
                                Button { navigationVisible = false; close() } label: {
                                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                                }.accessibilityLabel(backSaves ? Text("保存进度并回到游戏库") : Text("返回游戏库"))
                            }
                            Spacer(minLength: 0)
                            if offersCoverPlay {
                                Button { navigationVisible = false; playOnCover?() } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "play.fill").font(.system(size: 12, weight: .bold))
                                        Text("在外屏玩").font(.subheadline.weight(.semibold))
                                    }
                                    .padding(.horizontal, 10).frame(height: 44)
                                }
                                .accessibilityLabel("在外屏玩")
                                .accessibilityIdentifier("cover-play-button")
                            }
                            if showsLid || !upright(proxy.size) {
                                Button { coverFlipped.toggle(); navigationVisible = false } label: {
                                    Image(systemName: "rotate.right").frame(width: 44, height: 44)
                                }.accessibilityLabel("翻转外壳方向")
                            }
                            if !fromDevice {
                                Button { navigationVisible = false; openPreview() } label: {
                                    Image(systemName: "rectangle.expand.vertical").frame(width: 44, height: 44)
                                }.accessibilityLabel("展开掌机").accessibilityIdentifier("open-cover-preview")
                            }
                            if !showsLid && !style.isDrawn {
                                Button { finishPickerVisible = true } label: {
                                    Image(systemName: "paintpalette").frame(width: 44, height: 44)
                                }
                                .accessibilityLabel("更换机身配色：\(finish.name)")
                            }
                            Button { navigationVisible = false } label: {
                                Image(systemName: "chevron.up").frame(width: 44, height: 44)
                            }.accessibilityLabel("收起导航")
                        }.buttonStyle(.plain).foregroundStyle(.white.opacity(0.9))
                    }.accessibilityHidden(finishPickerVisible)
                    if !fromDevice && !finishPickerVisible {
                        // Lift the lid by its front edge, where the latch is
                        // (round 16): a swipe up on the lower part of the cover
                        // opens the console. iPhone Duo opens with its hinge.
                        // (On the pencil box's lid only its very foot: the
                        // rest is for what is stuck on it. The foot is all of
                        // the home indicator's place, whose swipe waits for a
                        // second one here, and 10 over it: from the very edge
                        // or a little above it, a finger high.)
                        Color.clear.frame(width: proxy.size.width, height: showsLid ? max(30, safe.bottom + 10) : proxy.size.height * 0.3)
                            .contentShape(Rectangle())
                            .gesture(DragGesture(minimumDistance: 12)
                                .onChanged { _ in shellTouched = true }
                                .onEnded { value in
                                    if value.translation.height < -40 && abs(value.translation.width) < abs(value.translation.height) { openPreview() }
                                })
                            .position(x: proxy.size.width / 2, y: showsLid ? proxy.size.height - max(30, safe.bottom + 10) / 2 : proxy.size.height * 0.85)
                            .accessibilityElement()
                            .accessibilityLabel("掀开上盖")
                            .accessibilityHint("从外壳下沿向上推")
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { openPreview() }
                    }
                    if offersLidHint && coverPlayHint && !navigationVisible && !finishPickerVisible {
                        // I-28: the cover's line, at the lid's foot over the
                        // part a swipe up lifts it from (the window's foot
                        // whichever way the phone is held: no turn).
                        CoverPlayHint(edge: CoverLatchEdge(rotation: 0, size: proxy.size), turn: 0,
                                      ink: MenuPalette.of(style)?.inkSoft ?? Color.white.opacity(0.92), shaded: !style.isDrawn, goal: "掀开上盖")
                            .allowsHitTesting(false)
                            .transition(.opacity)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("上滑，掀开上盖")
                            .accessibilityIdentifier("lid-open-hint")
                    }
                    if offersCoverPlay && !finishPickerVisible {
                        // Round 33: on the iPhone Duo the hinge opens the
                        // console; a swipe from the shell's long edge where
                        // the latch is printed (down the display's right
                        // side; the left with the shell turned over) in
                        // towards the hinge — up, with the shut console held
                        // across, the hinge on top — goes on with the game on
                        // the cover, as one started there does. The cover's
                        // window stays portrait, so the system's own edge (a
                        // swipe up there goes home) is never this one. Any
                        // other swipe here still brings the bar down, as
                        // everywhere on the shell.
                        let edge = CoverLatchEdge(rotation: FullScreenCoverPlacement.calculate(size: proxy.size, flipped: coverFlipped && !upright(proxy.size),
                                                                                                interfaceRotation: interfaceRotation(for: proxy.size),
                                                                                                upright: upright(proxy.size)).rotationDegrees,
                                                  size: proxy.size)
                        Color.clear.frame(width: edge.strip.width, height: edge.strip.height)
                            .contentShape(Rectangle())
                            .gesture(DragGesture(minimumDistance: 12)
                                .onChanged { _ in shellTouched = true }
                                .onEnded { value in
                                    if edge.isInward(value.translation) {
                                        playOnCover?()
                                    } else if ConsoleNavigationGesture.reveals(translation: value.translation, onCover: true) {
                                        withAnimation(.easeOut(duration: 0.18)) { navigationVisible = true }
                                    }
                                })
                            .position(x: edge.strip.midX, y: edge.strip.midY)
                            .accessibilityElement()
                            .accessibilityLabel("在外屏玩")
                            .accessibilityHint("从锁扣那条边往里滑")
                            .accessibilityAddTraits(.isButton)
                            .accessibilityIdentifier("cover-play-swipe")
                            .accessibilityAction { playOnCover?() }
                        if coverPlayHint && !navigationVisible {
                            let turn = CoverPlayHint.turn(hold: hold, interfaceRotation: interfaceRotation(for: proxy.size) ?? 0)
                            CoverPlayHint(edge: edge, turn: turn, ink: MenuPalette.of(style)?.inkSoft ?? Color.white.opacity(0.92), shaded: !style.isDrawn)
                                .allowsHitTesting(false)
                                .transition(.opacity)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(edge.way(seenTurned: turn).said)
                                .accessibilityIdentifier("cover-play-hint")
                        }
                    }
                    if finishPickerVisible {
                        // Keep the picker in this locked window. A system
                        // popover can acquire a different interface orientation.
                        Button { finishPickerVisible = false } label: {
                            Color.black.opacity(0.25).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel("收起配色")
                        VStack(spacing: 0) {
                            HStack {
                                Text("机身配色").font(.headline)
                                Spacer()
                                Text(finish.name).font(.caption).foregroundStyle(.white.opacity(0.7))
                                Button { finishPickerVisible = false } label: {
                                    Image(systemName: "xmark").frame(width: 44, height: 44)
                                }.accessibilityLabel("关闭配色")
                            }
                            if finishLockedNote {
                                Text("带锁的是典藏卡带的配色：打开掌机，在「系统设置 › 典藏卡带」里开通。")
                                    .font(.caption2).foregroundStyle(.white.opacity(0.8))
                                    .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                            }
                            ScrollView(.vertical, showsIndicators: false) {
                                VStack(alignment: .leading, spacing: 10) {
                                    ForEach(ShellFinish.Family.allCases) { family in
                                        Text(family.label).font(.caption2).foregroundStyle(.white.opacity(0.6))
                                        LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: 6), count: 6), alignment: .leading, spacing: 6) {
                                            ForEach(ShellFinish.finishes(in: family)) { choice in
                                                Button {
                                                    // (A colour only Pro has stays where it is.)
                                                    guard choice.isOpen else { finishLockedNote = true; return }
                                                    finish = choice
                                                    finishPickerVisible = false
                                                    navigationVisible = false
                                                } label: {
                                                    FinishSwatch(finish: choice, selected: finish == choice, size: 26).contentShape(Rectangle())
                                                        .overlay(alignment: .bottomTrailing) { if !choice.isOpen { ProLockBadge(size: 11) } }
                                                }.accessibilityLabel("机身配色：\(choice.name)")
                                                    .accessibilityValue(Text(verbatim: choice.isOpen ? "" : String(localized: "典藏卡带")))
                                                    .accessibilityAddTraits(finish == choice ? .isSelected : [])
                                            }
                                        }
                                    }
                                }.padding(.vertical, 6)
                            }.frame(maxHeight: 300)
                        }.buttonStyle(.plain).foregroundStyle(.white)
                            .padding(12).frame(width: min(270, max(0, proxy.size.width - 32)))
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20))
                            .rotationEffect(.degrees(FullScreenCoverPlacement.calculate(size: proxy.size, interfaceRotation: interfaceRotation(for: proxy.size),
                                                                                        upright: upright(proxy.size)).rotationDegrees))
                            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                    }
                }.frame(width: proxy.size.width, height: proxy.size.height).clipped()
                    .opacity(coverVisible ? 1 : 0)
                    .animation(.easeOut(duration: 0.25), value: coverVisible)
                    .task(id: coverVisible) {
                        // The shell alone first; if it has not been touched a
                        // second and a half later, the line by the latch's
                        // edge for two seconds, then the shell as it was.
                        // Gravity is read meanwhile (the line is turned to
                        // read upright as the Duo is held). I-28: a phone's
                        // lid the same, its line at its foot (no gravity:
                        // the window turns with the phone).
                        guard offersCoverPlay || offersLidHint, coverVisible else { coverPlayHint = false; return }
                        shellTouched = false
                        #if os(iOS)
                        let reads = offersCoverPlay
                        if reads { CoverHoldMonitor.shared.start() }
                        defer { if reads { CoverHoldMonitor.shared.stop() } }
                        #endif
                        try? await Task.sleep(for: .seconds(1.5))
                        guard !Task.isCancelled, !shellTouched, !navigationVisible, !finishPickerVisible else { return }
                        withAnimation(.easeOut(duration: 0.25)) { coverPlayHint = true }
                        try? await Task.sleep(for: .seconds(2))
                        withAnimation(.easeIn(duration: 0.6)) { coverPlayHint = false }
                    }
                    .background(SplashView.background)
            }.ignoresSafeArea()
        }
        .environment(\.layoutDirection, .leftToRight)
        #if os(iOS)
        // (On a phone the lid is lifted by a swipe up from its foot: the
        // home indicator's swipe waits for a second one there too.)
        .statusBarHidden().persistentSystemOverlays(.hidden).defersSystemGestures(on: fromDevice ? Edge.Set.top : [.top, .bottom])
        .onAppear { OrientationTrace.shared.event("ClosedConsoleView appeared fromDevice=\(fromDevice)") }
        .onDisappear { OrientationTrace.shared.event("ClosedConsoleView disappeared") }
        #endif
    }
}

/// Round 33: the long edge of the iPhone Duo's shell where its latch is
/// printed (the console's front edge, down the display's right side as the
/// shell is drawn on the cover; the left with the shell turned over), the
/// strip a swipe in from it starts in, and the swipe's way: from that edge in
/// towards the hinge, as a lid is lifted by its front edge (up, with the shut
/// console held across, its hinge on top). From the angle the shell's print
/// is turned by (FullScreenCoverPlacement): -90 puts the print's front edge
/// on the right, 90 on the left, 0 at the bottom, 180 at the top.
struct CoverLatchEdge: Equatable {
    enum Side: Equatable { case left, right, top, bottom }
    var side: Side
    var size: CGSize
    init(rotation: Double, size: CGSize) {
        self.size = size
        let turned = (((rotation / 90).rounded() * 90).truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360)
        switch turned {
        case 270: side = .right
        case 90: side = .left
        case 180: side = .top
        default: side = .bottom
        }
    }
    /// How far in from the display's edge the latch is printed (its notch
    /// stands 18 of the print's 440 units in from the front edge).
    var latchInset: CGFloat {
        switch side {
        case .left, .right: return size.width * 18 / 440
        case .top, .bottom: return size.height * 18 / 440
        }
    }
    /// The strip a swipe in from the edge starts in: a fifth or so of the
    /// short side wide, the long edge's middle three quarters (clear of the
    /// pull-down's top and the system's bottom edge).
    var strip: CGRect {
        let w = size.width, h = size.height
        switch side {
        case .right, .left:
            let width = min(w * 0.4, max(88, w * 0.22))
            return CGRect(x: side == .right ? w - width : 0, y: h * 0.12, width: width, height: h * 0.76)
        case .bottom, .top:
            let height = min(h * 0.4, max(88, h * 0.22))
            return CGRect(x: w * 0.12, y: side == .bottom ? h - height : 0, width: w * 0.76, height: height)
        }
    }
    /// The way in from the edge, in the window (x right, y down).
    var inward: CGVector {
        switch side {
        case .right: return CGVector(dx: -1, dy: 0)
        case .left: return CGVector(dx: 1, dy: 0)
        case .bottom: return CGVector(dx: 0, dy: -1)
        case .top: return CGVector(dx: 0, dy: 1)
        }
    }
    /// A drag in from the edge: 40 points or more that way, and more that
    /// way than across it.
    func isInward(_ t: CGSize) -> Bool {
        let along = t.width * inward.dx + t.height * inward.dy
        let across = abs(t.width * inward.dy - t.height * inward.dx)
        return along > 40 && across < along
    }
    /// The way in as a reader sees it, the line turned by `turn` degrees
    /// (clockwise) to read upright: the way in turned back by that much.
    func way(seenTurned turn: Double) -> CoverSwipeWay {
        let a = -turn * .pi / 180, dx = Double(inward.dx), dy = Double(inward.dy)
        let x = dx * cos(a) - dy * sin(a)
        let y = dx * sin(a) + dy * cos(a)
        if abs(x) > abs(y) { return x < 0 ? .left : .right }
        return y < 0 ? .up : .down
    }
}

/// Round 33: which way the swipe onto the cover goes as the reader sees it,
/// and how the line says it.
enum CoverSwipeWay: Equatable {
    case up, left, down, right
    /// The word by the arrow.
    var swipe: LocalizedStringKey {
        switch self {
        case .up: return "上滑"
        case .left: return "左滑"
        case .down: return "下滑"
        case .right: return "右滑"
        }
    }
    /// The whole line, said.
    var said: LocalizedStringKey {
        switch self {
        case .up: return "上滑，在外屏玩"
        case .left: return "左滑，在外屏玩"
        case .down: return "下滑，在外屏玩"
        case .right: return "右滑，在外屏玩"
        }
    }
    /// How far an arrow pointing up is turned (clockwise) to point this way.
    var arrowTurn: Double {
        switch self {
        case .up: return 0
        case .right: return 90
        case .down: return 180
        case .left: return -90
        }
    }
    var isAcross: Bool { self == .left || self == .right }
}

/// Round 33: the line by the latch's edge saying how to play on the cover:
/// an arrow the way the finger goes, in from the edge, and that way's word
/// (上滑, 左滑 …) over 在外屏玩, the whole turned (`turn`, degrees clockwise)
/// to read upright however the shut Duo is held; in 复古 white with a soft
/// shadow, in the looks their soft ink.
struct CoverPlayHint: View {
    var edge: CoverLatchEdge
    var turn: Double
    var ink: Color
    var shaded: Bool
    /// The words under the way's (I-28: a phone's lid says 掀开上盖).
    var goal: LocalizedStringKey = "在外屏玩"
    /// The turn that reads upright: against the way the Duo is held (from
    /// gravity), less the window's own turn on the display.
    static func turn(hold: CoverHold, interfaceRotation: Double) -> Double {
        var t = (-hold.degrees - interfaceRotation).truncatingRemainder(dividingBy: 360)
        if t <= -180 { t += 360 }
        if t > 180 { t -= 360 }
        return t
    }
    var body: some View {
        let way = edge.way(seenTurned: turn)
        let words = VStack(alignment: way.isAcross ? .center : .trailing, spacing: 1) {
            Text(way.swipe).font(.footnote.weight(.semibold))
            Text(goal).font(.caption)
        }
        .multilineTextAlignment(way.isAcross ? .center : .trailing)
        .fixedSize()
        let arrow = CoverPlayArrow().stroke(ink, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            .frame(width: 10, height: 56)
            .rotationEffect(.degrees(way.arrowTurn))
        let w = edge.size.width, h = edge.size.height
        // The line's middle, in from the edge past the latch.
        let reach = edge.latchInset + 50
        let at: CGPoint = {
            switch edge.side {
            case .right: return CGPoint(x: w - reach, y: h / 2)
            case .left: return CGPoint(x: reach, y: h / 2)
            case .bottom: return CGPoint(x: w / 2, y: h - reach)
            case .top: return CGPoint(x: w / 2, y: reach)
            }
        }()
        Group {
            if way.isAcross {
                VStack(spacing: 6) { arrow.frame(width: 56, height: 10); words }
            } else {
                HStack(alignment: .center, spacing: 8) { words; arrow }
            }
        }
        .fixedSize()
        .foregroundStyle(ink)
        .shadow(color: .black.opacity(shaded ? 0.45 : 0), radius: 2, y: 1)
        .rotationEffect(.degrees(turn))
        .position(at)
        .frame(width: w, height: h)
    }
}

/// An arrow pointing up: a line with its head, in the frame it is given.
struct CoverPlayArrow: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let head = min(rect.width * 0.5, 6)
        p.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
        p.move(to: CGPoint(x: rect.midX - head, y: rect.minY + head))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX + head, y: rect.minY + head))
        return p
    }
}

/// Adapt the casing to the display, keeping lettering and lenses undistorted.
struct FullScreenClosedShellArtwork: View {
    var finish: ShellFinish
    var flipped = false
    var interfaceRotation: Double? = nil
    /// A phone with no hinge: the lid seen upright, its hinge along the top.
    var upright = false
    /// There, the height of the camera housing at the display's top (the
    /// safe area's): the hinge's barrel is as deep, and the housing is its
    /// middle knuckle.
    var housing = 0.0
    /// Round 33: the lid in the look in use (复古: the casing in its
    /// 机身配色, as it was first drawn).
    @CurrentStyle private var style
    var body: some View {
        GeometryReader { proxy in
            let placement = FullScreenCoverPlacement.calculate(size: proxy.size, flipped: flipped, interfaceRotation: interfaceRotation, upright: upright)
            face(size: placement.canvasSize).frame(width: placement.canvasSize.width, height: placement.canvasSize.height)
                .rotationEffect(.degrees(placement.rotationDegrees))
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                // Screen changes can carry an implicit rotation transaction.
                // Snap the printed casing to its new hardware coordinates.
                .transaction { $0.animation = nil }
                #if os(iOS)
                .onChange(of: placement, initial: true) { _, value in
                    OrientationTrace.shared.event("cover placement viewport=\(Int(proxy.size.width))x\(Int(proxy.size.height)) canvas=\(Int(value.canvasSize.width))x\(Int(value.canvasSize.height)) rotation=\(Int(value.rotationDegrees)) theta=\(interfaceRotation.map { String(Int($0)) } ?? "nil")")
                }
                #endif
        }.background(style.ground ?? finish.base).allowsHitTesting(false)
    }
    @ViewBuilder private func face(size: CGSize) -> some View {
        if style.isDrawn { drawnFace(size: size) } else { retroFace(size: size) }
    }
    /// The same hinge, wordmark, cameras, latch and light in one of the
    /// looks, on its body; nothing along the edges (the display's rounded
    /// corners would cut it).
    private func drawnFace(size: CGSize) -> some View {
        let w = size.width, h = size.height
        let unit = upright ? min(w / 440, h / 760) : min(w / 760, h / 440)
        let deep = CGFloat(housing > 0 ? housing + 6 : 0)
        let hingeHeight = upright ? max(21 * unit, deep) : max(8, 21 * unit)
        let ink = style.ink ?? Color.black
        let lens = max(8, 15 * unit)
        let front = h - max(10, 21 * unit)
        return ZStack {
            StyleBody(style: style, part: .whole)
            // The hinge along the top edge, as long as the lid.
            StyleHingeBarrel(style: style)
                .frame(width: w - max(8, 16 * unit), height: hingeHeight)
                .position(x: w / 2, y: hingeHeight / 2)
            // The name, once, in the middle; 彩铅 puts its four pencils
            // under it, as under A B X Y.
            VStack(spacing: max(8, 14 * unit)) {
                lidName(unit: unit, ink: ink)
                if style == .pencil {
                    HStack(spacing: max(5, 9 * unit)) {
                        ForEach([PadButton.x, .y, .a, .b], id: \.self) { key in
                            if let pencil = key.pencil {
                                PencilPatch(color: pencil.colour, turn: pencil.turn)
                                    .frame(width: max(8, 13 * unit), height: max(8, 13 * unit))
                            }
                        }
                    }
                }
            }
            .position(x: w / 2, y: h / 2)
            // The outer cameras, the recording light's place between them.
            ForEach([0.39, 0.61], id: \.self) { fraction in
                StyleLens(style: style).frame(width: lens, height: lens).position(x: w * fraction, y: front)
            }
            Circle().fill(ink.opacity(0.3)).frame(width: max(2, 4 * unit), height: max(2, 4 * unit))
                .position(x: w * 0.5, y: front)
            // The latch: a short line at the front edge.
            Capsule().fill(ink.opacity(style == .pencil ? 0.55 : 0.16))
                .frame(width: 72 * unit, height: max(1.5, (style == .pencil ? 2 : 3) * unit))
                .position(x: w / 2, y: h - 4)
            // (Upright on a phone the display's corner is round: the light a little in from it.)
            LED(color: .cyan).scaleEffect(max(0.6, unit * 0.9)).position(x: w * (upright ? 0.8 : 0.9), y: h - (upright ? 9 : 5))
        }
    }
    @ViewBuilder private func lidName(unit: Double, ink: Color) -> some View {
        let size = max(13, 22 * unit)
        switch style {
        case .white, .retro:
            Text("ZERO").font(.system(size: size, design: .serif)).tracking(size * 0.32).foregroundStyle(ink)
        case .pencil:
            Text("ZERO").font(.system(size: size, weight: .bold)).tracking(size * 0.3).foregroundStyle(ink.opacity(0.88))
        case .glass:
            Text("ZERO").font(.system(size: size, weight: .semibold)).tracking(size * 0.3).foregroundStyle(ink.opacity(0.78))
        }
    }
    private func retroFace(size: CGSize) -> some View {
        let w = size.width, h = size.height
        // (An upright lid is the same print stood on its short side: the
        // lettering and the lenses keep their size.)
        let unit = upright ? min(w / 440, h / 760) : min(w / 760, h / 440)
        // Upright on a phone, the barrel is as deep as the camera housing
        // and a little more: the housing sits in it, between its seams.
        let deep = CGFloat(housing > 0 ? housing + 6 : 0)
        let hingeHeight = upright ? max(21 * unit, deep) : max(8, 21 * unit)
        return ZStack {
            FullScreenShellSurface(finish: finish, cover: true)
            if !finish.isLight {
                // Glossy lid: one thin, sharper reflection streak on top of the
                // broad sheen the surface already carries.
                GlossSweep(strength: finish.isTranslucent ? 0.22 : 0.15, center: 0.44, width: 0.07, angle: -34)
            }
            // Hinge barrel along the top edge: lit cylinder, knuckle seams,
            // and a shadow where the lid meets it.
            ZStack {
                LinearGradient(stops: [.init(color: finish.dark, location: 0), .init(color: finish.shade, location: 0.14),
                                      .init(color: finish.light, location: 0.36), .init(color: finish.base, location: 0.55),
                                      .init(color: finish.shade, location: 0.8), .init(color: finish.dark, location: 1)],
                               startPoint: .top, endPoint: .bottom)
                GlossSweep(strength: finish.isLight ? 0.18 : 0.12, center: 0.5, width: 0.5, angle: 0)
                VStack(spacing: 0) { Spacer(minLength: 0); Rectangle().fill(.black.opacity(0.55)).frame(height: 1) }
            }
            .frame(width: w, height: hingeHeight)
            // (Upright on a phone the barrel's sheen is kept to the barrel:
            // GlossSweep draws a square 1.6 diagonals across, which covers a
            // cover seen on its side whole but ends part way down an upright
            // lid, where its lower edge drew a line across the lid.)
            .clipShape(Rectangle().inset(by: upright ? 0 : -4 * max(w, h)))
            .position(x: w / 2, y: hingeHeight / 2)
            // (Upright on a phone the middle knuckle is a little wider: its
            // seams clear a camera housing that reaches the display's top.)
            ForEach(upright ? [0.08, 0.27, 0.73, 0.92] : [0.08, 0.3, 0.7, 0.92], id: \.self) { fraction in
                Rectangle().fill(.black.opacity(0.6)).frame(width: 1.2, height: hingeHeight)
                    .overlay(alignment: .trailing) { Rectangle().fill(.white.opacity(0.22)).frame(width: 0.6).offset(x: 0.9) }
                    .position(x: w * fraction, y: hingeHeight / 2)
            }
            // Soft shadow the barrel casts onto the lid.
            LinearGradient(colors: [.black.opacity(0.28), .clear], startPoint: .top, endPoint: .bottom)
                .frame(height: max(4, 9 * unit)).position(x: w / 2, y: hingeHeight + max(2, 4.5 * unit))
            if finish == .retro {
                RoundedRectangle(cornerRadius: 8).fill(RetroHardwareInk.panel)
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.black.opacity(0.1), lineWidth: 0.6))
                    .frame(width: w * 0.84, height: h * 0.39).position(x: w * 0.5, y: h * 0.32)
                VStack(alignment: .leading, spacing: 7 * unit) {
                    Text("ZERO").font(.system(size: max(16, 30 * unit), weight: .heavy, design: .rounded)).tracking(2)
                    Text("FOLDING HANDHELD").font(.system(size: max(6, 11 * unit), design: .monospaced))
                    Rectangle().fill(.white.opacity(0.2)).frame(width: w * 0.42, height: 2)
                }.foregroundStyle(RetroHardwareInk.print).position(x: w * 0.44, y: h * 0.32)
                // FoldArc's own mark where the printed power/reset switches
                // and cartridge slot were until round 15o.
                RetroArcMark(unit: unit).frame(width: w * 0.48, height: h * 0.15).position(x: w * 0.5, y: h * 0.7)
                HStack(spacing: 4 * unit) {
                    ForEach(0..<4) { _ in
                        Capsule().fill(RetroHardwareInk.capsule).frame(width: 10 * unit, height: 21 * unit)
                    }
                }.rotationEffect(.degrees(-30)).position(x: w * 0.88, y: h * 0.15)
                HStack(spacing: 4 * unit) {
                    ForEach(0..<10) { _ in Rectangle().fill(finish.dark.opacity(0.65)).frame(width: max(1, unit), height: 26 * unit) }
                }.position(x: w * 0.84, y: h * 0.88)
                VStack(alignment: .leading, spacing: 2 * unit) {
                    Text("ZERO").font(.system(size: max(8, 12 * unit), weight: .heavy)).italic()
                    Text("TWO SCREENS · ONE FOLD").font(.system(size: max(4, 5 * unit), weight: .semibold))
                }.foregroundStyle(RetroHardwareInk.ink).position(x: w * 0.2, y: h * 0.87)
                Rectangle().fill(RetroHardwareInk.ink.opacity(0.8)).frame(width: 21 * unit, height: max(2, 4 * unit))
                    .position(x: w * 0.79, y: h * 0.9)
            } else {
                // Debossed wordmark: a dark impression with a light lower edge.
                ZStack {
                    Text("ZERO").font(.system(size: max(11, 18 * unit), weight: .medium, design: .rounded)).tracking(5)
                        .foregroundStyle(.white.opacity(finish.isLight ? 0.9 : 0.16)).offset(y: 0.8)
                    Text("ZERO").font(.system(size: max(11, 18 * unit), weight: .medium, design: .rounded)).tracking(5)
                        .foregroundStyle(.black.opacity(finish.isLight ? 0.28 : 0.45))
                }
            }
            // Outer cameras with the recording LED between them.
            ForEach([0.39, 0.61], id: \.self) { fraction in
                coverLens(diameter: max(5, 12 * unit)).position(x: w * fraction, y: h - max(9, 19 * unit))
            }
            Circle().fill(Color(white: 0.05)).frame(width: max(2, 4 * unit), height: max(2, 4 * unit))
                .overlay(Circle().strokeBorder(.white.opacity(0.12), lineWidth: 0.6))
                .position(x: w * 0.5, y: h - max(9, 19 * unit))
            // Latch notch at the front edge and the power light.
            Capsule().fill(Color(white: 0.02)).frame(width: 72 * unit, height: max(2, 3 * unit))
                .overlay(Capsule().strokeBorder(LinearGradient(colors: [.black, .white.opacity(0.25)], startPoint: .top, endPoint: .bottom), lineWidth: 0.6))
                .position(x: w / 2, y: h - 4)
            // (Upright on a phone the display's corner is round: the light a little in from it.)
            LED(color: .cyan).scaleEffect(max(0.6, unit * 0.9)).position(x: w * (upright ? 0.8 : 0.9), y: h - (upright ? 9 : 5))
        }
    }
    private func coverLens(diameter: Double) -> some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [finish.light.opacity(0.7), finish.dark], startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().fill(.black).padding(diameter * 0.1)
            Circle().fill(RadialGradient(colors: [Color(red: 0.14, green: 0.27, blue: 0.38), Color(red: 0.03, green: 0.07, blue: 0.11), .black],
                                         center: UnitPoint(x: 0.42, y: 0.4), startRadius: 0, endRadius: diameter * 0.38)).padding(diameter * 0.2)
            Circle().fill(.white.opacity(0.5)).frame(width: diameter * 0.16).offset(x: -diameter * 0.16, y: -diameter * 0.17)
            Circle().fill(.white.opacity(0.18)).frame(width: diameter * 0.08).offset(x: diameter * 0.14, y: diameter * 0.16)
            Circle().strokeBorder(.white.opacity(0.14), lineWidth: 0.8).padding(diameter * 0.1)
        }.frame(width: diameter, height: diameter)
    }
}

/// Zero's mark on the retro grey lid, moulded: a dark groove with a light
/// lower edge, like the debossed wordmark on the other finishes. 11-07:
/// half of the app icon's ring (MenuArcMark), no longer an arc with a dot;
/// as wide as the frame allows (twice its height at most), standing on the
/// frame's foot in the middle. `unit` scales the lip.
struct RetroArcMark: View {
    var unit: Double
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let outer = min(w, 2 * h) / 2
            let band = max(1.5, 2 * outer * MenuArcMark.band)
            let arc = MenuArcMark.path(centre: CGPoint(x: w / 2, y: h), outer: outer, band: band)
            let lip = max(1, 1.2 * unit)
            ZStack {
                arc.stroke(.white.opacity(0.45), style: StrokeStyle(lineWidth: band, lineCap: .butt)).offset(y: lip)
                arc.stroke(RetroHardwareInk.groove, style: StrokeStyle(lineWidth: band, lineCap: .butt))
            }
        }
    }
}

/// Rebuilt from the official closed-lid photos: hinge at the rear, two outer
/// camera lenses on the front edge, a layered rim and subdued lacquer sheen.
/// The retro grey print is FoldArc's own artwork: wordmark, arc mark and four
/// grey capsules (round 15o removed the console-top switches and the red strip).
struct ClosedShellArtwork: View {
    var finish: ShellFinish
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 46)
                .fill(LinearGradient(colors: [finish.dark, .black, finish.dark], startPoint: .top, endPoint: .bottom))
                .frame(width: 760, height: 418).offset(y: 10)
                .shadow(color: .black.opacity(0.65), radius: 22, y: 18)
            RoundedRectangle(cornerRadius: 44)
                .fill(finish.dark).frame(width: 758, height: 406).offset(y: 12)
                .overlay { RoundedRectangle(cornerRadius: 44).strokeBorder(.white.opacity(0.13), lineWidth: 1).frame(width: 758, height: 406).offset(y: 12) }
            RoundedRectangle(cornerRadius: 41)
                .fill(LinearGradient(stops: [
                    .init(color: finish.light, location: 0), .init(color: finish.light.opacity(0.9), location: 0.35),
                    .init(color: finish.dark, location: 1)
                ], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 754, height: 390).offset(y: 6)
                .overlay { RoundedRectangle(cornerRadius: 41).strokeBorder(.white.opacity(finish.isLight ? 0.5 : 0.3), lineWidth: 2).frame(width: 754, height: 390).offset(y: 6) }
                .overlay { RoundedRectangle(cornerRadius: 37).strokeBorder(.black.opacity(0.22), lineWidth: 1).frame(width: 738, height: 374).offset(y: 6) }
            if finish == .retro { retroPrint }
            else {
                Text("ZERO").font(.system(size: 15, weight: .medium, design: .rounded)).tracking(5)
                    .foregroundStyle(finish.ink.opacity(0.24)).position(x: 380, y: 216)
                RoundedRectangle(cornerRadius: 36)
                    .fill(LinearGradient(stops: [.init(color: .white.opacity(0.15), location: 0), .init(color: .clear, location: 0.48), .init(color: .clear, location: 1)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 730, height: 360).offset(y: 5)
            }
            RoundedRectangle(cornerRadius: 14)
                .fill(LinearGradient(colors: [finish.dark, finish.light, finish.dark], startPoint: .top, endPoint: .bottom))
                .frame(width: 742, height: 32).position(x: 380, y: 22)
                .overlay {
                    HStack { seam; Spacer(); seam; Spacer().frame(width: 420); seam; Spacer(); seam }
                        .frame(width: 690).position(x: 380, y: 22)
                }
            ForEach([296.0, 464.0], id: \.self) { x in
                Circle().fill(Color(white: 0.055)).frame(width: 12, height: 12)
                    .overlay(Circle().strokeBorder(finish.light.opacity(0.4), lineWidth: 1.5))
                    .overlay(Circle().fill(Color(red: 0.035, green: 0.11, blue: 0.14)).frame(width: 6))
                    .overlay(Circle().fill(.white.opacity(0.28)).frame(width: 2).offset(x: -1, y: -1))
                    .position(x: x, y: 403)
            }
            Capsule().fill(.black.opacity(0.65)).frame(width: 72, height: 4).position(x: 380, y: 422)
            Capsule().fill(.cyan.opacity(0.7)).frame(width: 4, height: 7).position(x: 681, y: 423)
        }.frame(width: 760, height: 440).allowsHitTesting(false).accessibilityHidden(true)
    }
    private var seam: some View { Rectangle().fill(.black.opacity(0.55)).frame(width: 2, height: 30) }
    private var retroPrint: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12).fill(Color(white: 0.39)).frame(width: 638, height: 184).position(x: 380, y: 158)
            VStack(alignment: .leading, spacing: 7) {
                Text("ZERO").font(.system(size: 24, weight: .heavy, design: .rounded)).tracking(2)
                Text("FOLDING HANDHELD").font(.system(size: 9, weight: .medium, design: .monospaced)).tracking(1)
                HStack(spacing: 5) {
                    ForEach(0..<19) { _ in Rectangle().fill(.white.opacity(0.22)).frame(width: 17, height: 2) }
                }.padding(.top, 14)
            }.foregroundStyle(Color(white: 0.8)).position(x: 323, y: 164)
            RetroArcMark(unit: 1).frame(width: 300, height: 66).position(x: 380, y: 306)
            HStack(spacing: 5) {
                ForEach(0..<4) { _ in
                    Capsule().fill(Color(white: 0.34)).frame(width: 10, height: 21)
                }
            }.rotationEffect(.degrees(-30)).position(x: 654, y: 76)
            Text("TWO SCREENS · ONE FOLD").font(.system(size: 10, weight: .bold, design: .monospaced)).tracking(1)
                .foregroundStyle(Color(white: 0.34)).position(x: 171, y: 374)
            Rectangle().fill(Color(white: 0.34)).frame(width: 24, height: 6).position(x: 651, y: 371)
        }
    }
}
