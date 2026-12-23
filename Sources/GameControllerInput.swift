import SwiftUI
import GameController
#if canImport(UIKit)
import UIKit
#endif

/// External game controllers (the system's extended gamepad profile), and grips
/// that hold the phone. The controller last used (`GCController.current`,
/// which the system moves to whichever controller the player touches) drives
/// the console through `GamepadMapping` (Domain.swift): face
/// buttons by position as on the handheld, shoulders L / R, triggers ZL / ZR,
/// left stick Circle Pad, right stick C Stick, Menu START, Options SELECT.
/// Its Home button opens and closes FoldArc's HOME menu when the system passes
/// the press on (by default the system's own gestures see it first; FoldArc
/// leaves that setting alone). A controller lost in the middle of play lets
/// go of everything it held, and the play view pauses the game.
/// Round 34: a hardware keyboard joined to the iPhone or iPad plays the
/// console too, through the same handler (KeyboardLayout, Domain.swift: which
/// key holds which 3DS key, 系统设置 › 其他设置 › 手柄 › 键盘); with a
/// controller as well, a key is down while either holds it.
@MainActor final class GameControllerInput: ObservableObject {
    static let shared = GameControllerInput()
    /// The controller in use; nil when there is none.
    @Published private(set) var controllerName: String?
    /// Round 31: the controller in use unless it is the Simulator's own
    /// stand-in (a "Gamepad", MFi, always connected there, round 15): what
    /// 接上手柄自动换模式 and 手柄模式's layout for a controller go by.
    @Published private(set) var padName: String?
    private static func isStandIn(_ controller: GCController) -> Bool {
        #if targetEnvironment(simulator)
        return controller.vendorName == "Gamepad"
        #else
        return false
        #endif
    }
    /// What the status line says when controllers come and go (set once per
    /// change, also when the text repeats).
    @Published private(set) var notice = ""
    /// Round 31 (按键重新映射): which button is which 3DS key (系统设置 ›
    /// 其他设置 › 手柄), and the last button pressed with the key it gave, for
    /// that page to show.
    @Published private(set) var layout = GamepadLayout.stored
    @Published private(set) var lastPress: String?
    /// Only while the 手柄 page is up (a change published with every press
    /// in a game would redraw the views watching the controller).
    var reportsPresses = false { didSet { if !reportsPresses { lastPress = nil } } }
    /// Round 34: a hardware keyboard joined (all of them are one, GCKeyboard's
    /// coalesced keyboard; never named: a keyboard's name can be its owner's);
    /// which key holds which 3DS key, kept for the next launch too; the last
    /// key pressed with what it holds, for the 键盘 page (only while it is up:
    /// reportsKeys, a flag of its own, as the 手柄 page's goes as this one comes).
    @Published private(set) var keyboardJoined = false
    @Published private(set) var keyboardLayout = KeyboardLayout.stored
    @Published private(set) var lastKey: String?
    var reportsKeys = false { didSet { if !reportsKeys { lastKey = nil } } }
    /// A button the 手柄 page is waiting for (the next one pressed goes to
    /// it instead of the console).
    private var capture: ((GamepadSource) -> Void)?
    private var rawHeld: Set<GamepadSource> = []

    /// What the play view on screen does with the readings.
    struct Handler {
        var press: (PadButton, Bool) -> Void
        var directions: (Set<PadButton>) -> Void
        var circlePad: (Point) -> Void
        var cStick: (Point) -> Void
        var home: () -> Void
        var lost: () -> Void
    }
    private var handler: Handler?
    private var handlerID: UUID?
    private var controller: GCController?
    /// What the controller gives the console, what the keyboard does (round
    /// 34), and what the handler was given last: the two merged (PadInput).
    private var fromController = PadInput(), fromKeyboard = PadInput(), given = PadInput()
    private var homeHeld = false
    /// 11-07 沉浸模式 (nothing on the screen opens HOME): the controller's
    /// Home button goes straight to Zero, not first to the system's own
    /// gesture (GCControllerElement.SystemGestureState.disabled — the SDK:
    /// "Input is passed directly to the app"); the system's again after.
    var homeForApp = false { didSet { if homeForApp != oldValue { applyHomeGesture() } } }
    private func applyHomeGesture() {
        guard let button = controller?.extendedGamepad?.buttonHome else { return }
        button.preferredSystemGestureState = homeForApp ? .disabled : .enabled
        NSLog("[gamepad] Home button: %@", homeForApp ? String(localized: "Zero's (沉浸模式)") : "the system's first")
    }
    private var observers: [NSObjectProtocol] = []

    private init() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] note in
            let added = note.object as? GCController
            MainActor.assumeIsolated { self?.connected(added) }
        })
        observers.append(center.addObserver(forName: .GCControllerDidBecomeCurrent, object: nil, queue: .main) { [weak self] note in
            let current = note.object as? GCController
            MainActor.assumeIsolated { if let current { self?.becameCurrent(current) } }
        })
        observers.append(center.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] note in
            let gone = note.object as? GCController
            MainActor.assumeIsolated { self?.disconnected(gone) }
        })
        if let first = Self.candidate(except: nil) { use(first) }
        #if os(iOS)
        watchKeyboards()
        #endif
        #if DEBUG && os(iOS)
        connectDebugVirtualControllerIfRequested()
        #endif
    }

    /// The play view takes the controller while it is on screen. The id
    /// lets a play view that is going away leave a newer one's handler alone.
    func attach(_ handler: Handler) -> UUID {
        release()
        let id = UUID()
        self.handler = handler
        handlerID = id
        keyboardPlayed = false
        return id
    }
    func detach(_ id: UUID?) {
        guard let id, id == handlerID else { return }
        release()
        handler = nil
        handlerID = nil
        keyboardPlayed = false
    }

    /// The current controller, else any connected one with an extended gamepad.
    private static func candidate(except gone: GCController?) -> GCController? {
        if let current = GCController.current, current !== gone, current.extendedGamepad != nil { return current }
        return GCController.controllers().first { $0 !== gone && $0.extendedGamepad != nil }
    }

    private func connected(_ added: GCController?) {
        NSLog("[gamepad] connected %@ (%@)", added?.vendorName ?? "(no name)", added?.productCategory ?? "?")
        if controller == nil, let next = added ?? Self.candidate(except: nil), use(next) {
            // (The Simulator's stand-in is used quietly: no notice on HOME.)
            if padName != nil { notice = String(localized: "已连接手柄：\(controllerName ?? "")") }
        } else if let current = controller, Self.isStandIn(current), let added, !Self.isStandIn(added), use(added) {
            // Round 31: a controller of its own over the Simulator's stand-in.
            notice = String(localized: "已连接手柄：\(controllerName ?? "")")
        }
    }

    /// Switches to `next`: the old controller lets go of what it held, and
    /// whatever is already held on the new one counts from now. False when
    /// `next` is already in use or has no extended gamepad.
    @discardableResult private func use(_ next: GCController) -> Bool {
        guard next !== controller, let gamepad = next.extendedGamepad else { return false }
        controller?.extendedGamepad?.valueChangedHandler = nil
        releaseController()
        controller = next
        next.handlerQueue = .main
        controllerName = next.vendorName ?? String(localized: "外接手柄")
        padName = Self.isStandIn(next) ? nil : controllerName
        NSLog("[gamepad] using %@ (%@)", next.vendorName ?? "(no name)", next.productCategory)
        gamepad.valueChangedHandler = { [weak self] gamepad, _ in
            let reading = GamepadReading(gamepad)
            MainActor.assumeIsolated { self?.apply(reading) }
        }
        apply(GamepadReading(gamepad))
        if homeForApp { applyHomeGesture() }
        return true
    }

    /// When the controller in use goes away while another one is connected,
    /// the system makes the other one current before it reports the
    /// disconnection (Simulator, 10-28): the one in use is then already
    /// missing from `GCController.controllers()`, and counts as lost.
    private func becameCurrent(_ next: GCController) {
        guard next !== controller, next.extendedGamepad != nil else { return }
        let hadOne = controller != nil
        var lost = false
        if let old = controller, !GCController.controllers().contains(old) { lose(old); lost = true }
        use(next)
        let name = controllerName ?? ""
        notice = lost ? String(localized: "手柄已断开，改用：\(name)") : hadOne ? String(localized: "改用手柄：\(name)") : String(localized: "已连接手柄：\(name)")
    }

    private func disconnected(_ gone: GCController?) {
        guard let gone, gone === controller else { return }
        lose(gone)
        if let next = Self.candidate(except: gone), use(next) {
            notice = String(localized: "手柄已断开，改用：\(controllerName ?? "")")
        } else {
            notice = String(localized: "手柄已断开")
        }
    }

    /// The controller in use is gone: it lets go of everything, and the play
    /// view pauses.
    private func lose(_ gone: GCController) {
        NSLog("[gamepad] lost %@", gone.vendorName ?? "(no name)")
        gone.extendedGamepad?.valueChangedHandler = nil
        controller = nil
        controllerName = nil
        padName = nil
        releaseController()
        handler?.lost()
    }

    /// Round 31: another layout chosen (kept for the next launch too).
    func setLayout(_ new: GamepadLayout) {
        guard new != layout else { return }
        releaseController()
        layout = new
        new.store()
        NSLog("[gamepad] layout %@: %@", new.presetName, GamepadLayout.keys.map { "\($0.rawValue)=\(new.source(for: $0)?.rawValue ?? "-")" }.joined(separator: " "))
    }
    /// The next button pressed goes to `handler` (the 手柄 page choosing a
    /// key's button), not to the console.
    func captureNext(_ handler: @escaping (GamepadSource) -> Void) { capture = handler }
    func cancelCapture() { capture = nil }
    var capturing: Bool { capture != nil }

    private func apply(_ reading: GamepadReading) {
        let raw = GamepadSource.pressed(reading)
        let newlyPressed = raw.subtracting(rawHeld)
        rawHeld = raw
        if let source = GamepadSource.allCases.first(where: { newlyPressed.contains($0) }) {
            if let capture {
                // Taken by the 手柄 page: the console does not see it (it
                // sees it come up later as nothing held).
                self.capture = nil
                swallowed.insert(source)
                lastPress = String(localized: "\(source.title) → 选好了")
                NSLog("[gamepad] captured %@", source.rawValue)
                capture(source)
                return
            }
            if reportsPresses {
                let key = layout.key(for: source)
                lastPress = "\(source.title) → " + (key.map { String(localized: "掌机的 \($0.rawValue.uppercased())") } ?? String(localized: "（没有用）"))
            }
        }
        guard let handler else { return }
        fromController = PadInput(buttons: layout.buttons(reading).subtracting(capturedHold(raw)),
                                  directions: GamepadMapping.directions(reading),
                                  pad: GamepadMapping.stick(reading.leftStick), stick: GamepadMapping.stick(reading.rightStick))
        give()
        if reading.home && !homeHeld { handler.home() }
        homeHeld = reading.home
    }

    /// Buttons still held from a press the 手柄 page took: not the console's
    /// until they come up.
    private var swallowed: Set<GamepadSource> = []
    private func capturedHold(_ raw: Set<GamepadSource>) -> Set<PadButton> {
        swallowed.formIntersection(raw)
        return Set(swallowed.compactMap { layout.key(for: $0) })
    }

    /// The controller's and the keyboard's together, told to the handler as
    /// what changed since it was told last.
    private func give() {
        guard let handler else { return }
        let now = fromController.merged(with: fromKeyboard), before = given
        given = now
        #if DEBUG
        if now.buttons != before.buttons { NSLog("[gamepad] buttons: %@", now.buttons.isEmpty ? "-" : now.buttons.map(\.rawValue).sorted().joined(separator: " ")) }
        #endif
        for key in now.buttons.subtracting(before.buttons) { handler.press(key, true) }
        for key in before.buttons.subtracting(now.buttons) { handler.press(key, false) }
        if now.directions != before.directions { handler.directions(now.directions) }
        if now.pad != before.pad { handler.circlePad(now.pad) }
        if now.stick != before.stick { handler.cStick(now.stick) }
    }

    /// Lets go of everything the controller holds (the keyboard's keys stay
    /// as they are).
    private func releaseController() {
        fromController = PadInput()
        homeHeld = false
        give()
    }
    /// Lets go of everything the console was given, the controller's and the
    /// keyboard's (a play view taking them or letting them go): keys still
    /// down on the keyboard wait until they come up.
    private func release() {
        fromController = PadInput()
        fromKeyboard = PadInput()
        keysIgnored.formUnion(keysDown)
        homeHeld = false
        give()
        given = PadInput()
    }

    // MARK: A hardware keyboard (round 34)

    /// Keys down on the keyboard now (HID usages), and those of them that do
    /// not reach the console until they come up: Esc (HOME, the 游戏
    /// commands'), keys pressed with ⌘ (shortcuts) or while text was being
    /// typed, the one the 键盘 page took, and those held when the console took
    /// the keyboard.
    private var keysDown: Set<Int> = []
    private var keysIgnored: Set<Int> = []
    /// A target the 键盘 page is waiting for: the next key pressed goes to it.
    private var keyCapture: ((Int) -> Void)?
    /// 画框 on an iPad takes a few keys by their own names while it is up (PadPictureFrame.takeKeys): it is asked
    /// first — not while text is typed, nor with ⌘ — and a key it takes does not reach the console. (`frameKeysOwner`:
    /// the frame that asked, so that one going away leaves a newer one's alone.)
    var frameKeys: ((Int) -> Bool)?
    var frameKeysOwner: UUID?
    /// Whether the keyboard has played since the play view took it: losing
    /// it then pauses the game, as losing a controller does.
    private var keyboardPlayed = false
    /// Text fields being typed in (UITextField, UITextView), each asked
    /// whether it still is (one taken away while typed in may never say it
    /// ended): the keyboard is theirs meanwhile.
    private var typingIn: [ObjectIdentifier: () -> Bool] = [:]
    private func typingNow() -> Bool {
        typingIn = typingIn.filter { $0.value() }
        return !typingIn.isEmpty
    }
    /// 12-16: whether a text field has the keyboard now: an iPad's menu bar leaves the 游戏 commands' keys to it then
    /// (FoldArcAppDelegate.canPerformAction), as the keys taken here are left.
    var isTyping: Bool { typingNow() }

    /// Another layout for the keyboard (kept for the next launch too).
    func setKeyboardLayout(_ new: KeyboardLayout) {
        guard new != keyboardLayout else { return }
        releaseKeyboard(forget: false)
        keyboardLayout = new
        new.store()
        NSLog("[keyboard] layout: %@", KeyboardTarget.allCases.map { "\($0.rawValue)=\(new.key(for: $0).map { String($0, radix: 16) } ?? "-")" }.joined(separator: " "))
    }
    /// The next key pressed goes to `handler` (the 键盘 page choosing a key
    /// for a target), not to the console. Esc, and keys pressed with ⌘, are
    /// not taken.
    func captureNextKey(_ handler: @escaping (Int) -> Void) { keyCapture = handler }
    func cancelKeyCapture() { keyCapture = nil }

    /// A key went down or came up (GCKeyboardInput's handler, main queue).
    private func keyChanged(_ key: Int, down: Bool) {
        guard down else {
            keysDown.remove(key)
            keysIgnored.remove(key)
            keyboardGives()
            return
        }
        // (Every press starts afresh, even of a key thought down already.)
        keysDown.insert(key)
        keysIgnored.remove(key)
        // While a text field has the keyboard, it is typing; with ⌘ a key is
        // a shortcut (⌘S, ⌘L, the system's); Esc is HOME. An iPad's menu bar
        // has the 游戏 commands with their keys (FoldArcApp); a phone has no
        // menu bar, and they are taken here (PadMenu, as the menu bar sends
        // them).
        let typing = typingNow(), command = keysDown.contains(where: KeyboardLayout.isCommand)
        if !typing, !PadLayoutGate.isPad, let menu = Self.phoneMenuCommand(key, withCommand: command) {
            keysIgnored.insert(key)
            NSLog("[keyboard] %@: a phone's 游戏 command", menu.rawValue)
            menu.send()
            return
        }
        if !typing, !command, let frameKeys, frameKeys(key) {
            keysIgnored.insert(key)
            // (12-17: named in a debug build's log only: a dark frame takes every key pressed)
            #if DEBUG
            NSLog("[keyboard] %@: 画框's", KeyboardLayout.name(key))
            #endif
            return
        }
        if key == KeyboardLayout.escape || command || typing {
            keysIgnored.insert(key)
            return
        }
        if let keyCapture {
            self.keyCapture = nil
            keysIgnored.insert(key)
            lastKey = KeyboardLayout.name(key) + " → " + String(localized: "选好了")
            NSLog("[keyboard] captured %@", String(key, radix: 16))
            keyCapture(key)
            return
        }
        if reportsKeys {
            lastKey = KeyboardLayout.name(key) + " → " + (keyboardLayout.target(for: key)?.title ?? String(localized: "（没有用）"))
        }
        keyboardGives()
    }
    /// The 游戏 command a key is on a phone: Esc HOME; with ⌘, S 保存进度, L 读取进度, W 关闭软件 (the menu bar's
    /// keys on an iPad: PadMenu.input).
    private static func phoneMenuCommand(_ key: Int, withCommand command: Bool) -> PadMenu? {
        if !command { return key == KeyboardLayout.escape ? .home : nil }
        switch key {
        case 0x16: return .save
        case 0x0F: return .load
        case 0x1A: return .close
        default: return nil
        }
    }
    /// What the keys down give the console now.
    private func keyboardGives() {
        let now = keyboardLayout.input(keysDown.subtracting(keysIgnored))
        #if DEBUG
        if now != fromKeyboard { NSLog("[keyboard] keys: %@", keysDown.subtracting(keysIgnored).sorted().map { String($0, radix: 16) }.joined(separator: " ")) }
        #endif
        if handler != nil, now != PadInput() { keyboardPlayed = true }
        fromKeyboard = now
        give()
    }
    /// The keyboard lets go of the console. Keys still down wait until they
    /// come up; `forget`: nothing is thought down any more (the app leaving
    /// the foreground, where the keys' coming up is not seen).
    private func releaseKeyboard(forget: Bool) {
        if forget { keysDown = []; keysIgnored = [] } else { keysIgnored.formUnion(keysDown) }
        fromKeyboard = PadInput()
        give()
    }

    #if os(iOS)
    private func watchKeyboards() {
        let center = NotificationCenter.default
        // (All the keyboards joined are one, the coalesced keyboard: it comes
        // with the first and goes with the last, GCKeyboard.h.)
        observers.append(center.addObserver(forName: .GCKeyboardDidConnect, object: nil, queue: .main) { [weak self] note in
            let added = note.object as? GCKeyboard
            MainActor.assumeIsolated { self?.keyboardConnected(added) }
        })
        observers.append(center.addObserver(forName: .GCKeyboardDidDisconnect, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.keyboardDisconnected() }
        })
        let typing: [(Notification.Name, Bool)] = [(UITextField.textDidBeginEditingNotification, true), (UITextField.textDidEndEditingNotification, false),
                                                   (UITextView.textDidBeginEditingNotification, true), (UITextView.textDidEndEditingNotification, false)]
        for (name, begins) in typing {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                let field = note.object.map { $0 as AnyObject }
                MainActor.assumeIsolated { self?.typing(in: field, begins: begins) }
            })
        }
        observers.append(center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.releaseKeyboard(forget: true) }
        })
        if let keyboard = GCKeyboard.coalesced { keyboardConnected(keyboard) }
    }
    private func keyboardConnected(_ added: GCKeyboard?) {
        guard let keyboard = GCKeyboard.coalesced ?? added, let input = keyboard.keyboardInput else { return }
        keyboard.handlerQueue = .main
        input.keyChangedHandler = { [weak self] _, _, code, pressed in
            let key = code.rawValue
            MainActor.assumeIsolated { self?.keyChanged(key, down: pressed) }
        }
        guard !keyboardJoined else { return }
        keyboardJoined = true
        NSLog("[keyboard] joined")
        notice = String(localized: "已连接键盘")
    }
    private func keyboardDisconnected() {
        NSLog("[keyboard] gone")
        keyboardJoined = false
        keyCapture = nil
        releaseKeyboard(forget: true)
        notice = String(localized: "键盘已断开")
        // In the middle of play, as a controller lost: the game waits.
        if keyboardPlayed { keyboardPlayed = false; handler?.lost() }
    }
    private func typing(in field: AnyObject?, begins: Bool) {
        guard let field else { return }
        if begins {
            typingIn[ObjectIdentifier(field)] = { [weak field] in (field as? UIResponder)?.isFirstResponder ?? false }
            releaseKeyboard(forget: false)
        } else {
            typingIn[ObjectIdentifier(field)] = nil
        }
    }
    #endif

    #if DEBUG
    /// `--foldarc-core-input-script` steps `KB<hex>`: a key (its HID usage)
    /// pressed for 150 ms, `KB<hex>+` held down, `KB<hex>-` let up — through
    /// the same path as the keyboard's own (the Simulator's keyboard may not
    /// reach GameController).
    func debugKeyboardInput(_ step: String) {
        let hold = step.hasSuffix("+"), lift = step.hasSuffix("-")
        guard let key = Int(hold || lift ? String(step.dropLast()) : step, radix: 16) else { NSLog("[keyboard] bad step %@", step); return }
        if lift { keyChanged(key, down: false); return }
        keyChanged(key, down: true)
        if !hold {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in MainActor.assumeIsolated { self?.keyChanged(key, down: false) } }
        }
    }
    #endif

    #if DEBUG && os(iOS)
    /// `--foldarc-virtual-controller`: a hidden `GCVirtualController` (iOS 17
    /// can drive one from code) stands in for a real controller in the
    /// Simulator. It connects like one and goes through the same handler;
    /// `--foldarc-core-input-script` steps `VC…` press its inputs
    /// (`debugVirtualInput`).
    private var debugVirtual: GCVirtualController?
    private func connectDebugVirtualControllerIfRequested() {
        guard ProcessInfo.processInfo.arguments.contains("--foldarc-virtual-controller") else { return }
        let configuration = GCVirtualController.Configuration()
        configuration.elements = [GCInputButtonA, GCInputButtonB, GCInputButtonX, GCInputButtonY,
                                  GCInputLeftShoulder, GCInputRightShoulder, GCInputLeftTrigger, GCInputRightTrigger,
                                  GCInputDirectionPad, GCInputLeftThumbstick, GCInputRightThumbstick,
                                  GCInputButtonMenu, GCInputButtonOptions]
        configuration.isHidden = true
        let virtual = GCVirtualController(configuration: configuration)
        debugVirtual = virtual
        virtual.connect { error in
            NSLog("[gamepad] virtual controller %@", error.map { "failed: \($0.localizedDescription)" } ?? "connected")
        }
    }
    /// One scripted input on the virtual controller: `SOUTH`, `EAST`, `WEST`,
    /// `NORTH`, `L`, `R`, `ZL`, `ZR`, `MENU`, `OPTIONS` press a button for
    /// 150 ms; `UP` / `DOWN` / `LEFT` / `RIGHT` the D-pad; `LS<x>_<y>` /
    /// `RS<x>_<y>` hold a stick for 500 ms (the script separates steps with
    /// commas); `DISCONNECT` disconnects it; `HOME` acts out the Home button.
    func debugVirtualInput(_ step: String) {
        guard let virtual = debugVirtual else { NSLog("[gamepad] no virtual controller"); return }
        let buttons = ["SOUTH": GCInputButtonA, "EAST": GCInputButtonB, "WEST": GCInputButtonX, "NORTH": GCInputButtonY,
                       "L": GCInputLeftShoulder, "R": GCInputRightShoulder, "ZL": GCInputLeftTrigger, "ZR": GCInputRightTrigger,
                       "MENU": GCInputButtonMenu, "OPTIONS": GCInputButtonOptions]
        let dpad = ["UP": CGPoint(x: 0, y: 1), "DOWN": CGPoint(x: 0, y: -1), "LEFT": CGPoint(x: -1, y: 0), "RIGHT": CGPoint(x: 1, y: 0)]
        if let element = buttons[step] {
            virtual.setValue(1, forButtonElement: element)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { virtual.setValue(0, forButtonElement: element) }
        } else if let point = dpad[step] {
            virtual.setPosition(point, forDirectionPadElement: GCInputDirectionPad)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { virtual.setPosition(.zero, forDirectionPadElement: GCInputDirectionPad) }
        } else if step.hasPrefix("LS") || step.hasPrefix("RS") {
            let values = step.dropFirst(2).split(separator: "_").compactMap { Double($0) }
            guard values.count == 2 else { return }
            let element = step.hasPrefix("LS") ? GCInputLeftThumbstick : GCInputRightThumbstick
            virtual.setPosition(CGPoint(x: values[0], y: values[1]), forDirectionPadElement: element)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { virtual.setPosition(.zero, forDirectionPadElement: element) }
        } else if step == "DISCONNECT" {
            virtual.disconnect()
        } else if step == "HOME" {
            // The virtual controller has no Home button (configuring one
            // raises an exception, 10-28): a press and release of it as
            // `apply` sees them.
            var reading = controller?.extendedGamepad.map { GamepadReading($0) } ?? GamepadReading()
            reading.home = true; apply(reading)
            reading.home = false; apply(reading)
        }
    }
    #endif
}

extension GamepadReading {
    /// The current state of an extended gamepad (main queue: FoldArc sets the
    /// controller's handler queue to main).
    init(_ g: GCExtendedGamepad) {
        self.init()
        south = g.buttonA.isPressed; east = g.buttonB.isPressed
        west = g.buttonX.isPressed; north = g.buttonY.isPressed
        leftShoulder = g.leftShoulder.isPressed; rightShoulder = g.rightShoulder.isPressed
        leftTrigger = Double(g.leftTrigger.value); rightTrigger = Double(g.rightTrigger.value)
        up = g.dpad.up.isPressed; down = g.dpad.down.isPressed
        left = g.dpad.left.isPressed; right = g.dpad.right.isPressed
        leftStick = Point(x: Double(g.leftThumbstick.xAxis.value), y: Double(g.leftThumbstick.yAxis.value))
        rightStick = Point(x: Double(g.rightThumbstick.xAxis.value), y: Double(g.rightThumbstick.yAxis.value))
        menu = g.buttonMenu.isPressed
        options = g.buttonOptions?.isPressed ?? false
        home = g.buttonHome?.isPressed ?? false
    }
}
