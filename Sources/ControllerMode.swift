import SwiftUI

/// 手柄模式 (round 16; it replaces 大按键): the two screens with every 3DS
/// control around them at a size thumbs can hit — Circle Pad, cross, A B X Y,
/// C Stick, L ZL R ZR, START, SELECT, HOME, POWER, the 3D slider and the
/// microphone. Nothing scrolls; the same controls as the drawn console, so
/// every game can be played (大按键 had no START, SELECT, Circle Pad or C Stick).
struct ControllerModeView: View {
    @ObservedObject var session: DemoSession
    var finish: ShellFinish
    /// Round 31: a two-tone finish's outer colour (kept for the callers; the
    /// controller is drawn in the faces' colour, edge to edge: a rim round
    /// the edge was cut off by the display's rounded corners, 11-01).
    var outer: ShellFinish? = nil
    var brightness: Double
    var haptics: Bool
    var showHome: () -> Void
    var showPower: () -> Void
    /// Round 31: TV模式 — the iPhone is the controller; while a TV is
    /// connected its upper screen is on the TV and the iPhone says so there.
    var tv = false
    /// b41: TV模式's 选电视, before a
    /// TV is connected and while one is.
    var chooseTV: (() -> Void)? = nil
    /// A menu drawn in the LCDs instead of the game (the HOME menu, round 17).
    @Environment(\.screenOverlay) private var screenOverlay
    @ObservedObject private var tvOutput = TVOutput.shared
    /// Round 31 (接手柄自动换模式): with a controller connected its keys are
    /// the console's, and the screens take the room.
    @ObservedObject private var pads = GameControllerInput.shared
    /// On the iPhone Duo's cover (a game started there; CoverPlayLayout).
    var cover = false
    /// 11-07 沉浸模式: with a controller connected, the game's two
    /// screens alone on black (immersiveLayout); PlayView keeps 手柄模式 up
    /// while there is none.
    var immersive = false
    /// 掌机模式 on an iPhone with no hinge, held upright: the console drawn
    /// for a phone (PhoneConsoleLayout) — its lid's glass, the hinge, both
    /// screens across the display and the keys under them — instead of the
    /// folding console's two halves pressed onto one tall display. Its own
    /// keys stay with a controller connected too (the mode is the user's).
    var console = false
    /// The render tool's crease (a Mac reports no fold), and its controller
    /// (none is connected there).
    var previewFold: CGRect? = nil
    var previewPad = false
    /// 沉浸模式 up: chosen, and a controller there to play it.
    private var showsImmersive: Bool { immersive && (pads.padName != nil || previewPad) }
    /// 沉浸模式: HOME and POWER shown for a moment after a touch on the black.
    @State private var immersiveKeys = false
    @State private var immersiveKeysTask: Task<Void, Never>?
    /// 手柄样式: the one chosen for each place (ControllerSkin), and the
    /// render tool's own.
    @AppStorage(ControllerSkin.Place.upright.key) private var uprightSkin = ControllerSkin.classic.rawValue
    @AppStorage(ControllerSkin.Place.cover.key) private var coverSkin = ControllerSkin.classic.rawValue
    @AppStorage(ControllerSkin.Place.across.key) private var acrossSkin = ControllerSkin.classic.rawValue
    var previewSkin: ControllerSkin? = nil
    /// 11-07: the render tool's book (BookPlayLayout, which
    /// the app draws with the Duo half folded), and the safe area a render is
    /// drawn with (it has none).
    var previewBook = false
    var previewInsets: EdgeInsets? = nil
    /// 12-02 放大: the way of holding this is drawn 放大 for — the screens
    /// as large as they go, the keys round them (DuoBigLayout,
    /// CoverPlayLayout.big, PhoneBigLayout); nil: the console as it is drawn.
    var big: BigScreens? = nil
    /// (For the whole numbers of pixels 放大 draws the screens at.)
    @Environment(\.displayScale) private var displayScale
    /// An iPad's arrangements cross-fade as a window passes what one needs; not with 减弱动态效果.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The 放大 host's (ScreenZoomHost): handed on only to the layouts that
    /// have a 放大 (coverPlay, phonePlay, duoBig), so a touch on the upper
    /// screen of any other brings up no key.
    @Environment(\.screenZoomReveal) private var zoomReveal
    /// And the key's own state and press, for the layouts that draw it
    /// (coverPlay, phonePlay: ScreenZoomKeySlot).
    @Environment(\.screenZoomControl) private var zoomControl
    /// 11-07: held
    /// across on the iPhone Duo and half folded like a book, BookPlayLayout;
    /// flat, the layout before (level now: AcrossPlayLayout, GamepadRows).
    /// The hinge holds its new state 0.3 s before the keys move (as the
    /// handheld's hinge does, DuoConsoleView).
    @ObservedObject private var hingePosture = HingePosture.shared
    @State private var halfFolded = false
    @State private var halfFoldSet = false
    /// Round 33: the look in use. Its ink and print are the casing's; the
    /// first drawing keeps the shell's own.
    @CurrentStyle private var style
    private var ink: Color { style.ink ?? finish.ink }
    private var legend: Color { style.legend ?? finish.ink }

    var body: some View {
        // The casing runs edge to edge; the controls keep out of the system's
        // areas. Insets come from the outer reader: inside ignoresSafeArea()
        // a reader reports none (as in DuoConsoleView).
        GeometryReader { safeProxy in
            GeometryReader { proxy in
                let size = proxy.size
                let safe = previewInsets ?? safeProxy.safeAreaInsets
                // An iPad's window with the room (PadLayouts.swift); nil everywhere else.
                let ipad = showsImmersive ? nil : PadLayoutGate.playLayout(size: size, insets: safe, previewFold: previewFold,
                                                                            proxy: proxy, displayScale: Double(displayScale))
                // (On an iPad the window's controls take its top leading corner: the layouts drawn
                // before start under them. Anywhere else the safe area as it is.)
                let insets = PadLayoutGate.underWindowControls(safe, proxy: proxy)
                // 掌机模式 upright: the phone's console (on an iPad only where it fits).
                let phoneUp = console && size.height > size.width * 1.1 && PadLayoutGate.phoneConsoleFits(size: size, insets: insets)
                // (Which of them is drawn on an iPad: the change fades, 0.2 s; nil on a phone.)
                let arrangement: PadArrangement? = PadLayoutGate.allowed ? (ipad != nil ? .tablet : (phoneUp ? .phone : .other)) : nil
                // 12-05: each way of laying the controller is its own AnyView.
                // As one view type, all of them together made the longest type
                // name the Swift runtime resolves (about 4 KB, its parts nested
                // deep), and resolving it took most of a phone's 1 MB main-thread
                // stack; now only the type of the one that is drawn is resolved,
                // when it is drawn. The same views, in the same places.
                ZStack {
                    if showsImmersive {
                        AnyView(immersiveLayout(size: size, insets: insets, fold: DeviceFoldRegions.read(proxy)?.division ?? previewFold))
                    } else {
                        FullScreenShellSurface(finish: finish)
                    }
                    if showsImmersive {
                        EmptyView()
                    } else if big == .duoHand, let fold = previewFold ?? DeviceFoldRegions.read(proxy)?.division, fold.width > fold.height {
                        AnyView(duoBig(DuoBigLayout.calculate(size: size, fold: fold, top: insets.top, bottom: insets.bottom,
                                                              leading: insets.leading, trailing: insets.trailing, displayScale: displayScale)))
                    } else if console, let ipad {
                        // 掌机模式 on an iPad: the console laid out for its window.
                        AnyView(iPadConsole(ipad))
                    } else if phoneUp {
                        AnyView(phonePlay(size: size, insets: insets))
                    } else if let name = pads.padName, previewSkin == nil {
                        AnyView(padLayout(size: size, insets: insets, name: name, fold: previewFold ?? DeviceFoldRegions.read(proxy)?.division))
                    } else if cover {
                        AnyView(coverPlay(size: size, insets: insets, cameras: DeviceFoldRegions.occlusions(proxy)))
                    } else if size.width > size.height * 1.1 {
                        AnyView(across(size: size, insets: insets, fold: previewFold ?? DeviceFoldRegions.read(proxy)?.division, ipad: ipad))
                    } else {
                        switch skin(.upright) {
                        case .classic: AnyView(portrait(size: size, insets: insets))
                        case .handheld: AnyView(handheldPortrait(size: size, insets: insets))
                        case .soft: AnyView(softPortrait(size: size, insets: insets).environment(\.controlLook, .soft(finish)))
                        }
                    }
                }
                .environment(\.screenZoomReveal, nil)
                .environment(\.screenZoomControl, nil)
                .frame(width: size.width, height: size.height)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: arrangement)
                // Which way the controller is laid, for VoiceOver and the UI
                // tests (11-07: the style button that said it is gone).
                .overlay(alignment: .topLeading) {
                    if console, !showsImmersive, let ipad {
                        // (The iPad's console: its own mark, and which way it is laid.)
                        Color.clear.frame(width: 2, height: 2)
                            .accessibilityElement()
                            .accessibilityLabel("掌机模式")
                            .accessibilityValue(ipad.wide ? ControllerSkin.Place.across.title : ControllerSkin.Place.upright.title)
                            .accessibilityIdentifier("ipad-console")
                    } else if phoneUp, !showsImmersive {
                        // (掌机模式's own mark: not 手柄模式's, which says how the controller is laid.)
                        Color.clear.frame(width: 2, height: 2)
                            .accessibilityElement()
                            .accessibilityLabel("掌机模式")
                            .accessibilityIdentifier("phone-console")
                    } else if !showsImmersive && previewSkin == nil && big != .duoHand {
                        Color.clear.frame(width: 2, height: 2)
                            .accessibilityElement()
                            .accessibilityLabel("手柄模式")
                            .accessibilityValue(cover ? ControllerSkin.Place.cover.title : (size.width > size.height * 1.1 ? ControllerSkin.Place.across.title : ControllerSkin.Place.upright.title))
                            .accessibilityIdentifier("controller-skin")
                    }
                }
            }
            .ignoresSafeArea()
        }
        .foregroundStyle(ink)
        .environment(\.layoutDirection, .leftToRight)
        .task(id: hingePosture.status == .partiallyOpen) {
            // At once when the view appears; after that once the hinge has
            // held still 0.3 s (a fold near the threshold does not flicker).
            let half = hingePosture.status == .partiallyOpen
            if halfFoldSet { try? await Task.sleep(nanoseconds: 300_000_000) }
            guard !Task.isCancelled else { return }
            let first = !halfFoldSet
            halfFoldSet = true
            guard first || halfFolded != half else { return }
            withAnimation(first ? nil : .easeOut(duration: 0.25)) { halfFolded = half }
            if !first { NSLog("[controller] %@", half ? "half folded: a screen on each page (book)" : "flat: the screens in the middle") }
        }
    }

    // MARK: Layouts

    private func portrait(size: CGSize, insets: EdgeInsets) -> some View {
        let usable = CGSize(width: size.width - insets.leading - insets.trailing, height: size.height - insets.top - insets.bottom)
        // Three columns that always fit the width: sticks and cross on the
        // left, START/SELECT/HOME in the middle, C Stick and A B X Y right.
        let width = usable.width - 28
        let left = width * 0.34, right = width * 0.40, middle = width - left - right
        // (On an iPad the keys as the iPad's console has them, A B X Y 64 and the cross 148: thumbs'
        // sizes, the rest of the room to the screens, which are then at whole pixels: screens(width:).)
        let tablet = PadLayoutGate.allowed
        let keyCap: CGFloat = tablet ? CGFloat(PadPlayLayout.keySize) : 70
        let crossCap: CGFloat = tablet ? 148 : 156
        let key = min(keyCap, right / 3.05)
        let cross = min(crossCap, left)
        let pad = min(132, left * 0.9)
        let controls = 40 + 10 + max(pad + 14 + cross, 40 + 8 + key * 3.05, 190)
        // The screens take the rest (top 5:3, bottom 4:3 at 0.8 of its width:
        // 1.2 × width high in all); controls sit at the bottom, under the thumbs.
        // 32 points each side keep room for the 3D slider beside the top screen.
        // (On an iPad, the frames' own heights: PadScreens.stackedWidth.)
        let screenWidth: Double = tablet
            ? max(160, PadScreens.stackedWidth(room: CGSize(width: usable.width - 88, height: usable.height - controls - 36)))
            : Double(max(160, min(usable.width - 88, (usable.height - controls - 36) / 1.2)))
        return VStack(spacing: 10) {
            screens(width: screenWidth)
            Spacer(minLength: 0)
            shoulders.padding(.horizontal, 14)
            HStack(alignment: .top, spacing: 0) {
                VStack(spacing: 14) {
                    circlePad(pad)
                    DirectionPad(changed: session.setDirections, haptics: haptics).frame(width: cross, height: cross)
                }.frame(width: left)
                VStack(spacing: 6) {
                    startKey(width: middle)
                    selectKey(width: middle)
                    homeButton.padding(.top, 6)
                    // (HOME just over them: touched downward, where the
                    // column ends above the taller one beside it.)
                    HStack(spacing: 6) {
                        MicHole(ink: finish.ink, haptics: haptics, blowing: session.micBlowing, touchAbove: 0, touchBelow: 14) { session.setMicBlowing($0) }
                        powerKey(above: 0, below: 10)
                    }
                }.frame(width: middle)
                VStack(spacing: 8) {
                    cStick.frame(maxWidth: .infinity, alignment: .leading).padding(.leading, key * 0.2)
                    abxy(key: key)
                }.frame(width: right)
            }
            .padding(.horizontal, 14)
        }
        .padding(.top, insets.top + 6).padding(.bottom, insets.bottom + 10)
        .padding(.leading, insets.leading).padding(.trailing, insets.trailing)
    }

    /// 掌机模式 on an iPhone with no hinge, upright (PhoneConsoleLayout): one
    /// tall handheld on the whole display. The lid's glass from the display's
    /// top down to the hinge, the camera housing in it where a console has
    /// its camera, the upper screen across it; the hinge; the casing below
    /// with the touch screen, the sliders either side of it, and the keys
    /// where the thumbs are. The display's own corners round it off.
    private func phoneConsole(_ p: PhoneConsoleLayout) -> some View {
        ZStack(alignment: .topLeading) {
            Group {
                if style.isDrawn {
                    // Round 33: one body from the display's top to its
                    // foot, a line where the console folds.
                    StyleFoldLine(style: style)
                        .frame(width: p.hinge.width, height: p.hinge.height)
                        .position(x: p.hinge.midX, y: p.hinge.midY)
                        .allowsHitTesting(false)
                } else {
                    FullScreenShellSurface(finish: finish, upper: true)
                        .frame(width: p.lid.width, height: p.lid.height)
                        .clipped()
                        .position(x: p.lid.midX, y: p.lid.midY)
                    // The hinge's barrel in the casing's outer colour, a shadow
                    // line where the lid and the casing meet it.
                    ZStack {
                        HingeBarrel(finish: outer ?? finish)
                        VStack(spacing: 0) {
                            Rectangle().fill(.black.opacity(0.5)).frame(height: 1)
                            Spacer(minLength: 0)
                            Rectangle().fill(.black.opacity(0.6)).frame(height: 1)
                        }
                    }
                    .frame(width: p.hinge.width, height: p.hinge.height)
                    .position(x: p.hinge.midX, y: p.hinge.midY)
                    .allowsHitTesting(false)
                }
                upperScreen(width: p.upper.width).position(x: p.upper.midX, y: p.upper.midY)
                lowerScreen(width: p.lower.width).position(x: p.lower.midX, y: p.lower.midY)
                VolumeSlider(ink: finish.ink, haptics: haptics)
                    .scaleEffect(0.82).position(x: p.volume.midX, y: p.volume.midY)
                DepthSlider(depth: Binding(get: { session.depth3D }, set: { session.setDepth3D($0) }), ink: finish.ink, haptics: haptics)
                    .scaleEffect(0.82).position(x: p.depth.midX, y: p.depth.midY)
            }
            Group {
                // (Each takes a touch 44 points tall: 2 of the 8 points of shell above it and 2 of the 8 below.)
                ShoulderControl(key: .l, haptics: haptics, press: session.press, width: p.l.width, height: p.l.height, touchHeight: 44).position(x: p.l.midX, y: p.l.midY)
                ShoulderControl(key: .zl, haptics: haptics, press: session.press, width: p.zl.width, height: p.zl.height, touchHeight: 44).position(x: p.zl.midX, y: p.zl.midY)
                ShoulderControl(key: .zr, haptics: haptics, press: session.press, width: p.zr.width, height: p.zr.height, touchHeight: 44).position(x: p.zr.midX, y: p.zr.midY)
                ShoulderControl(key: .r, haptics: haptics, press: session.press, width: p.r.width, height: p.r.height, touchHeight: 44).position(x: p.r.midX, y: p.r.midY)
                ConsoleName(style: style, ink: finish.ink)
                    .frame(width: p.logo.width, height: p.logo.height)
                    .position(x: p.logo.midX, y: p.logo.midY)
                    .allowsHitTesting(false).accessibilityHidden(true)
                circlePad(p.pad.width).position(x: p.pad.midX, y: p.pad.midY)
                DirectionPad(changed: session.setDirections, haptics: haptics).frame(width: p.cross.width, height: p.cross.height)
                    .position(x: p.cross.midX, y: p.cross.midY)
            }
            Group {
                startKey(width: p.start.width).position(x: p.start.midX, y: p.start.midY)
                selectKey(width: p.select.width).position(x: p.select.midX, y: p.select.midY)
                cStick.position(x: p.cStick.midX, y: p.cStick.midY)
                homeKey(width: p.home.width).position(x: p.home.midX, y: p.home.midY)
                abxy(key: p.key).position(x: p.abxy.midX, y: p.abxy.midY)
                MicHole(ink: finish.ink, haptics: haptics, blowing: session.micBlowing) { session.setMicBlowing($0) }
                    .position(x: p.mic.midX, y: p.mic.midY)
                powerButton.position(x: p.power.midX, y: p.power.midY)
                PhoneConsoleLights(paused: session.paused)
                    .position(x: p.lights.midX, y: p.lights.midY)
            }
        }
        .frame(width: p.size.width, height: p.size.height)
        .preference(key: LowerScreenWidthKey.self, value: p.lower.width)
        .preference(key: PhoneConsoleScreensKey.self, value: true)
    }

    /// 经典 held across: the screens in the middle, the keys either side —
    /// level and even where the display is high enough (AcrossPlayLayout:
    /// the iPhone Duo, 11-07), else as before (a phone on its side).
    /// An iPad's window with the room: the iPad's console (PadPlayLayout) in its place.
    @ViewBuilder private func landscape(size: CGSize, insets: EdgeInsets, ipad: PadPlayLayout? = nil) -> some View {
        // (Each its own AnyView, as the layouts in body.)
        if let ipad, ipad.wide {
            AnyView(iPadConsole(ipad))
        } else {
            let level = AcrossPlayLayout.calculate(size: size, top: insets.top, bottom: insets.bottom, leading: insets.leading, trailing: insets.trailing)
            if level.fits { AnyView(levelLandscape(level)) } else { AnyView(compactLandscape(size: size, insets: insets)) }
        }
    }

    private func levelLandscape(_ a: AcrossPlayLayout) -> some View {
        ZStack(alignment: .topLeading) {
            Group {
                // The two screens (and the sliders beside the upper one) in the middle of the display.
                screens(width: a.upper.width).position(x: a.upper.midX, y: (a.upper.minY + a.lower.maxY) / 2)
                shoulder(.l).position(x: a.l.midX, y: a.l.midY)
                shoulder(.zl).position(x: a.zl.midX, y: a.zl.midY)
                shoulder(.zr).position(x: a.zr.midX, y: a.zr.midY)
                shoulder(.r).position(x: a.r.midX, y: a.r.midY)
                circlePad(a.pad.width).position(x: a.pad.midX, y: a.pad.midY)
                DirectionPad(changed: session.setDirections, haptics: haptics).frame(width: a.cross.width, height: a.cross.height)
                    .position(x: a.cross.midX, y: a.cross.midY)
            }
            Group {
                cStick.position(x: a.cStick.midX, y: a.cStick.midY)
                abxy(key: a.key).position(x: a.abxy.midX, y: a.abxy.midY)
                VStack(spacing: 2) { startKey(width: a.startSelect.width); selectKey(width: a.startSelect.width) }
                    .position(x: a.startSelect.midX, y: a.startSelect.midY)
                homeKey(width: a.home.width).position(x: a.home.midX, y: a.home.midY)
                MicHole(ink: finish.ink, haptics: haptics, blowing: session.micBlowing) { session.setMicBlowing($0) }
                    .position(x: a.mic.midX, y: a.mic.midY)
                powerButton.position(x: a.power.midX, y: a.power.midY)
            }
        }
        .frame(width: a.size.width, height: a.size.height)
    }

    private func compactLandscape(size: CGSize, insets: EdgeInsets) -> some View {
        let usable = CGSize(width: size.width - insets.leading - insets.trailing, height: size.height - insets.top - insets.bottom)
        let screenWidth = min(usable.width * 0.46, (usable.height - 12) / 1.2)
        let key = min(64, usable.height * 0.16)
        let cross = min(140, usable.height * 0.36)
        let pad = min(118, usable.height * 0.3)
        return HStack(alignment: .center, spacing: 10) {
            VStack(spacing: 12) {
                HStack(spacing: 8) { shoulder(.l); shoulder(.zl) }
                circlePad(pad)
                DirectionPad(changed: session.setDirections, haptics: haptics).frame(width: cross, height: cross)
            }
            Spacer(minLength: 4)
            screens(width: screenWidth)
            Spacer(minLength: 4)
            VStack(spacing: 10) {
                HStack(spacing: 8) { shoulder(.zr); shoulder(.r) }
                HStack(alignment: .top, spacing: 10) {
                    cStick
                    abxy(key: key)
                }
                HStack(alignment: .center, spacing: 12) {
                    VStack(spacing: 2) { startKey(width: 112); selectKey(width: 112) }
                    homeButton
                }
                // (SELECT's touch comes down to 4 over the microphone.)
                HStack(spacing: 14) { MicHole(ink: finish.ink, haptics: haptics, blowing: session.micBlowing, touchAbove: 3, touchBelow: 11) { session.setMicBlowing($0) }; powerButton }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, insets.top + 8).padding(.bottom, insets.bottom + 8)
        .padding(.leading, insets.leading).padding(.trailing, insets.trailing)
    }

    /// Held across, in the style chosen for it: on the iPhone Duo half folded
    /// (the crease down the middle), a screen on each page (BookPlayLayout) —
    /// TV模式 too.
    @ViewBuilder private func across(size: CGSize, insets: EdgeInsets, fold: CGRect?, ipad: PadPlayLayout? = nil) -> some View {
        // (Each its own AnyView, as the layouts in body.)
        if let fold, fold.height > fold.width, previewBook || halfFolded {
            let style = skin(.across)
            AnyView(bookLayout(size: size, insets: insets, fold: fold, sizes: style == .classic ? .classic : .gamepad, soft: style == .soft))
        } else {
            switch skin(.across) {
            case .classic: AnyView(landscape(size: size, insets: insets, ipad: ipad))
            case .handheld: AnyView(gamepad(size: size, insets: insets, soft: false))
            case .soft: AnyView(gamepad(size: size, insets: insets, soft: true).environment(\.controlLook, .soft(finish)))
            }
        }
    }

    /// The iPhone Duo held like a book and half folded (BookPlayLayout): a
    /// screen on each page, the controls under them level row by row,
    /// nothing on the crease.
    private func bookLayout(size: CGSize, insets: EdgeInsets, fold: CGRect, sizes: BookPlayLayout.Sizes, soft: Bool) -> some View {
        let b = BookPlayLayout.calculate(size: size, fold: fold, top: insets.top, bottom: insets.bottom,
                                         leading: insets.leading, trailing: insets.trailing, sizes: sizes)
        return ZStack(alignment: .topLeading) {
            Group {
                upperScreen(width: b.upper.width).position(x: b.upper.midX, y: b.upper.midY)
                lowerScreen(width: b.lower.width).position(x: b.lower.midX, y: b.lower.midY)
                ShoulderControl(key: .l, haptics: haptics, press: session.press, width: b.l.width, height: b.l.height).position(x: b.l.midX, y: b.l.midY)
                ShoulderControl(key: .zl, haptics: haptics, press: session.press, width: b.zl.width, height: b.zl.height).position(x: b.zl.midX, y: b.zl.midY)
                ShoulderControl(key: .zr, haptics: haptics, press: session.press, width: b.zr.width, height: b.zr.height).position(x: b.zr.midX, y: b.zr.midY)
                ShoulderControl(key: .r, haptics: haptics, press: session.press, width: b.r.width, height: b.r.height).position(x: b.r.midX, y: b.r.midY)
                DepthSlider(depth: Binding(get: { session.depth3D }, set: { session.setDepth3D($0) }), ink: finish.ink, haptics: haptics)
                    .scaleEffect(0.82).position(x: b.depth.midX, y: b.depth.midY)
                VolumeSlider(ink: finish.ink, haptics: haptics)
                    .scaleEffect(0.82).position(x: b.volume.midX, y: b.volume.midY)
            }
            Group {
                circlePad(b.pad.width).position(x: b.pad.midX, y: b.pad.midY)
                DirectionPad(changed: session.setDirections, haptics: haptics).frame(width: b.cross.width, height: b.cross.height)
                    .position(x: b.cross.midX, y: b.cross.midY)
                cStick.position(x: b.cStick.midX, y: b.cStick.midY)
                abxy(key: b.key).position(x: b.abxy.midX, y: b.abxy.midY)
                // (B's foot about 6 over START.)
                VStack(spacing: 2) { startKey(width: b.startSelect.width, above: 6); selectKey(width: b.startSelect.width) }
                    .position(x: b.startSelect.midX, y: b.startSelect.midY)
                MicHole(ink: finish.ink, haptics: haptics, blowing: session.micBlowing) { session.setMicBlowing($0) }
                    .position(x: b.mic.midX, y: b.mic.midY)
                powerButton.position(x: b.power.midX, y: b.power.midY)
                Group { if soft { softHomeKey } else { homeButton } }.position(x: b.home.midX, y: b.home.midY)
            }
        }
        .frame(width: size.width, height: size.height)
        .preference(key: LowerScreenWidthKey.self, value: b.lower.width)
        .environment(\.controlLook, soft ? .soft(finish) : .hardware)
        .accessibilityIdentifier("book-play")
    }

    // MARK: 手柄样式

    /// The style chosen for `place` (the render tool's, if it gives one).
    private func skin(_ place: ControllerSkin.Place) -> ControllerSkin {
        if let previewSkin { return previewSkin }
        let raw: String
        switch place {
        case .upright: raw = uprightSkin
        case .cover: raw = coverSkin
        case .across: raw = acrossSkin
        }
        return ControllerSkin(rawValue: raw) ?? .classic
    }
    // (11-07: the style is chosen in 主题 › 手柄样式 now — not by a button here.)

    /// 掌机 (upright): the upper screen, the hinge with L ZL | ZR R on it, the
    /// touch screen; under it the Circle Pad over the cross on the left, the
    /// C Stick and A B X Y on the right with START and SELECT under them, as
    /// a handheld's lower half has them; HOME in the middle of the foot.
    private func handheldPortrait(size: CGSize, insets: EdgeInsets) -> some View {
        let usable = CGSize(width: size.width - insets.leading - insets.trailing, height: size.height - insets.top - insets.bottom)
        let width = usable.width - 28
        let key = min(64, width * 0.155)
        let cluster = key * 3.05
        let pad = min(120, width * 0.31)
        let cross = min(128, width * 0.33)
        let hinge = 34.0
        let left = pad + 12 + cross
        let right = 40 + 4 + cluster + 8 + 72
        let foot = 58.0
        let controls = max(left, right) + 10 + foot
        let screenWidth = max(160, min(usable.width - 88, (usable.height - controls - hinge - 28) / 1.2))
        return VStack(spacing: 0) {
            upperWithSliders(width: screenWidth)
            HingeShoulderKeys(finish: outer ?? finish, haptics: haptics, press: session.press)
                .frame(width: min(usable.width - 12, screenWidth + 96), height: hinge)
                .padding(.vertical, 6)
            lowerScreen(width: screenWidth * 0.8)
                .preference(key: LowerScreenWidthKey.self, value: screenWidth * 0.8)
            Spacer(minLength: 8)
            HStack(alignment: .top, spacing: 0) {
                VStack(spacing: 12) {
                    circlePad(pad)
                    DirectionPad(changed: session.setDirections, haptics: haptics).frame(width: cross, height: cross)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 4) {
                    cStick.frame(width: cluster, alignment: .leading)
                    abxy(key: key)
                    VStack(alignment: .leading, spacing: 0) {
                        // (B is 4 over it.)
                        startKey(width: 96, above: 4)
                        selectKey(width: 96)
                    }
                    .frame(width: cluster, alignment: .trailing)
                }
            }
            .padding(.horizontal, 14)
            HStack(alignment: .center, spacing: 10) {
                MicHole(ink: finish.ink, haptics: haptics, blowing: session.micBlowing) { session.setMicBlowing($0) }
                Spacer(minLength: 0)
                homeButton
                Spacer(minLength: 0)
                // (SELECT's touch can come down to just over it.)
                powerKey(above: 2, below: 8)
            }
            .frame(height: foot)
            .padding(.horizontal, 14)
        }
        .padding(.top, insets.top + 6).padding(.bottom, insets.bottom + 6)
        .padding(.leading, insets.leading).padding(.trailing, insets.trailing)
    }

    /// 圆润 (upright; the pink skin, FoldArc's own drawing): the two
    /// screens, the touch screen as wide as the upper one, L ZL and ZR R
    /// hanging under its two lower corners; a large Circle Pad over the
    /// cross on the left, A B X Y on the right; along the foot a row of small
    /// round keys — HOME, START, SELECT — and POWER.
    private func softPortrait(size: CGSize, insets: EdgeInsets) -> some View {
        let usable = CGSize(width: size.width - insets.leading - insets.trailing, height: size.height - insets.top - insets.bottom)
        let width = usable.width - 28
        let key = min(66, width * 0.16)
        let cluster = key * 3.05
        let pad = min(118, width * 0.3)
        let cross = min(138, width * 0.35)
        let tabs = 36.0
        let foot = 48.0
        let controls = tabs + 8 + max(pad + 10 + cross, 40 + cluster) + 8 + foot
        // The upper screen 5:3, the touch screen 4:3 as wide: 1.35 × width.
        let screenWidth = max(160, min(usable.width - 80, (usable.height - controls - 20) / 1.35))
        let tabWidth = min(78, screenWidth * 0.23)
        return VStack(spacing: 0) {
            upperWithSliders(width: screenWidth)
            lowerScreen(width: screenWidth)
                .preference(key: LowerScreenWidthKey.self, value: screenWidth)
                .padding(.top, 8)
            // The shoulder keys hang from the touch screen's lower edge.
            HStack(spacing: 3) {
                ShoulderControl(key: .l, haptics: haptics, press: session.press, width: tabWidth, height: tabs, hanging: true)
                ShoulderControl(key: .zl, haptics: haptics, press: session.press, width: tabWidth * 0.72, height: tabs - 6, hanging: true)
                Spacer(minLength: 4)
                ShoulderControl(key: .zr, haptics: haptics, press: session.press, width: tabWidth * 0.72, height: tabs - 6, hanging: true)
                ShoulderControl(key: .r, haptics: haptics, press: session.press, width: tabWidth, height: tabs, hanging: true)
            }
            .frame(width: screenWidth, height: tabs, alignment: .top)
            Spacer(minLength: 8)
            HStack(alignment: .center, spacing: 0) {
                VStack(spacing: 10) {
                    circlePad(pad)
                    DirectionPad(changed: session.setDirections, haptics: haptics).frame(width: cross, height: cross)
                }
                Spacer(minLength: 8)
                VStack(alignment: .leading, spacing: 0) {
                    cStick
                    abxy(key: key)
                }
            }
            .padding(.horizontal, 16)
            Spacer(minLength: 8)
            HStack(alignment: .center, spacing: 0) {
                softHomeKey
                Spacer(minLength: 4)
                startKey(width: 84)
                Spacer(minLength: 4)
                selectKey(width: 88)
                Spacer(minLength: 4)
                powerButton
            }
            .frame(height: foot)
            .padding(.horizontal, 16)
            .overlay(alignment: .topLeading) {
                // (Over HOME's corner already: no more touch round it.)
                MicHole(ink: finish.ink, haptics: haptics, blowing: session.micBlowing, touchAbove: 0, touchBelow: 0) { session.setMicBlowing($0) }
                    .scaleEffect(0.9).offset(x: 6, y: -24)
            }
        }
        .padding(.top, insets.top + 6).padding(.bottom, insets.bottom + 4)
        .padding(.leading, insets.leading).padding(.trailing, insets.trailing)
    }

    /// 手柄 / 圆润 (across: TV模式, or a phone on its side): a gamepad round
    /// the touch screen — L ZL, the Circle Pad and the cross on the left; ZR
    /// R, the C Stick and A B X Y on the right; SELECT, HOME, START under the
    /// touch screen. With the picture on a TV the upper screen is not shown
    /// here, and the touch screen takes its room.
    private func gamepad(size: CGSize, insets: EdgeInsets, soft: Bool) -> some View {
        let usable = CGSize(width: size.width - insets.leading - insets.trailing, height: size.height - insets.top - insets.bottom)
        let onTV = tv && tvOutput.display != nil
        let column = min(usable.width * 0.27, usable.height * 0.95)
        var key = min(68, usable.height * 0.17, column / 3.1)
        var pad = min(126, usable.height * 0.32, column * 0.78)
        var cross = min(144, usable.height * 0.36, column * 0.86)
        let row = 46.0
        let middle = usable.width - 2 * column - 32
        let screensHeight = usable.height - row - 22
        // Upper 5:3 over lower 4:3 at 0.8 of its width (1.2 × the upper's
        // width high), or the touch screen alone.
        let lowerWidth = onTV ? min(middle, screensHeight / 0.75) : min(middle * 0.8, screensHeight / 1.2 * 0.8)
        // 11-07: the Circle Pad level with A B X Y where there is room.
        let rows = GamepadRows.calculate(height: usable.height - 12, pad: pad, cross: cross, cluster: key * 3.05)
        if rows == nil {
            // Stacked instead: each column no taller than the height there
            // is. (On a 6.1-inch iPhone held across the left one — shoulder
            // keys, Circle Pad, cross, microphone, five gaps of 10 — was 16
            // taller, and the shoulder keys ran over the display's top edge.)
            let room = usable.height - 12
            let left = room - (GamepadRows.shoulders + 30 + 4 + 50)
            if pad + cross > left { let k = max(0.6, left / (pad + cross)); pad *= k; cross *= k }
            let right = room - (GamepadRows.shoulders + 40 + 34 + 4 + 50)
            if key * 3.05 > right { key = max(key * 0.6, right / 3.05) }
        }
        return HStack(alignment: .center, spacing: 16) {
            gamepadLeft(column: column, pad: pad, cross: cross, rows: rows)
            VStack(spacing: 6) {
                if !onTV {
                    upperScreen(width: lowerWidth / 0.8)
                        .overlay(alignment: .trailing) {
                            // clear of the screen's frame (at 30 its "3D" touched it)
                            DepthSlider(depth: Binding(get: { session.depth3D }, set: { session.setDepth3D($0) }), ink: finish.ink, haptics: haptics)
                                .scaleEffect(0.7).offset(x: 40)
                        }
                        .overlay(alignment: .leading) {
                            // and the volume slider on the other side, as the other styles have it
                            VolumeSlider(ink: finish.ink, haptics: haptics)
                                .scaleEffect(0.7).offset(x: -36)
                        }
                }
                lowerScreen(width: lowerWidth)
                    .preference(key: LowerScreenWidthKey.self, value: lowerWidth)
                HStack(spacing: 8) {
                    selectKey(width: 90)
                    if soft { softHomeKey } else { homeButton }
                    startKey(width: 84)
                    if onTV, chooseTV != nil { chooseTVButton(overScreen: false) }
                }
                .frame(height: row)
            }
            .frame(width: middle)
            gamepadRight(column: column, key: key, rows: rows)
        }
        .padding(.horizontal, 10)
        .padding(.top, insets.top + 6).padding(.bottom, insets.bottom + 6)
        .padding(.leading, insets.leading).padding(.trailing, insets.trailing)
    }

    /// 手柄 / 圆润's left column: L ZL, the Circle Pad over the cross, the
    /// microphone at the foot; with `rows`, the Circle Pad level with A B X Y.
    @ViewBuilder private func gamepadLeft(column: Double, pad: Double, cross: Double, rows: GamepadRows?) -> some View {
        let shoulders = HStack(spacing: 6) {
            ShoulderControl(key: .l, haptics: haptics, press: session.press, width: column * 0.5 - 4, height: 38)
            ShoulderControl(key: .zl, haptics: haptics, press: session.press, width: column * 0.4 - 4, height: 34)
        }
        if let rows {
            VStack(spacing: 0) {
                shoulders.frame(height: GamepadRows.shoulders)
                Color.clear.frame(height: rows.overPad)
                circlePad(pad)
                Color.clear.frame(height: GamepadRows.gap)
                DirectionPad(changed: session.setDirections, haptics: haptics).frame(width: cross, height: cross)
                Spacer(minLength: 0)
                MicHole(ink: finish.ink, haptics: haptics, blowing: session.micBlowing) { session.setMicBlowing($0) }
                    .frame(height: GamepadRows.foot)
            }
            .frame(width: column)
        } else {
            VStack(spacing: 10) {
                shoulders
                Spacer(minLength: 2)
                circlePad(pad)
                DirectionPad(changed: session.setDirections, haptics: haptics).frame(width: cross, height: cross)
                Spacer(minLength: 2)
                MicHole(ink: finish.ink, haptics: haptics, blowing: session.micBlowing) { session.setMicBlowing($0) }
            }
            .frame(width: column)
        }
    }

    /// 手柄 / 圆润's right column: ZR R, the C Stick over A B X Y, POWER at
    /// the foot.
    @ViewBuilder private func gamepadRight(column: Double, key: Double, rows: GamepadRows?) -> some View {
        let shoulders = HStack(spacing: 6) {
            ShoulderControl(key: .zr, haptics: haptics, press: session.press, width: column * 0.4 - 4, height: 34)
            ShoulderControl(key: .r, haptics: haptics, press: session.press, width: column * 0.5 - 4, height: 38)
        }
        if let rows {
            VStack(spacing: 0) {
                shoulders.frame(height: GamepadRows.shoulders)
                Color.clear.frame(height: rows.overStick)
                cStick.frame(width: key * 3.05, alignment: .leading)
                Color.clear.frame(height: GamepadRows.gap)
                abxy(key: key)
                Spacer(minLength: 0)
                powerButton
            }
            .frame(width: column)
        } else {
            VStack(spacing: 10) {
                shoulders
                Spacer(minLength: 2)
                cStick.frame(width: key * 3.05, alignment: .leading)
                abxy(key: key)
                Spacer(minLength: 2)
                powerButton
            }
            .frame(width: column)
        }
    }

    /// The upper screen with the volume and 3D sliders beside it.
    private func upperWithSliders(width: Double) -> some View {
        upperScreen(width: width)
            .overlay(alignment: .trailing) {
                DepthSlider(depth: Binding(get: { session.depth3D }, set: { session.setDepth3D($0) }), ink: finish.ink, haptics: haptics)
                    .scaleEffect(0.82).offset(x: 34)
            }
            .overlay(alignment: .leading) {
                VolumeSlider(ink: finish.ink, haptics: haptics)
                    .scaleEffect(0.82).offset(x: -34)
            }
    }

    /// 圆润's HOME: a small round key of the casing's plastic, named
    /// (round 33: in one of the looks, that look's HOME).
    @ViewBuilder private var softHomeKey: some View {
        if style.isDrawn {
            homeKey()
        } else {
            Button(action: showHome) {
                HStack(spacing: 7) {
                    SoftKeyFace(shape: Circle(), finish: finish, held: false).frame(width: 28, height: 28)
                        .overlay(Image(systemName: "house.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(Color.white.opacity(finish.isLight ? 0.95 : 0.7)))
                    SoftLetters(text: "HOME", finish: finish, size: 12)
                }
                .frame(minWidth: 80, minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(HardwareButtonStyle(part: .homeButton, haptics: haptics))
            .accessibilityLabel(session.homeKeyLabel)
        }
    }

    // MARK: 沉浸模式 (11-07)

    /// 沉浸模式: the game's two screens on black and nothing else — no
    /// casing, no keys, no frames; the controller plays (its HOME opens the
    /// menu). The display is cut in two halves — either side of the fold
    /// where there is one (a Duo's crease: the screens are never on it), else
    /// of the middle — the upper screen as big as its half allows (5:3), the
    /// touch screen in the other (4:3), both drawn toward the middle as a
    /// console has them: upright one over the other, across side by side.
    /// A touch on the black shows HOME and POWER along the top for a few
    /// seconds (a controller whose HOME the system keeps).
    private func immersiveLayout(size: CGSize, insets: EdgeInsets, fold: CGRect?) -> some View {
        let safe = CGRect(x: insets.leading, y: insets.top,
                          width: max(0, size.width - insets.leading - insets.trailing), height: max(0, size.height - insets.top - insets.bottom))
        let halves = ImmersiveLayout.halves(of: safe, fold: fold)
        let fitUpper = ImmersiveLayout.fit(aspect: 5.0 / 3.0, in: halves.first, toward: halves.across ? .trailing : .bottom)
        let fitLower = ImmersiveLayout.fit(aspect: 4.0 / 3.0, in: halves.second, toward: halves.across ? .leading : .top)
        // (On an iPad at whole pixels, each against the edge toward the other; elsewhere as fitted.)
        let snap = PadLayoutGate.allowed, scale = Double(displayScale)
        let upper = snap ? PadScreens.bare(fitUpper, native: CGSize(width: 400, height: 240), alongX: halves.across, edge: 1, displayScale: scale) : fitUpper
        let lower = snap ? PadScreens.bare(fitLower, native: CGSize(width: 320, height: 240), alongX: halves.across, edge: 0, displayScale: scale) : fitLower
        return ZStack(alignment: .topLeading) {
            Color.black
                .contentShape(Rectangle())
                .onTapGesture { showImmersiveKeys() }
                .accessibilityHidden(true)
            upperScreen(width: upper.width, bare: true)
                .position(x: upper.midX, y: upper.midY)
            lowerScreen(width: lower.width, bare: true)
                .position(x: lower.midX, y: lower.midY)
                .preference(key: LowerScreenWidthKey.self, value: lower.width)
            // Along the top: black in every one of the layouts (the upper
            // screen hugs the middle), over neither screen (b72 put them at
            // the foot, over the touch screen on the Duo's cover).
            immersiveKeyRow
                .opacity(immersiveKeys ? 1 : 0)
                .allowsHitTesting(immersiveKeys)
                .position(x: size.width / 2, y: insets.top + 26)
        }
        .frame(width: size.width, height: size.height)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("immersive-screens")
        .accessibilityValue(halves.across ? "左右" : "上下")
    }
    /// HOME and POWER, small, light on the black (VoiceOver always has them).
    private var immersiveKeyRow: some View {
        HStack(spacing: 14) {
            Button(action: showHome) {
                Label("HOME", systemImage: "house.fill").font(.system(size: 13, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 14).frame(height: 36)
                    .background(Capsule().fill(Color.white.opacity(0.16)))
            }
            .accessibilityLabel(session.homeKeyLabel)
            .accessibilityIdentifier("immersive-home")
            Button(action: showPower) {
                Image(systemName: "power").font(.system(size: 13, weight: .semibold))
                    .frame(width: 44, height: 36)
                    .background(Capsule().fill(Color.white.opacity(0.16)))
            }
            .accessibilityLabel(session.powerKeyLabel)
        }
        .foregroundStyle(.white.opacity(0.85))
        .buttonStyle(MenuPressStyle())
    }
    private func showImmersiveKeys() {
        withAnimation(.easeOut(duration: 0.2)) { immersiveKeys = true }
        immersiveKeysTask?.cancel()
        immersiveKeysTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.3)) { immersiveKeys = false }
        }
    }

    /// A controller connected (round 31): the two screens as big as the
    /// display allows, HOME and POWER under them, the controller named; on
    /// a Duo held across and half folded, a screen on each page.
    @ViewBuilder private func padLayout(size: CGSize, insets: EdgeInsets, name: String, fold: CGRect?) -> some View {
        // (Each its own AnyView, as the layouts in body.)
        if let fold, fold.height > fold.width, size.width > size.height * 1.1, halfFolded || previewBook {
            AnyView(padBook(size: size, insets: insets, name: name, fold: fold))
        } else {
            AnyView(padStack(size: size, insets: insets, name: name))
        }
    }
    private static let padBarHeight = 58.0
    private func padStack(size: CGSize, insets: EdgeInsets, name: String) -> some View {
        let usable = CGSize(width: size.width - insets.leading - insets.trailing, height: size.height - insets.top - insets.bottom)
        let bar = Self.padBarHeight
        // The screens: 5:3 over 4:3 at 0.8 of its width, 1.2 × width high,
        // 32 points each side for the sliders beside the upper one.
        // (On an iPad, the frames' own heights and the stack's gaps and margins: PadScreens.stackedWidth.)
        let screenWidth: Double = PadLayoutGate.allowed
            ? max(160, PadScreens.stackedWidth(room: CGSize(width: usable.width - 88, height: usable.height - bar - 50)))
            : Double(max(160, min(usable.width - 88, (usable.height - bar - 40) / 1.2)))
        return VStack(spacing: 12) {
            Spacer(minLength: 0)
            screens(width: screenWidth)
            Spacer(minLength: 0)
            padBar(name: name).frame(height: bar)
        }
        .padding(.top, insets.top + 6).padding(.bottom, insets.bottom + 8)
        .padding(.leading, insets.leading).padding(.trailing, insets.trailing)
    }
    /// Half folded: the upper screen on the left page, the touch screen on
    /// the right (each as big as its page allows, against the crease, as
    /// 沉浸模式 lays them), the controller's name, HOME and POWER under the
    /// touch screen.
    private func padBook(size: CGSize, insets: EdgeInsets, name: String, fold: CGRect) -> some View {
        let bar = Self.padBarHeight
        let safe = CGRect(x: insets.leading, y: insets.top, width: max(0, size.width - insets.leading - insets.trailing),
                          height: max(0, size.height - insets.top - insets.bottom - bar - 8))
        let halves = ImmersiveLayout.halves(of: safe, fold: fold)
        let upper = ImmersiveLayout.fit(aspect: 5.0 / 3.0, in: halves.first, toward: .trailing)
        let lower = ImmersiveLayout.fit(aspect: 4.0 / 3.0, in: halves.second, toward: .leading)
        return ZStack(alignment: .topLeading) {
            upperScreen(width: upper.width).position(x: upper.midX, y: upper.midY)
            lowerScreen(width: lower.width).position(x: lower.midX, y: lower.midY)
                .preference(key: LowerScreenWidthKey.self, value: lower.width)
            padBar(name: name).frame(height: bar)
                .position(x: (fold.maxX + size.width - insets.trailing) / 2, y: size.height - insets.bottom - 4 - bar / 2)
        }
        .frame(width: size.width, height: size.height)
        .accessibilityIdentifier("pad-book")
    }
    private func padBar(name: String) -> some View {
        HStack(spacing: 14) {
            Label(name, systemImage: "gamecontroller.fill")
                .font(.system(size: 12, weight: .semibold, design: .rounded)).lineLimit(1)
                .padding(.horizontal, 12).frame(height: 30)
                .background(.black.opacity(style.isDrawn || finish.isLight ? 0.08 : 0.22), in: Capsule())
                .accessibilityElement(children: .combine)
                .accessibilityLabel("手柄已接上：\(name)")
                .accessibilityIdentifier("pad-connected")
            homeButton
            powerButton
        }
    }

    /// A game on the
    /// iPhone Duo's cover — the screens as large as fit under the camera,
    /// the shoulder keys and START / SELECT beside the touch screen, the
    /// Circle Pad, the cross, HOME and A B X Y in a band at the foot, POWER in
    /// its lower right corner (12-16).
    private func coverDrawn(_ l: CoverPlayLayout, size: CGSize) -> some View {
        ZStack(alignment: .topLeading) {
            upperScreen(width: l.upper.width)
                .position(x: l.upper.midX, y: l.upper.midY)
            lowerScreen(width: l.lower.width)
                .position(x: l.lower.midX, y: l.lower.midY)
            VStack(spacing: 6) {
                shoulder(.l)
                shoulder(.zl)
                Spacer(minLength: 4)
                // (SELECT over the microphone: SELECT touched upward, the
                // microphone downward, toward the band.)
                selectKey(width: l.leftColumn.width, above: 8, below: 0)
                MicHole(ink: finish.ink, haptics: haptics, blowing: session.micBlowing, touchAbove: 2, touchBelow: 12) { session.setMicBlowing($0) }
            }
            .frame(width: l.leftColumn.width, height: l.leftColumn.height)
            .position(x: l.leftColumn.midX, y: l.leftColumn.midY)
            VStack(spacing: 6) {
                shoulder(.r)
                shoulder(.zr)
                cStick.padding(.top, 2)
                Spacer(minLength: 4)
                startKey(width: l.rightColumn.width)
            }
            .frame(width: l.rightColumn.width, height: l.rightColumn.height)
            .position(x: l.rightColumn.midX, y: l.rightColumn.midY)
            // The band, placed piece by piece (b60's row of spacers ran a few
            // points past both edges): the Circle Pad and the cross from the
            // left, A B X Y from the right, HOME between them; POWER in the
            // band's lower right corner, under A (12-16: it was right under
            // HOME, in a thumb's way to HOME; CoverPlayLayout.home, .power).
            let cluster = l.key * 3.05
            let crossRight = l.crossRight
            let clusterLeft = l.clusterLeft
            circlePad(l.pad)
                .position(x: l.band.minX + l.pad / 2, y: l.band.midY)
            DirectionPad(changed: session.setDirections, haptics: haptics).frame(width: l.cross, height: l.cross)
                .position(x: crossRight - l.cross / 2, y: l.band.midY)
            homeKey(width: l.home.width)
                .position(x: l.home.midX, y: l.home.midY)
            powerButton
                .position(x: l.power.midX, y: l.power.midY)
            abxy(key: l.key)
                .position(x: clusterLeft + cluster / 2, y: l.band.midY)
        }
        .frame(width: size.width, height: size.height)
        .preference(key: LowerScreenWidthKey.self, value: l.lower.width)
        // The whole as one container named for the UI tests: put on the
        // views themselves, the name replaced every element's own inside it.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("cover-play")
    }

    // MARK: 放大 (12-02)

    /// A game on the cover: the screens as CoverPlayLayout has them, or 放大
    /// (the upper screen beside the camera); the key drawn here where 放大
    /// can be had.
    @ViewBuilder private func coverPlay(size: CGSize, insets: EdgeInsets, cameras: [CGRect]) -> some View {
        let look = skin(.cover)
        let keys = look == .handheld ? CoverPlayLayout.largerKeys : 1
        let usual = CoverPlayLayout.calculate(size: size, bottom: insets.bottom, cameras: cameras, keys: keys)
        let large = CoverPlayLayout.big(size: size, bottom: insets.bottom, cameras: cameras, keys: keys)
        Group {
            if big == .cover, let large { coverDrawn(large, size: size) } else { coverDrawn(usual, size: size) }
        }
        .environment(\.controlLook, look == .soft ? .soft(finish) : .hardware)
        .environment(\.screenZoomReveal, large == nil ? nil : zoomReveal)
        .overlay(alignment: .topLeading) {
            if let large, let zoomControl { ScreenZoomKeySlot(place: BigScreens.keyPlace(usual.upper, large.upper), control: zoomControl) }
        }
    }

    /// 掌机模式 on a phone, upright: the console laid out for a phone, or
    /// 放大 (PhoneBigLayout) where it fits, its key drawn here.
    @ViewBuilder private func phonePlay(size: CGSize, insets: EdgeInsets) -> some View {
        let usual = PhoneConsoleLayout.calculate(size: size, top: insets.top, bottom: insets.bottom)
        let large = PhoneBigLayout.calculate(size: size, top: insets.top, bottom: insets.bottom, displayScale: displayScale)
        // (放大 and the console as drawn: each its own AnyView, as the layouts in body.)
        Group {
            if big == .phone, large.fits { AnyView(phoneBig(large)) } else { AnyView(phoneConsole(usual)) }
        }
        .environment(\.screenZoomReveal, large.fits ? zoomReveal : nil)
        .overlay(alignment: .topLeading) {
            if large.fits, let zoomControl { ScreenZoomKeySlot(place: BigScreens.keyPlace(usual.upper, large.upper), control: zoomControl) }
        }
    }

    /// 放大's upper screen: the picture alone, edge to edge, a line of the
    /// look's ink over and under it.
    private func bigUpper(_ r: CGRect) -> some View {
        upperScreen(width: r.width, bare: true)
            .overlay(alignment: .top) { MenuHairline(style: style).offset(y: -3) }
            .overlay(alignment: .bottom) { MenuHairline(style: style).offset(y: 3) }
            .position(x: r.midX, y: r.midY)
    }

    /// 放大 on the iPhone Duo held as a handheld (DuoBigLayout).
    private func duoBig(_ d: DuoBigLayout) -> some View {
        ZStack(alignment: .topLeading) {
            Group {
                bigUpper(d.upper)
                lowerScreen(width: d.lower.width).position(x: d.lower.midX, y: d.lower.midY)
                ShoulderControl(key: .l, haptics: haptics, press: session.press, width: d.l.width, height: d.l.height).position(x: d.l.midX, y: d.l.midY)
                ShoulderControl(key: .zl, haptics: haptics, press: session.press, width: d.zl.width, height: d.zl.height).position(x: d.zl.midX, y: d.zl.midY)
                ShoulderControl(key: .r, haptics: haptics, press: session.press, width: d.r.width, height: d.r.height).position(x: d.r.midX, y: d.r.midY)
                ShoulderControl(key: .zr, haptics: haptics, press: session.press, width: d.zr.width, height: d.zr.height).position(x: d.zr.midX, y: d.zr.midY)
            }
            Group {
                circlePad(d.pad.width).position(x: d.pad.midX, y: d.pad.midY)
                DirectionPad(changed: session.setDirections, haptics: haptics).frame(width: d.cross.width, height: d.cross.height)
                    .position(x: d.cross.midX, y: d.cross.midY)
                cStick.position(x: d.cStick.midX, y: d.cStick.midY)
                abxy(key: d.key, touch: 44).position(x: d.abxy.midX, y: d.abxy.midY)
            }
            Group {
                selectKey(width: d.select.width).position(x: d.select.midX, y: d.select.midY)
                startKey(width: d.start.width).position(x: d.start.midX, y: d.start.midY)
                homeKey(width: d.home.width).position(x: d.home.midX, y: d.home.midY)
                MicHole(ink: finish.ink, haptics: haptics, blowing: session.micBlowing) { session.setMicBlowing($0) }
                    .position(x: d.mic.midX, y: d.mic.midY)
                powerButton.position(x: d.power.midX, y: d.power.midY)
            }
        }
        .frame(width: d.size.width, height: d.size.height)
        .preference(key: LowerScreenWidthKey.self, value: d.lower.width)
        .environment(\.screenZoomReveal, zoomReveal)
    }

    /// 放大 on a phone, upright (PhoneBigLayout). Like the phone's console,
    /// its pages and programs take the whole display (PhoneConsoleScreensKey).
    private func phoneBig(_ p: PhoneBigLayout) -> some View {
        ZStack(alignment: .topLeading) {
            Group {
                bigUpper(p.upper)
                lowerScreen(width: p.lower.width).position(x: p.lower.midX, y: p.lower.midY)
                ShoulderControl(key: .l, haptics: haptics, press: session.press, width: p.l.width, height: p.l.height).position(x: p.l.midX, y: p.l.midY)
                ShoulderControl(key: .zl, haptics: haptics, press: session.press, width: p.zl.width, height: p.zl.height).position(x: p.zl.midX, y: p.zl.midY)
                ShoulderControl(key: .zr, haptics: haptics, press: session.press, width: p.zr.width, height: p.zr.height).position(x: p.zr.midX, y: p.zr.midY)
                ShoulderControl(key: .r, haptics: haptics, press: session.press, width: p.r.width, height: p.r.height).position(x: p.r.midX, y: p.r.midY)
            }
            Group {
                circlePad(p.pad.width).position(x: p.pad.midX, y: p.pad.midY)
                DirectionPad(changed: session.setDirections, haptics: haptics).frame(width: p.cross.width, height: p.cross.height)
                    .position(x: p.cross.midX, y: p.cross.midY)
                startKey(width: p.start.width).position(x: p.start.midX, y: p.start.midY)
                selectKey(width: p.select.width).position(x: p.select.midX, y: p.select.midY)
                cStick.position(x: p.cStick.midX, y: p.cStick.midY)
            }
            Group {
                homeKey(width: p.home.width).position(x: p.home.midX, y: p.home.midY)
                abxy(key: p.key).position(x: p.abxy.midX, y: p.abxy.midY)
                MicHole(ink: finish.ink, haptics: haptics, blowing: session.micBlowing) { session.setMicBlowing($0) }
                    .position(x: p.mic.midX, y: p.mic.midY)
                powerButton.position(x: p.power.midX, y: p.power.midY)
            }
        }
        .frame(width: p.size.width, height: p.size.height)
        .preference(key: LowerScreenWidthKey.self, value: p.lower.width)
        .preference(key: PhoneConsoleScreensKey.self, value: true)
    }

    // MARK: Parts

    private func screens(width: Double) -> some View {
        // On an iPad the pictures at whole pixels (PadScreens.stacked), the frames giving them their
        // shapes; on a phone as before.
        let pad = PadLayoutGate.allowed ? PadScreens.stacked(width: width, displayScale: Double(displayScale)) : nil
        let upper = pad?.upper ?? CGSize(width: width, height: width * 0.6)
        let lower = pad?.lower ?? CGSize(width: width * 0.8, height: width * 0.6)
        return VStack(spacing: 8) {
            ZStack(alignment: .trailing) {
                upperScreen(width: upper.width, height: upper.height)
            }
            .overlay(alignment: .trailing) {
                // The 3D slider sits beside the top screen, as on the console.
                DepthSlider(depth: Binding(get: { session.depth3D }, set: { session.setDepth3D($0) }), ink: finish.ink, haptics: haptics)
                    .scaleEffect(0.82).offset(x: 34)
            }
            .overlay(alignment: .leading) {
                // And the volume slider on the other side (round 20).
                VolumeSlider(ink: finish.ink, haptics: haptics)
                    .scaleEffect(0.82).offset(x: -34)
            }
            lowerScreen(width: lower.width, height: lower.height)
        }
        .preference(key: LowerScreenWidthKey.self, value: lower.width)
    }

    /// The upper screen, `width` wide (5:3); `bare` (沉浸模式): no frame. `height`: an iPad's layouts
    /// give the frame's own, so that the picture in it is 5:3 at whole pixels (nil: 0.6 × `width`).
    /// (12-05: an AnyView, as the touch screen, so that what the screens
    /// show — the game, the TV, the demo — is not part of every layout's
    /// type.)
    private func upperScreen(width: Double, height: Double? = nil, bare: Bool = false) -> AnyView {
        AnyView(lcd(bare: bare) {
            Group {
                if let overlay = screenOverlay { overlay.top }
                else if tv, let display = tvOutput.display {
                    TVLinkedScreen(display: display, layout: tvOutput.layout, set: tvOutput.set, look: tvOutput.look, choose: chooseTV)
                }
                else if let core = session.core { CoreTopScreen(session: core) }
                else if let wait = session.coreWait { CoreWaitScreen(wait: wait) }
                else { StarField(state: session.state, squareCorners: true, depth: session.depth3D).screenFilter(native: ScreenPixels.upper) }
            }
            .overlay(Color.black.opacity(1 - brightness).allowsHitTesting(false))
            .overlay { if session.paused && screenOverlay == nil { pausedBadge } }
            .overlay(alignment: .top) {
                if tv, tvOutput.display == nil, screenOverlay == nil {
                    VStack(spacing: 5) {
                        noTVBadge
                        chooseTVButton(overScreen: true)
                    }
                    .padding(.top, 6)
                }
            }
        }
        // 12-02: a touch on it brings up the 放大 key where there is one.
        .modifier(ScreenZoomRevealTap())
        .frame(width: width, height: height ?? width * 0.6)
        #if DEBUG
        .overlay(alignment: .topLeading) { DebugSizeMark(id: "debug-upper-lcd", size: CGSize(width: width, height: height ?? width * 0.6)) }
        #endif
        )
    }

    /// The touch screen, `width` wide (4:3); `bare` (沉浸模式): no frame. `height` as the upper's.
    private func lowerScreen(width: Double, height: Double? = nil, bare: Bool = false) -> AnyView {
        AnyView(lcd(bare: bare) {
            Group {
                if let overlay = screenOverlay { overlay.bottom }
                else if let core = session.core { CoreTouchScreen(session: core).disabled(session.paused) }
                else if let wait = session.coreWait { CoreWaitScreen(wait: wait, says: false) }
                else { TouchMap(state: session.state, touch: session.touch, squareCorners: true, showCoordinates: session.showTouchCoordinates).screenFilter(native: ScreenPixels.lower) }
            }
            .overlay(Color.black.opacity(1 - brightness).allowsHitTesting(false))
            // The stylus in the hand: its tip where the screen is touched (round 23).
            .modifier(StylusTrace(scale: width / ConsoleMetrics.lowerLCD.width))
        }
        .frame(width: width, height: height ?? width * 0.75))
    }

    /// The LCD's frame round `content`, or (沉浸模式) the picture alone.
    @ViewBuilder private func lcd<Content: View>(bare: Bool, @ViewBuilder content: () -> Content) -> some View {
        let view = content()
        if bare { view } else { LCDFrame { view } }
    }

    private var shoulders: some View {
        HStack(spacing: 8) {
            shoulder(.l); shoulder(.zl)
            Spacer(minLength: 8)
            shoulder(.zr); shoulder(.r)
        }
    }

    /// 66 × 40 as drawn; a touch 44 points tall (the rows round it leave the room: 10 or 12 points to the next).
    private func shoulder(_ key: PadButton) -> some View {
        ShoulderControl(key: key, haptics: haptics, press: session.press, width: 66, height: 40, touchHeight: 44)
    }

    private func circlePad(_ size: Double) -> some View {
        AnalogPad(haptics: haptics, demo: session.core == nil, changed: session.setAnalog)
            .frame(width: size, height: size)
    }

    /// (Drawn 40 across; a touch 2 points round its rim still takes it.)
    private var cStick: some View {
        AnalogPad(isCStick: true, haptics: haptics, demo: session.core == nil, touchOutset: 2, changed: session.setCamera)
            .frame(width: 40, height: 40)
    }

    /// `touch`: a finger's width for a key drawn smaller than it (放大 on the
    /// iPhone Duo held as a handheld: 36 points between the touch screen
    /// and the display's edge) — each key takes a touch that far across,
    /// never as far as its neighbour's.
    private func abxy(key: Double, touch: Double = 0) -> some View {
        let gap = key * 1.02
        let outset = min(max(0, (touch - key) / 2), key * 0.22)
        return ZStack {
            HardwareKey(key: .x, color: RetroHardwareInk.blue, haptics: haptics, touchOutset: outset, press: session.press).frame(width: key, height: key).offset(y: -gap)
            HardwareKey(key: .a, color: RetroHardwareInk.red, haptics: haptics, touchOutset: outset, press: session.press).frame(width: key, height: key).offset(x: gap)
            HardwareKey(key: .b, color: RetroHardwareInk.yellow, haptics: haptics, touchOutset: outset, press: session.press).frame(width: key, height: key).offset(y: gap)
            HardwareKey(key: .y, color: RetroHardwareInk.green, haptics: haptics, touchOutset: outset, press: session.press).frame(width: key, height: key).offset(x: -gap)
        }
        .frame(width: key * 3.05, height: key * 3.05)
    }

    /// START and SELECT are drawn 36 high; touched a finger's 44, the room
    /// coming from where the other one is not: START, over SELECT, upward,
    /// SELECT downward. A layout with a key that close says otherwise.
    private func startKey(width: Double, above: Double = 8, below: Double = 0) -> some View {
        SmallKey(title: "START", ink: finish.ink, isLight: finish.isLight, haptics: haptics,
                 accessibility: session.core != nil ? "START" : String(localized: "START 暂停或继续"), width: min(112, width),
                 touchAbove: above, touchBelow: below) { session.press(.start, down: $0) }
    }
    private func selectKey(width: Double, above: Double = 0, below: Double = 8) -> some View {
        SmallKey(title: "SELECT", ink: finish.ink, isLight: finish.isLight, haptics: haptics,
                 accessibility: session.core != nil ? "SELECT" : String(localized: "SELECT 游戏按键，切换地图坐标"), width: min(112, width),
                 touchAbove: above, touchBelow: below) { session.press(.select, down: $0) }
    }

    private var homeButton: some View { homeKey() }
    /// HOME, `width` wide (its capsule as wide as it allows, 66 at most).
    private func homeKey(width: Double = 90) -> some View {
        Button(action: showHome) {
            VStack(spacing: 5) {
                Image(systemName: "house").font(.system(size: 15, weight: .medium))
                    .frame(width: min(66, max(40, width - 8)), height: 30)
                    .modifier(ConsolePill(style: style, finish: finish, depth: 1.6))
                Text("HOME").font(.system(size: 9, weight: style.isDrawn ? .semibold : .medium)).tracking(style.isDrawn ? 1.5 : 1)
                    .foregroundStyle(legend)
            }
            .frame(width: width, height: 56).contentShape(Rectangle())
        }
        .buttonStyle(HardwareButtonStyle(part: .homeButton, haptics: haptics))
        .accessibilityLabel(session.homeKeyLabel)
    }

    private var powerButton: some View { powerKey() }
    /// POWER: drawn 40 × 22 in a 48 × 34 place, touched a finger's 44 high —
    /// `above` and `below` its place, as the keys round it leave the room.
    private func powerKey(above: Double = 5, below: Double = 5) -> some View {
        Button(action: showPower) {
            Image(systemName: "power").font(.system(size: 12))
                .frame(width: 40, height: 22)
                .modifier(ConsolePill(style: style, finish: finish, depth: 1.4))
                .frame(width: 48, height: 34).contentShape(TallerTouch(above: above, below: below))
        }
        .buttonStyle(HardwareButtonStyle(part: .powerButton, haptics: haptics))
        .accessibilityLabel(session.powerKeyLabel)
    }

    /// b41: 选电视 before a TV is connected — the TV the TV will show, and
    /// the way to change it.
    /// `overScreen`: on the upper screen's picture (no TV yet), not on the casing.
    @ViewBuilder private func chooseTVButton(overScreen: Bool) -> some View {
        if let chooseTV {
            Button(action: chooseTV) {
                HStack(spacing: 6) {
                    if tvOutput.set == .modern {
                        Image(systemName: "tv").font(.system(size: 11, weight: .semibold))
                    } else {
                        TVArtCanvas(set: tvOutput.set).frame(width: 22, height: 17)
                    }
                    Text("选电视 · \(tvOutput.set.title)").font(.system(size: 10.5, weight: .bold, design: style.isDrawn ? .default : .rounded))
                    Image(systemName: "chevron.right").font(.system(size: 8, weight: .bold))
                }
                .foregroundStyle(style.isDrawn ? StyleMenuButtonFace.ink(style, primary: true) : Color.white)
                .padding(.horizontal, 11).padding(.vertical, 5)
                .background(TVButtonGround(style: style, overScreen: overScreen))
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("选电视：\(tvOutput.set.title)")
            .accessibilityIdentifier("tv-choose")
        }
    }

    /// TV模式 with no TV yet: the game stays on the iPhone, and says how.
    private var noTVBadge: some View {
        Label("TV模式 · 还没接电视：控制中心 ›「屏幕镜像」", systemImage: "tv.slash")
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundStyle(.white).padding(.horizontal, 10).padding(.vertical, 5)
            .background(.black.opacity(0.62), in: Capsule())
            .accessibilityIdentifier("tv-mode-no-tv")
    }

    private var pausedBadge: some View {
        // (The first look keeps the word as it always was, in every language.)
        Label(style.isDrawn ? String(localized: "PAUSED") : "PAUSED", systemImage: "pause.fill").font(.system(size: 12, weight: .bold, design: .monospaced))
            .foregroundStyle(.white).padding(.horizontal, 14).padding(.vertical, 8)
            .background(.black.opacity(0.7), in: Capsule())
    }
}

// MARK: - An iPad's window (PadLayouts.swift)

extension ControllerModeView {
    /// The console laid out for an iPad's window (PadPlayLayout): the two screens as large as
    /// whole pixels allow, a line for the hinge between them (the shell's barrel in the first
    /// drawing), the keys in a column either side, or either side of the touch screen upright. No
    /// sliders, name or lights: the iPad is the console's body (its own volume keys; the 3D depth
    /// is in HOME). Its screens are large (1.25 to 2.5 times the console's own), so HOME, its
    /// pages and the programs are drawn in them, as on the folding console — not over the whole
    /// window, where the phone's layouts for them were drawn for a phone; and there is no 放大
    /// (PadConsoleKey): the screens are already as large as they go.
    private func iPadConsole(_ p: PadPlayLayout) -> some View {
        ZStack(alignment: .topLeading) {
            iPadScreens(p)
            iPadLeftKeys(p)
            iPadRightKeys(p)
        }
        .frame(width: p.size.width, height: p.size.height)
        .preference(key: LowerScreenWidthKey.self, value: p.lowerFrame.width)
        .preference(key: PhoneConsoleScreensKey.self, value: false)
        .preference(key: PadConsoleKey.self, value: true)
    }

    /// The two screens and the line between them: each drawn at its frame (the picture with
    /// LCDFrame's rim round it), so the picture is the layout's, at whole pixels.
    private func iPadScreens(_ p: PadPlayLayout) -> some View {
        let upper = p.upperFrame, lower = p.lowerFrame
        return Group {
            iPadHinge(p)
            upperScreen(width: upper.width, height: upper.height).position(x: upper.midX, y: upper.midY)
            lowerScreen(width: lower.width, height: lower.height).position(x: lower.midX, y: lower.midY)
        }
    }

    /// Where the console folds: a line in a look, the shell's barrel in the first drawing.
    private func iPadHinge(_ p: PadPlayLayout) -> some View {
        Group {
            if style.isDrawn {
                StyleFoldLine(style: style)
            } else {
                HingeBarrel(finish: outer ?? finish)
            }
        }
        .frame(width: p.hinge.width, height: p.hinge.height)
        .position(x: p.hinge.midX, y: p.hinge.midY)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// L ZL, the Circle Pad and the cross.
    private func iPadLeftKeys(_ p: PadPlayLayout) -> some View {
        Group {
            ShoulderControl(key: .l, haptics: haptics, press: session.press, width: p.l.width, height: p.l.height)
                .position(x: p.l.midX, y: p.l.midY)
            ShoulderControl(key: .zl, haptics: haptics, press: session.press, width: p.zl.width, height: p.zl.height)
                .position(x: p.zl.midX, y: p.zl.midY)
            circlePad(p.pad.width).position(x: p.pad.midX, y: p.pad.midY)
            DirectionPad(changed: session.setDirections, haptics: haptics)
                .frame(width: p.cross.width, height: p.cross.height)
                .position(x: p.cross.midX, y: p.cross.midY)
        }
    }

    /// ZR R, A B X Y with the C Stick, SELECT and START, the microphone, HOME and POWER. (START
    /// and SELECT take a touch 8 points past what they draw, POWER 5 and the microphone 7, as the
    /// layout leaves the room: PadPlayLayout.touchTargets.)
    private func iPadRightKeys(_ p: PadPlayLayout) -> some View {
        Group {
            ShoulderControl(key: .zr, haptics: haptics, press: session.press, width: p.zr.width, height: p.zr.height)
                .position(x: p.zr.midX, y: p.zr.midY)
            ShoulderControl(key: .r, haptics: haptics, press: session.press, width: p.r.width, height: p.r.height)
                .position(x: p.r.midX, y: p.r.midY)
            abxy(key: p.key).position(x: p.abxy.midX, y: p.abxy.midY)
            // (The C Stick as large as the layout has it, over A B X Y's empty corner: `cStick` is the phone's 40 points.)
            AnalogPad(isCStick: true, haptics: haptics, demo: session.core == nil, changed: session.setCamera)
                .frame(width: p.cStick.width, height: p.cStick.height)
                .position(x: p.cStick.midX, y: p.cStick.midY)
            selectKey(width: p.select.width).position(x: p.select.midX, y: p.select.midY)
            startKey(width: p.start.width).position(x: p.start.midX, y: p.start.midY)
            MicHole(ink: finish.ink, haptics: haptics, blowing: session.micBlowing) { session.setMicBlowing($0) }
                .position(x: p.mic.midX, y: p.mic.midY)
            homeKey(width: p.home.width).position(x: p.home.midX, y: p.home.midY)
            powerButton.position(x: p.power.midX, y: p.power.midY)
        }
    }
}

/// The phone console's two lights, as on the folding console's lower half:
/// the power light (orange while the software is paused) and the charge
/// light, which follows the iPhone's charging.
private struct PhoneConsoleLights: View {
    var paused: Bool
    @ObservedObject private var battery = BatteryLight.shared
    var body: some View {
        HStack(spacing: 9) {
            LED(color: paused ? .orange : .cyan)
            LED(color: .orange, lit: battery.charging)
                .animation(.easeInOut(duration: 0.45), value: battery.charging)
                .accessibilityElement().accessibilityLabel(battery.charging ? "充电指示灯：正在充电" : (battery.pluggedIn ? "充电指示灯：已充满" : "充电指示灯：未充电"))
        }
        .allowsHitTesting(false)
    }
}

/// TV模式 with a TV connected (round 31): on the iPhone's upper screen, that
/// the picture is on the TV (the touch screen stays here, to be touched);
/// b41: the TV it is in, and 换电视.
struct TVLinkedScreen: View {
    var display: TVOutput.Display
    var layout: TVLayout
    var set: TVSet = .modern
    var look: TVLook = .best
    var choose: (() -> Void)? = nil
    /// Round 33: in one of the looks this page is printed on the look's
    /// paper in its ink, as the screens' menus are (the first look: dark).
    @ScreenStyle private var style
    var body: some View {
        GeometryReader { proxy in
            let k = max(0.6, min(1.4, proxy.size.width / 320))
            let palette = MenuPalette.of(style)
            VStack(spacing: 7 * k) {
                if set == .modern {
                    Image(systemName: "tv.fill").font(.system(size: 30 * k, weight: .medium))
                } else {
                    TVArtCanvas(set: set).frame(width: 66 * k, height: 48 * k)
                }
                Text("画面在电视上").font(titleFont(k))
                Text("\(display.name) · \(detail)").font(.system(size: 10.5 * k, weight: .semibold))
                    .foregroundStyle(palette?.inkSoft ?? .white.opacity(0.65)).lineLimit(1).minimumScaleFactor(0.7)
                if let choose {
                    Button(action: choose) {
                        Label("换电视", systemImage: "arrow.left.arrow.right")
                            .font(.system(size: 10.5 * k, weight: .bold, design: style.isDrawn ? .default : .rounded))
                            .foregroundStyle(style.isDrawn ? StyleMenuButtonFace.ink(style, primary: true) : Color.white)
                            .padding(.horizontal, 12 * k).padding(.vertical, 5 * k)
                            .background(TVButtonGround(style: style))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("换电视（现在是\(set.title)）")
                    .accessibilityIdentifier("tv-choose")
                } else {
                    Text("下面的触摸屏照常用").font(.system(size: 10 * k, weight: .medium)).foregroundStyle(palette?.inkSoft ?? .white.opacity(0.5))
                }
            }
            .foregroundStyle(palette?.ink ?? .white)
            .frame(width: proxy.size.width, height: proxy.size.height)
            .background {
                if style.isDrawn {
                    SystemMenuBackdrop()
                } else {
                    LinearGradient(colors: [Color(white: 0.13), Color(white: 0.04)], startPoint: .top, endPoint: .bottom)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("画面在电视上：\(set == .modern ? String(localized: "现代电视") : set.title)")
        .accessibilityIdentifier("tv-mode-linked")
    }
    private var detail: String { self.set == .modern ? String(localized: "现代电视 · \(layout.title)") : "\(self.set.title) · \(look.title)" }
    /// 白 sets its titles in a serif (as its clock and its settings' values).
    private func titleFont(_ k: Double) -> Font {
        switch style {
        case .retro: return .system(size: 16 * k, weight: .bold, design: .rounded)
        case .pencil, .glass: return .system(size: 16 * k, weight: .semibold)
        case .white: return .system(size: 17 * k, design: .serif)
        }
    }
}

/// Round 33: what 选电视 and 换电视 stand on — the first look's accent
/// capsule, or the look's main button; 彩铅's on a sheet of its paper, so
/// that it reads over a game's picture as well as on the casing.
struct TVButtonGround: View {
    var style: AppStyle
    /// On a game's picture: 白's black button gets a pale hairline, or its
    /// edge is lost on a dark screen.
    var overScreen = false
    var body: some View {
        switch style {
        case .retro:
            Capsule().fill(SystemMenuStyle.accent.opacity(0.92))
        case .pencil:
            GeometryReader { proxy in
                SketchShape.rounded(Double(proxy.size.height) / 2).fill(StylePaint.paper).padding(0.75)
            }
            .overlay(StyleMenuButtonFace(style: style, primary: true))
        case .glass:
            StyleMenuButtonFace(style: style, primary: true)
        case .white:
            StyleMenuButtonFace(style: style, primary: true)
                .overlay { if overScreen { Capsule().strokeBorder(Color.white.opacity(0.55), lineWidth: 1) } }
        }
    }
}

// MARK: - 放大's key (12-02)

/// Tells a touch on the upper screen to bring up the 放大 key (ScreenZoomHost).
struct ScreenZoomReveal {
    var action: () -> Void
    /// The game's picture came on the upper screen: the key shows itself
    /// once (ScreenZoomHost), so that it is found without being told of.
    var introduce: () -> Void = {}
}
private struct ScreenZoomRevealKey: EnvironmentKey {
    static let defaultValue: ScreenZoomReveal? = nil
}
extension EnvironmentValues {
    /// Set by ScreenZoomHost where the way of holding has 放大: a touch on
    /// the upper screen (ScreenZoomRevealTap) brings its key up.
    var screenZoomReveal: ScreenZoomReveal? {
        get { self[ScreenZoomRevealKey.self] }
        set { self[ScreenZoomRevealKey.self] = newValue }
    }
}

/// On the upper screen: a tap brings up the 放大 key — only where the way
/// of holding has 放大 and nothing of the console's own is on the screen
/// (HOME, a program). The console's upper screen takes no touch, and the
/// game's touch screen is the other one; a drag, a long press or two
/// fingers are not a tap. What is on the screen keeps its own gestures.
struct ScreenZoomRevealTap: ViewModifier {
    @Environment(\.screenZoomReveal) private var reveal
    @Environment(\.screenOverlay) private var overlay
    func body(content: Content) -> some View {
        let on = reveal != nil && overlay == nil
        content
            .simultaneousGesture(TapGesture().onEnded { reveal?.action() }, including: on ? .all : .subviews)
            // The screen's clear parts (the picture is centred at whole pixels)
            // take the touch too, but only while the key can come up: off, a
            // touch goes through them as before (沉浸模式's black under them).
            .background {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { reveal?.action() }
                    .allowsHitTesting(on)
                    .accessibilityHidden(true)
            }
            // The game's picture up, with 放大 to be had: the key shows
            // itself once (the host counts).
            .onAppear { if on { reveal?.introduce() } }
            .onChange(of: on) { _, now in if now { reveal?.introduce() } }
    }
}

/// What a layout needs to draw the 放大 key where it stands: whether 放大
/// is on, whether the key is up, what a press does (ScreenZoomHost).
struct ScreenZoomControl {
    var big: Bool
    /// Up: a touch on the upper screen a moment ago, a press, or VoiceOver
    /// or Switch Control on (for them it is always there).
    var shown: Bool
    var press: () -> Void
}
private struct ScreenZoomControlKey: EnvironmentKey {
    static let defaultValue: ScreenZoomControl? = nil
}
extension EnvironmentValues {
    /// Set by ScreenZoomHost where the way of holding has 放大 and the
    /// layouts draw its key themselves (ScreenZoomKeySlot).
    var screenZoomControl: ScreenZoomControl? {
        get { self[ScreenZoomControlKey.self] }
        set { self[ScreenZoomControlKey.self] = newValue }
    }
}

/// The 放大 key at `place`, in the space of the layout that draws it — the
/// console's own keys' space, where a touch and VoiceOver find it where it is
/// drawn — and the mark that says whether 放大 is on (VoiceOver, the UI
/// tests). Out of sight it is not there at all: no touch, and nothing for
/// VoiceOver, Voice Control or the UI tests to find. (Drawn at opacity 0 and
/// hidden from accessibility, it still stood in the tree the UI tests read.)
struct ScreenZoomKeySlot: View {
    var place: CGPoint
    var control: ScreenZoomControl
    var body: some View {
        ZStack(alignment: .topLeading) {
            if control.shown {
                ScreenZoomKey(big: control.big, action: control.press)
                    .modifier(ScreenZoomKeyTrace())
                    .position(place)
                    .transition(.opacity)
            }
            Color.clear.frame(width: 2, height: 2)
                .accessibilityElement()
                .accessibilityLabel(String(localized: "放大"))
                .accessibilityValue(control.big ? String(localized: "开") : String(localized: "关"))
                .accessibilityIdentifier("screen-zoom-state")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .animation(.easeOut(duration: 0.2), value: control.shown)
    }
}

/// A debug build says where the 放大 key is drawn when it comes up, and
/// where it moves to while up (in the window's points, as TouchProbeWindow
/// says where a finger came down), and when it goes.
struct ScreenZoomKeyTrace: ViewModifier {
    #if DEBUG
    @State private var drawn = CGRect.null
    #endif
    func body(content: Content) -> some View {
        #if DEBUG
        content
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { frame in
                if drawn.isNull {
                    NSLog("[zoom] the key up, drawn at (%.0f, %.0f, %.0f, %.0f)", frame.minX, frame.minY, frame.width, frame.height)
                } else {
                    NSLog("[zoom] the key moved to (%.0f, %.0f, %.0f, %.0f)", frame.minX, frame.minY, frame.width, frame.height)
                }
                drawn = frame
            }
            .onDisappear { NSLog("[zoom] the key gone") }
        #else
        content
        #endif
    }
}

/// The 放大 key: two arrows pointing out (放大: the screens as large as they
/// go) or in (还原: the console as it is drawn), on a small round plate
/// drawn the look's way; no words. 40 points across, a 48-point round
/// touch. (With a square one XCUITest counted it as not hittable, over the
/// upper screen's own element.)
struct ScreenZoomKey: View {
    var big: Bool
    var action: () -> Void
    @CurrentStyle private var style
    var body: some View {
        Button(action: action) {
            ZStack {
                plate
                Image(systemName: big ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 15, weight: style == .white ? .regular : .semibold))
                    .foregroundStyle(ink)
            }
            .frame(width: 40, height: 40)
            .frame(width: 48, height: 48)
            .contentShape(Circle())
        }
        .buttonStyle(MenuPressStyle())
        .accessibilityLabel(big ? String(localized: "还原上屏") : String(localized: "放大上屏"))
        .accessibilityIdentifier("screen-zoom")
    }
    @ViewBuilder private var plate: some View {
        switch style {
        case .retro:
            Circle().fill(Color.black.opacity(0.55))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.24), lineWidth: 0.7))
        case .pencil:
            ZStack {
                Circle().fill(Color.white.opacity(0.88))
                SketchShape.round.stroke(StylePaint.graphite, lineWidth: 1.4)
            }
        case .glass:
            Circle().fill(.ultraThinMaterial)
                .overlay(Circle().fill(Color.white.opacity(0.4)))
                .overlay(Circle().strokeBorder(Color.white.opacity(0.85), lineWidth: 0.8))
                .shadow(color: StylePaint.navy.opacity(0.12), radius: 3, y: 1)
        case .white:
            Circle().fill(Color.white.opacity(0.94))
                .overlay(Circle().strokeBorder(Color.black.opacity(0.33), lineWidth: 0.5))
        }
    }
    private var ink: Color {
        switch style {
        case .retro: return .white
        case .pencil: return StylePaint.graphite
        case .glass: return StylePaint.navy
        case .white: return .black
        }
    }
}

/// How long the 放大 key stays up after a touch: 3 seconds. A debug build
/// takes another from its launch arguments (`--foldarc-zoom-key-seconds=N`):
/// on a slow Simulator a UI test's next tap can come after 3 seconds.
enum ScreenZoomTiming {
    static let keySeconds: Double = {
        #if DEBUG
        let prefix = "--foldarc-zoom-key-seconds="
        if let argument = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix(prefix) }),
           let seconds = Double(argument.dropFirst(prefix.count)), seconds > 0 {
            return seconds
        }
        #endif
        return 3
    }()
}

/// Where the way of holding has 放大: its key for 3 seconds after a touch on
/// the upper screen (all the time while VoiceOver or Switch Control is on);
/// pressed, it switches and stays a moment, turned the other way. The
/// layouts in `content` draw the key where they stand it (ScreenZoomKeySlot,
/// ScreenZoomControl), or the host draws it at `place` in its own space (the
/// iPhone Duo held as a handheld, where two views are drawn by turns).
struct ScreenZoomHost<Content: View>: View {
    var big: Bool
    var enabled: Bool
    var place: ((CGSize) -> CGPoint)? = nil
    var toggle: () -> Void
    @ViewBuilder var content: () -> Content
    @State private var shown = false
    @State private var hide: Task<Void, Never>?
    /// The key has shown itself (once for each time the game comes up in
    /// this way of holding).
    @State private var introduced = false
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl

    var body: some View {
        let control = ScreenZoomControl(big: big, shown: shown || voiceOver || switchControl, press: press)
        content()
            .environment(\.screenZoomReveal, enabled ? ScreenZoomReveal(action: reveal, introduce: introduce) : nil)
            .environment(\.screenZoomControl, enabled && place == nil ? control : nil)
            .overlay {
                if enabled, let place {
                    GeometryReader { proxy in
                        ScreenZoomKeySlot(place: place(proxy.size), control: control)
                    }
                }
            }
            .onChange(of: enabled) { _, on in
                if !on { hide?.cancel(); shown = false }
            }
            .onDisappear { hide?.cancel() }
    }
    private func reveal() {
        shown = true
        hide?.cancel()
        hide = Task { @MainActor in
            try? await Task.sleep(for: .seconds(ScreenZoomTiming.keySeconds))
            guard !Task.isCancelled else { return }
            shown = false
        }
    }
    /// As the game's picture comes up the key shows itself for its moment,
    /// once: nobody touches the upper screen (it takes no touch) to find
    /// out that it is there. After that a touch brings it, as before.
    private func introduce() {
        guard !introduced else { return }
        introduced = true
        #if DEBUG
        NSLog("[zoom] the key shows itself (the game's picture came up)")
        #endif
        reveal()
    }
    private func press() {
        #if DEBUG
        NSLog("[zoom] the key pressed (放大 %@)", big ? "on, to go off" : "off, to go on")
        #endif
        toggle()
        reveal()
    }
}

