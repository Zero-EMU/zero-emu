import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Which device may use the tablet's layouts (PadLayouts.swift) at all: an iPad with no hinge.
/// Which layout is drawn is the window's room's to say (WindowRoom, the layouts' own `fits`),
/// never the device's; this only keeps every phone on the layouts it has — the iPhone Duo too,
/// before its hinge has first reported (DeviceShape learns it from that report), and an iPhone
/// app resized on an iPad or mirrored on a Mac, which runs as a phone whatever its size.
enum PadLayoutGate {
    /// An iPad (the interface idiom; the room is still measured by the window). Learned on the main
    /// thread as the first window is made (FoldArcSceneDelegate.install); false until then, and in
    /// the Mac preview and the render tool.
    nonisolated(unsafe) private(set) static var isPad = false
    /// The top leading corner the window's controls took when last read (zero full screen): for
    /// what is worked out away from a view's geometry (the library's way into a game, the curtain).
    nonisolated(unsafe) private(set) static var lastCorner = CGSize.zero
    #if os(iOS)
    @MainActor static func learnDevice() {
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        if pad != isPad { isPad = pad }
        // (round 34: the biscuit tin is an iPad's pencil box)
        PencilBoxStyle.padHere = { PadLayoutGate.allowed }
    }
    #endif
    /// An iPad, and no hinge has been seen.
    static var allowed: Bool { isPad && !DeviceShape.hasHinge }

    /// Where the window's controls are, as a rect to keep clear (none full screen, where the
    /// system shows none: its corner insets are zero then).
    static func windowControls(_ proxy: GeometryProxy) -> [CGRect] {
        #if os(iOS)
        let corner = proxy.containerCornerInsets.topLeading
        if allowed, corner != lastCorner { lastCorner = corner }
        guard let region = PadWindowControls.region(topLeading: corner) else { return [] }
        return [region]
        #else
        return []
        #endif
    }

    /// The safe area for the layouts drawn before (the phone's console, the controller's, the
    /// library) in an iPad's window: their top under the window's controls, where they are shown.
    /// Anywhere else the safe area as it is.
    static func underWindowControls(_ insets: EdgeInsets, proxy: GeometryProxy) -> EdgeInsets {
        guard allowed, let corner = windowControls(proxy).first else { return insets }
        var clear = insets
        clear.top = max(clear.top, corner.maxY)
        return clear
    }

    /// The console for an iPad's window with no fold: the tablet's console where the window has its
    /// room and it fits; else, in a window not taller than wide by a tenth, the arrangement across
    /// with smaller screens (PadPlayLayout.fallback); nil keeps the layouts drawn before (the phone's
    /// console, 手柄模式's upright). (`previewFold`: the render tool's crease. The device's fold is read
    /// only once the gate is open: a phone's view does nothing it did not do before.)
    static func playLayout(size: CGSize, insets: EdgeInsets, previewFold: CGRect?, proxy: GeometryProxy,
                           displayScale: Double) -> PadPlayLayout? {
        guard allowed, previewFold == nil else { return nil }
        let fold = DeviceFoldRegions.read(proxy) != nil
        let avoid = windowControls(proxy)
        let top = Double(insets.top), bottom = Double(insets.bottom), leading = Double(insets.leading), trailing = Double(insets.trailing)
        if let layout = PadPlayLayout.choose(size: size, top: top, bottom: bottom, leading: leading, trailing: trailing,
                                             avoid: avoid, displayScale: displayScale, hasFold: fold) {
            return layout
        }
        return PadPlayLayout.fallback(size: size, top: top, bottom: bottom, leading: leading, trailing: trailing,
                                      avoid: avoid, displayScale: displayScale, hasFold: fold)
    }

    /// Where the tablet's console does not fit, the phone's is drawn only where it fits too (on a
    /// phone it always is: its window says, PhoneWindow). Else the controller's layouts.
    static func phoneConsoleFits(size: CGSize, insets: EdgeInsets) -> Bool {
        guard allowed else { return true }
        let phone = PhoneConsoleLayout.calculate(size: size, top: Double(insets.top), bottom: Double(insets.bottom))
        return phone.fits
    }

    /// The picture of the upper screen 掌机模式 will show in a window of `size` on an iPad (its
    /// controls' corner as last read): the tablet's console's, the phone's (6 points in from its
    /// frame, LCDFrame) where that is drawn, or the fallback's. For the library's console brought up
    /// to it as a game starts, and the curtain's drift about it; nil where none can be told.
    static func upperScreen(size: CGSize, top: Double, bottom: Double, leading: Double = 0, trailing: Double = 0,
                            displayScale: Double = 2) -> CGRect? {
        guard allowed, size.width > 0, size.height > 0 else { return nil }
        let avoid = PadWindowControls.region(topLeading: lastCorner).map { [$0] } ?? []
        // 掌机模式 · 经典 or · 整台 (12-10), in a window not on its side (as the play view tells one, PhoneWindow):
        // the console as the look draws it (PadDrawnConsole) — 整台 only where the window has its room.
        let look = PhoneHandheldLook.stored
        let room = CGSize(width: Double(size.width) - leading - trailing, height: Double(size.height) - top - bottom)
        if look != .large, Double(room.width) <= Double(room.height) * 1.1, look == .classic || PadWholeConsole.fits(room) {
            let insets = ViewportInsets(top: max(top, Double(avoid.first?.maxY ?? 0)), leading: leading, bottom: bottom, trailing: trailing)
            return PadDrawnScreens.upper(size: size, insets: insets, whole: look == .whole)
        }
        if let layout = PadPlayLayout.choose(size: size, top: top, bottom: bottom, leading: leading, trailing: trailing,
                                             avoid: avoid, displayScale: displayScale) {
            return layout.upper
        }
        if Double(size.height) > Double(size.width) * 1.1 {
            let phoneTop = max(top, Double(avoid.first?.maxY ?? 0))
            let phone = PhoneConsoleLayout.calculate(size: size, top: phoneTop, bottom: bottom)
            return phone.fits ? phone.upper.insetBy(dx: 6, dy: 6) : nil
        }
        return PadPlayLayout.fallback(size: size, top: top, bottom: bottom, leading: leading, trailing: trailing,
                                      avoid: avoid, displayScale: displayScale)?.upper
    }
}

/// 掌机模式 · 经典 and 掌机模式 · 整台 on an iPad (12-10). 经典: the folding console as it is drawn
/// (DuoConsoleView, its pretend fold half way down) over the whole window, as the iPhone Duo's inner display has
/// it. 整台: the console whole — lid, hinge and body, as the library's lies flat on its page (HardwareConsole,
/// its shoulder keys on its hinge) — in the middle of the window, the look's page round it (PadWholeConsole).
/// Reports PadConsoleKey as the tablet's console does: the library brings its console up to these screens and
/// back down from them (PadLayoutGate.upperScreen), and no 放大 is asked for over it.
struct PadDrawnConsole<Content: View, Whole: View>: View {
    var whole: Bool
    /// 经典's console, in the size it is given, laid out by these insets: the window's safe area and its
    /// controls' corner.
    @ViewBuilder var console: (_ insets: ViewportInsets) -> Content
    /// 整台's, drawn in the frame it is given.
    @ViewBuilder var wholeConsole: () -> Whole
    /// The page 整台 lies on: the look's ground, as the library's (the first drawing: the play view's dark page).
    @CurrentStyle private var style
    var body: some View {
        GeometryReader { safeProxy in
            GeometryReader { proxy in
                let safe = PadLayoutGate.underWindowControls(safeProxy.safeAreaInsets, proxy: proxy)
                let insets = ViewportInsets(top: Double(safe.top), leading: Double(safe.leading),
                                            bottom: Double(safe.bottom), trailing: Double(safe.trailing))
                if whole {
                    let frame = PadWholeConsole.frame(in: proxy.size, insets: insets)
                    ZStack(alignment: .topLeading) {
                        if style.isDrawn { LibraryStyleGround(style: style) }
                        wholeConsole()
                            .frame(width: frame.width, height: frame.height)
                            .position(x: frame.midX, y: frame.midY)
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("pad-whole-console")
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                } else {
                    console(insets)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("pad-classic-console")
                }
            }
            .ignoresSafeArea()
        }
        .preference(key: PadConsoleKey.self, value: true)
    }
}

/// The console drawn is the tablet's (PadPlayLayout): no 放大 there — its screens are already as
/// large as whole pixels allow, and its HOME is drawn in them. Reported with the drawing, as
/// PhoneConsoleScreensKey is, so that the play view never asks for 放大 over it for a frame.
struct PadConsoleKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// Which arrangement the controller view draws on an iPad, for the cross-fade between them as a
/// window is resized past what one needs (ControllerModeView); nil on a phone, where nothing fades.
enum PadArrangement: Equatable {
    case tablet, phone, other
}

/// A row a pointer can rest on (a trackpad, a mouse): the system's light highlight under it on an
/// iPad; nothing anywhere else (a phone has no pointer; the Mac preview has no hover effect).
struct PadHover: ViewModifier {
    func body(content: Content) -> some View {
        #if os(iOS)
        if PadLayoutGate.isPad {
            content.hoverEffect(.highlight)
        } else {
            content
        }
        #else
        content
        #endif
    }
}

/// The menu bar's 游戏 menu on an iPad (iPadOS shows an app's menus along the top when the pointer
/// goes there or a finger pulls down from the top edge; with a hardware keyboard, holding ⌘ lists
/// the shortcuts): HOME, 保存进度, 读取进度 and 关闭软件. FoldArcAppDelegate builds it and takes the
/// commands; the play view that is up hears them (PlayListener). Greyed out while no software is up.
enum PadMenu: String, CaseIterable {
    case home, save, load, close
    /// How many play views are up (two for a moment as one game gives way to the next).
    nonisolated(unsafe) static var up = 0
    static var playing: Bool { up > 0 }
    static let note = Notification.Name("FoldArc.padMenuCommand")
    var title: String {
        switch self {
        case .home: return String(localized: "HOME（暂停菜单）")
        case .save: return String(localized: "保存进度")
        case .load: return String(localized: "读取进度")
        case .close: return String(localized: "关闭软件…")
        }
    }
    /// The key (with ⌘; HOME is Esc alone). (12-16: Esc is UIKit's named input, UIKeyCommand.inputEscape: a command
    /// on the ESC character never matched the key, and Esc never opened HOME on an iPad. GameControllerInput still
    /// leaves an iPad's Esc to this command alone, so that HOME is not toggled twice.)
    var input: String {
        switch self {
        case .home:
            #if os(iOS)
            return UIKeyCommand.inputEscape
            #else
            return "\u{1B}"
            #endif
        case .save: return "s"
        case .load: return "l"
        case .close: return "w"
        }
    }
    @MainActor func send() {
        guard Self.playing else { return }
        NotificationCenter.default.post(name: Self.note, object: rawValue)
    }
}

#if os(iOS)
/// The scene's preferred least size on an iPad: the layouts have their room in it (PadLayoutsMain
/// checks every window from it up). A preference only — turning the iPad, and the system, may give less.
enum PadWindow {
    @MainActor static func prefer(_ scene: UIWindowScene) {
        guard PadLayoutGate.isPad else { return }
        scene.sizeRestrictions?.minimumSize = PadWindowControls.minimumWindow
    }
}
#endif

/// `--foldarc-window-size=683x1024` (a DEBUG build's, on an iPad): the app drawn in a window of that
/// size in the top leading corner, black round it — the narrow and small windows' layouts on a full
/// screen Simulator, for the UI tests (FoldArcPadTests). Elsewhere, and in a release, the app as it is.
struct PadWindowPreview<Content: View>: View {
    @ViewBuilder var content: () -> Content
    static var size: CGSize? {
        #if DEBUG
        let flag = "--foldarc-window-size="
        guard PadLayoutGate.isPad,
              let raw = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix(flag) })?.dropFirst(flag.count) else { return nil }
        let parts = raw.split(separator: "x").compactMap { Double($0) }
        guard parts.count == 2, parts[0] >= 300, parts[1] >= 300 else { return nil }
        return CGSize(width: parts[0], height: parts[1])
        #else
        return nil
        #endif
    }
    var body: some View {
        if let size = Self.size {
            ZStack(alignment: .topLeading) {
                Color.black.ignoresSafeArea()
                content()
                    .frame(width: size.width, height: size.height)
                    .clipped()
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("window-preview")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            content()
        }
    }
}

extension PadLayoutGate {
    /// The sentence for this device: `pad` on an iPad, `phone` elsewhere. Where a phone's sentence names the
    /// iPhone, an iPad shows its own words; the phone's sentence and key stay as they are. (A call with two
    /// plain strings, not a conditional between two localized ones: the long view bodies and tables these sit
    /// in type-check in reasonable time.)
    static func says(_ pad: @autoclosure () -> String, else phone: @autoclosure () -> String) -> String {
        isPad ? pad() : phone()
    }
}
